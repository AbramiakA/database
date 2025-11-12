import mysql.connector
from mysql.connector import pooling

# Налаштування підключення до Бази Даних
db_config = {
    'host': 'localhost',
    'user': 'root',
    'password': 'password_for_abramiak', # < ПАРОЛЬ
    'database': 'ecommerce_db'
}

# Створюємо "Пул З'єднань" для ефективного використання
try:
    db_pool = pooling.MySQLConnectionPool(pool_name="my_pool",
                                          pool_size=5,
                                          **db_config)
    print("Пул з'єднань MySQL успішно створено!")
except mysql.connector.Error as err:
    print(f"Помилка при створенні пулу: {err}")
    exit()

def get_db_connection():
    """Бере одне вільне з'єднання з пулу."""
    try:
        conn = db_pool.get_connection()
        if conn.is_connected():
            return conn
    except mysql.connector.Error as err:
        print(f"Помилка при отриманні з'єднання: {err}")
        return None