"""
main.py — підключається до MySQL у Docker і читає таблицю titanic.

Очікувана послідовність запуску:
    docker compose up -d        # підняти MySQL (init.sql виконається сам)
    python main.py              # прочитати дані

Якщо база ще не готова після `up -d`, скрипт буде повторювати
спробу підключення кожні 10 секунд (максимум 10 разів).
"""

import sys
import time

import pandas as pd
from sqlalchemy import create_engine, text
from sqlalchemy.exc import SQLAlchemyError


# --------------------------- Налаштування ----------------------------
# Параметри мають збігатися з тими, що в docker-compose.yml
DB_USER     = "user"
DB_PASSWORD = "userpass"
DB_HOST     = "127.0.0.1"          # MySQL на хості, бо порт прокинули 3306:3306
DB_PORT     = 3306
DB_NAME     = "my_database"

# mysql+mysqlconnector — драйвер mysql-connector-python через SQLAlchemy
DB_URL = (
    f"mysql+mysqlconnector://{DB_USER}:{DB_PASSWORD}"
    f"@{DB_HOST}:{DB_PORT}/{DB_NAME}"
)

MAX_RETRIES   = 10
RETRY_DELAY_S = 10


def wait_for_db(url: str, retries: int, delay: float):
    """Чекаємо, поки MySQL почне приймати з'єднання.

    Повертає робочий engine або кидає виняток після `retries` спроб.
    """
    last_err = None
    for attempt in range(1, retries + 1):
        try:
            engine = create_engine(url, pool_pre_ping=True)
            # Робимо мінімальний запит — це справжня перевірка живості,
            # надійніша за просто create_engine (бо engine лінивий).
            with engine.connect() as conn:
                conn.execute(text("SELECT 1"))
            print(f"[{attempt}/{retries}] З'єднання з MySQL встановлено.")
            return engine
        except SQLAlchemyError as err:
            last_err = err
            print(f"[{attempt}/{retries}] База ще не готова: {err.__class__.__name__}. "
                  f"Повтор через {delay:.0f} с...")
            time.sleep(delay)
    raise RuntimeError(
        f"Не вдалося підключитися до MySQL після {retries} спроб. "
        f"Остання помилка: {last_err}"
    )


def main() -> int:
    engine = wait_for_db(DB_URL, MAX_RETRIES, RETRY_DELAY_S)

    # SELECT * FROM titanic -> pandas.DataFrame
    df = pd.read_sql("SELECT * FROM titanic", con=engine)

    # Налаштування виводу — щоб усі 12 колонок було видно
    pd.set_option("display.max_columns", None)
    pd.set_option("display.width", 200)

    print(f"\nЗавантажено {len(df)} рядків, {df.shape[1]} колонок.\n")
    print(df.head(10))
    print("\nТипи колонок:")
    print(df.dtypes)
    print("\nКількість NULL у ключових колонках:")
    print(df[["Age", "Cabin", "Embarked"]].isna().sum())

    return 0


if __name__ == "__main__":
    sys.exit(main())
