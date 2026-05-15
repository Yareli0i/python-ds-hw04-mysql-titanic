-- =====================================================================
-- init.sql — виконується автоматично при ПЕРШОМУ старті MySQL-контейнера
-- (MySQL-образ запускає всі *.sql з /docker-entrypoint-initdb.d/).
-- Якщо контейнер уже ініціалізувався раніше, цей файл повторно НЕ запускається.
-- Щоб перезапустити з нуля: docker compose down -v  (видалить volume з даними).
-- =====================================================================

-- 1. База даних
CREATE DATABASE IF NOT EXISTS my_database;
USE my_database;

-- 2. Таблиця titanic — 12 колонок згідно з canonical Kaggle-schema.
--    Колонки, що можуть бути порожніми (Age, Cabin, Embarked), оголошені NULL.
CREATE TABLE IF NOT EXISTS titanic (
    PassengerId INT          NOT NULL PRIMARY KEY,
    Survived    TINYINT      NOT NULL,                -- 0 / 1
    Pclass      TINYINT      NOT NULL,                -- 1, 2, 3
    Name        VARCHAR(255) NOT NULL,
    Sex         VARCHAR(10)  NOT NULL,
    Age         FLOAT        NULL,                    -- бувають порожні
    SibSp       INT          NOT NULL,
    Parch       INT          NOT NULL,
    Ticket      VARCHAR(50)  NOT NULL,
    Fare        FLOAT        NOT NULL,
    Cabin       VARCHAR(50)  NULL,                    -- багато порожніх
    Embarked    CHAR(1)      NULL                     -- кілька порожніх
);

-- 3. Завантаження даних із CSV.
--
--    Файл змонтовано в /var/lib/mysql-files/titanic.csv (через docker-compose
--    volume). Опція --secure-file-priv=/var/lib/mysql-files (задана в
--    docker-compose.yml) дозволяє LOAD DATA INFILE саме з цієї директорії.
--
--    Ключовий момент — обробка NULL. Якщо просто завантажити CSV "як є",
--    то порожні значення в Age/Cabin/Embarked стануть або 0, або ''.
--    Щоб отримати справжній SQL NULL, читаємо ці колонки у користувацькі
--    змінні (@age, @cabin, @embarked) і присвоюємо через NULLIF(@var, '').
LOAD DATA INFILE '/var/lib/mysql-files/titanic.csv'
INTO TABLE titanic
FIELDS TERMINATED BY ','
       OPTIONALLY ENCLOSED BY '"'
LINES  TERMINATED BY '\n'
IGNORE 1 LINES                                        -- пропустити рядок-заголовок
(PassengerId, Survived, Pclass, Name, Sex,
 @age,                                                -- Age у змінну
 SibSp, Parch, Ticket, Fare,
 @cabin,                                              -- Cabin у змінну
 @embarked)                                           -- Embarked у змінну
SET
    Age      = NULLIF(@age,      ''),
    Cabin    = NULLIF(@cabin,    ''),
    -- TRIM на випадок CRLF у CSV (Windows): остання колонка ловить '\r'
    Embarked = NULLIF(TRIM(BOTH '\r' FROM @embarked), '');

-- 4. Швидка перевірка результату (видно в логах контейнера).
SELECT COUNT(*) AS total_rows           FROM titanic;
SELECT SUM(Age      IS NULL) AS null_age,
       SUM(Cabin    IS NULL) AS null_cabin,
       SUM(Embarked IS NULL) AS null_embarked
FROM titanic;
