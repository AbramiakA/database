from my_project.dao import product_dao

# Service = Логіка + перетворення "Об'єктів" (Domain) на "Словники" (dict/JSON)

def get_all_products():
    """Отримує всі товари та конвертує їх у dict."""
    products = product_dao.find_all_products()
    return [product.to_dict() for product in products]

def get_product_by_id(product_id):
    """Отримує один товар та конвертує його у dict."""
    product = product_dao.find_product_by_id(product_id)
    return product.to_dict() if product else None

def create_product(data):
    """Створює товар та повертає його як dict."""
    # (Тут могла б бути валідація даних, напр. 'if data['price'] < 0')
    new_id = product_dao.create_product(data)
    return get_product_by_id(new_id) if new_id else None

def update_product(product_id, data):
    """Оновлює товар та повертає оновлену версію як dict."""
    rows_affected = product_dao.update_product(product_id, data)
    return get_product_by_id(product_id) if rows_affected > 0 else None

def delete_product(product_id):
    """Видаляє товар. Повертає True (успішно) або False."""
    rows_affected = product_dao.delete_product(product_id)
    return rows_affected > 0

def get_product_attributes(product_id):
    """
    Отримує список атрибутів для товару.
    DAO вже повертає дані у потрібному форматі (list[dict]).
    """
    attributes = product_dao.find_attributes_for_product(product_id)
    return attributes
