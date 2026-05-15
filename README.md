# ДЗ4: MySQL у Docker + завантаження Titanic + читання з Python

Реляційна база даних у Docker, у яку при першому старті автоматично
заливається датасет Titanic (891 рядок, 12 колонок), і Python-скрипт,
що зчитує її через SQLAlchemy у `pandas.DataFrame`.

## Структура проєкту

```
.
├── docker-compose.yml   # MySQL 8.0 з healthcheck та volume-ами
├── init.sql             # створення таблиці titanic + LOAD DATA INFILE
├── titanic.csv          # вхідний датасет (891 рядок, 12 колонок)
├── main.py              # SQLAlchemy + pandas + retry-логіка
├── requirements.txt     # Python-залежності з фіксованими версіями
└── README.md
```

## Вимоги

- Docker + Docker Compose v2
- Python 3.10+ (для запуску `main.py` на хості)

## Як запустити

```bash
# 1. Клонуємо репо
git clone https://github.com/Yareli0i/python-ds-hw04-mysql-titanic.git
cd python-ds-hw04-mysql-titanic

# 2. Встановлюємо Python-залежності
pip install -r requirements.txt

# 3. Піднімаємо базу
docker compose up -d

# 4. Запускаємо скрипт
python main.py
```

Очікуваний результат — у терміналі надрукується `head(10)` від
`SELECT * FROM titanic` і повідомлення про **891 рядок × 12 колонок**.

## Зупинка / повний reset

```bash
docker compose down       # зупинити контейнер, дані зберегти
docker compose down -v    # ⚠️ зупинити І видалити volume з даними
                          # (наступний `up -d` знову виконає init.sql)
```

## Як це працює всередині

1. **`docker compose up -d`** піднімає сервіс `mysql` з образу `mysql:8.0`.
2. MySQL-образ при першому старті:
   - створює базу `my_database`, користувача `user`/`userpass`, root з паролем `rootpass`;
   - запускає всі `*.sql` з `/docker-entrypoint-initdb.d/` — там лежить наш `init.sql`.
3. `init.sql` створює таблицю `titanic` і виконує `LOAD DATA INFILE
   '/var/lib/mysql-files/titanic.csv'` (csv туди змонтований через volume).
4. Опція `--secure-file-priv=/var/lib/mysql-files` дозволяє `LOAD DATA
   INFILE` саме з цієї директорії.
5. Healthcheck (`mysqladmin ping`) дає Docker знати, коли база готова.
6. `main.py` через SQLAlchemy робить `SELECT * FROM titanic`, а якщо
   база ще не встигла прийняти з'єднання — повторює спробу кожні 10 с
   (максимум 10 разів).

## Обробка NULL

`LOAD DATA INFILE` за замовчуванням пише `''` або `0` замість справжнього
SQL `NULL`. Щоб порожні значення у `Age`, `Cabin`, `Embarked` стали саме
`NULL`, ми читаємо ці колонки в користувацькі змінні і застосовуємо
`NULLIF(@var, '')`:

```sql
(PassengerId, Survived, Pclass, Name, Sex,
 @age, SibSp, Parch, Ticket, Fare, @cabin, @embarked)
SET
    Age      = NULLIF(@age,      ''),
    Cabin    = NULLIF(@cabin,    ''),
    Embarked = NULLIF(@embarked, '');
```

## Схема таблиці

| Колонка     | Тип            | NULL | Примітка                  |
|-------------|----------------|------|---------------------------|
| PassengerId | INT            | ні   | PRIMARY KEY               |
| Survived    | TINYINT        | ні   | 0/1                       |
| Pclass      | TINYINT        | ні   | 1/2/3                     |
| Name        | VARCHAR(255)   | ні   |                           |
| Sex         | VARCHAR(10)    | ні   |                           |
| Age         | FLOAT          | так  | бувають порожні           |
| SibSp       | INT            | ні   |                           |
| Parch       | INT            | ні   |                           |
| Ticket      | VARCHAR(50)    | ні   |                           |
| Fare        | FLOAT          | ні   |                           |
| Cabin       | VARCHAR(50)    | так  | багато порожніх           |
| Embarked    | CHAR(1)        | так  | S / C / Q або NULL        |
