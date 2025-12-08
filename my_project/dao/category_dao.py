# --- my_project/dao/category_dao.py ---

import mysql.connector
from my_project.database import get_db_connection
from my_project.domain.category import Category

# --- СТАРІ ФУНКЦІЇ (Залишаємо їх, щоб працював перегляд, видалення і т.д.) ---

def find_all():
    """Отримує всі категорії з БД."""
    conn = get_db_connection()
    if conn is None: return []

    cursor = conn.cursor(dictionary=True)
    cursor.execute("SELECT * FROM categories")
    results = cursor.fetchall()
    cursor.close()
    conn.close()
    
    return [Category(**row) for row in results]

def find_by_id(category_id):
    """Знаходить одну категорію за її ID."""
    conn = get_db_connection()
    if conn is None: return None
        
    cursor = conn.cursor(dictionary=True)
    cursor.execute("SELECT * FROM categories WHERE id = %s", (category_id,))
    result = cursor.fetchone()
    cursor.close()
    conn.close()
    
    return Category(**result) if result else None

# Цю стару функцію create можна залишити, або закоментувати, якщо будемо користуватися процедурою
def create(category_data):
    """Створює нову категорію (старий спосіб через SQL)."""
    conn = get_db_connection()
    if conn is None: return None

    cursor = conn.cursor()
    query = "INSERT INTO categories (name) VALUES (%s)"
    
    try:
        cursor.execute(query, (category_data.get('name'),))
        conn.commit()
        new_id = cursor.lastrowid
    except mysql.connector.Error as err:
        conn.rollback()
        print(f"Помилка DAO (create_category): {err}")
        return None
    finally:
        cursor.close()
        conn.close()
            
    return new_id

def update(category_id, category_data):
    """Оновлює категорію за ID."""
    conn = get_db_connection()
    if conn is None: return 0

    cursor = conn.cursor()
    query = "UPDATE categories SET name = %s WHERE id = %s"
    data_tuple = (category_data.get('name'), category_id)

    rows_affected = 0
    try:
        cursor.execute(query, data_tuple)
        conn.commit()
        rows_affected = cursor.rowcount
    except mysql.connector.Error as err:
        conn.rollback()
        print(f"Помилка DAO (update_category): {err}")
    finally:
        cursor.close()
        conn.close()
            
    return rows_affected

def delete(category_id):
    """Видаляє категорію за ID."""
    conn = get_db_connection()
    if conn is None: return 0

    cursor = conn.cursor()
    query = "DELETE FROM categories WHERE id = %s"
    
    rows_affected = 0
    try:
        cursor.execute(query, (category_id,))
        conn.commit()
        rows_affected = cursor.rowcount 
    except mysql.connector.Error as err:
        conn.rollback()
        print(f"Помилка DAO (delete_category): {err}")
    finally:
        cursor.close()
        conn.close()
            
    return rows_affected

# --- НОВА ФУНКЦІЯ (ДОДАЄМО В КІНЕЦЬ) ---

def create_category_procedure(name):
    """
    Викликає збережену процедуру 'insert_category' (Лаба 5).
    """
    conn = get_db_connection()
    if conn is None: return None
    
    try:
        cursor = conn.cursor()
        # callproc повертає кортеж аргументів. 
        # Процедура має (IN name, OUT new_id). Передаємо 0 як заглушку для OUT.
        args = cursor.callproc('insert_category', [name, 0])
        conn.commit()
        
        new_id = args[1] # Отримуємо значення OUT параметра (новий ID)
        
        cursor.close()
        conn.close()
        return new_id
    except Exception as e:
        print(f"Error calling procedure insert_category: {e}")
        if conn: conn.close()
        return None