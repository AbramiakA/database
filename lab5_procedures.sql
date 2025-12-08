USE ecommerce_db;
DROP TABLE IF EXISTS support_tickets;
CREATE TABLE support_tickets (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    issue_text TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Тригер 1: Перевірка перед вставкою (BEFORE INSERT)
-- Якщо юзера з таким ID не існує в таблиці users, викидаємо помилку.
DELIMITER $$
CREATE TRIGGER check_user_exists_insert
BEFORE INSERT ON support_tickets
FOR EACH ROW
BEGIN
    DECLARE user_count INT;
    SELECT COUNT(*) INTO user_count FROM users WHERE id = NEW.user_id;
    
    IF user_count = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: User ID does not exist. Integrity check failed.';
    END IF;
END$$

-- Тригер 2: Заборона видалення юзера, якщо у нього є тікети (імітація Restrict)
DROP TRIGGER IF EXISTS check_tickets_before_user_delete$$
CREATE TRIGGER check_tickets_before_user_delete
BEFORE DELETE ON users
FOR EACH ROW
BEGIN
    DECLARE ticket_count INT;
    SELECT COUNT(*) INTO ticket_count FROM support_tickets WHERE user_id = OLD.id;
    
    IF ticket_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: Cannot delete user with active support tickets.';
    END IF;
END$$
DELIMITER ;

-- ==============================================================
-- ЗАВДАННЯ 3: 3 Довільні тригери
-- ==============================================================

-- 3.f: Таблиця-журнал для логування видалень (Audit Log)
DROP TABLE IF EXISTS audit_log;
CREATE TABLE audit_log (
    id INT AUTO_INCREMENT PRIMARY KEY,
    table_name VARCHAR(50),
    record_id INT,
    action_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    details VARCHAR(255)
);

-- Тригер для 3.f: Логування видалення товару
DELIMITER $$
DROP TRIGGER IF EXISTS log_product_deletion$$
CREATE TRIGGER log_product_deletion
AFTER DELETE ON products
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (table_name, record_id, details)
    VALUES ('products', OLD.id, CONCAT('Deleted product: ', OLD.name));
END$$

-- 3.h: Формат вводу для певного стовпця
-- Нехай у таблиці categories назва має починатися з великої літери (проста валідація)
CREATE TRIGGER check_category_name_format
BEFORE INSERT ON categories
FOR EACH ROW
BEGIN
    -- Перевіряємо, чи перша літера є великою (BIN - binary comparison)
    IF LEFT(NEW.name, 1) != BINARY UPPER(LEFT(NEW.name, 1)) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: Category name must start with an uppercase letter.';
    END IF;
END$$


DROP TRIGGER IF EXISTS prevent_review_date_update$$
CREATE TRIGGER prevent_review_date_update
BEFORE UPDATE ON reviews
FOR EACH ROW
BEGIN
    IF NEW.created_at != OLD.created_at THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: Cannot modify the creation date of a review.';
    END IF;
END$$
DELIMITER ;

UPDATE reviews
SET rating = 6
WHERE id = 1;


-- ==============================================================
-- ЗАВДАННЯ 2: Збережені процедури
-- ==============================================================

DELIMITER $$

-- 2.a: Параметризована вставка (Insert Category)
DROP PROCEDURE IF EXISTS insert_category$$
CREATE PROCEDURE insert_category(IN p_name VARCHAR(100), OUT p_new_id INT)
BEGIN
    INSERT INTO categories (name) VALUES (p_name);
    SET p_new_id = LAST_INSERT_ID();
END$$

-- 2.b: Вставка M:M за реальними значеннями (Product Name + Attribute Name -> Value)
DROP PROCEDURE IF EXISTS add_product_attribute_by_names$$
CREATE PROCEDURE add_product_attribute_by_names(
    IN p_product_name VARCHAR(255),
    IN p_attr_name VARCHAR(100),
    IN p_value VARCHAR(100)
)
BEGIN
    DECLARE v_prod_id INT;
    DECLARE v_attr_id INT;

    -- Шукаємо ID
    SELECT id INTO v_prod_id FROM products WHERE name = p_product_name LIMIT 1;
    SELECT id INTO v_attr_id FROM attributes WHERE name = p_attr_name LIMIT 1;

    -- Якщо обидва знайдені, вставляємо
    IF v_prod_id IS NOT NULL AND v_attr_id IS NOT NULL THEN
        INSERT INTO products_has_attributes (Products_id, Attributes_id, value)
        VALUES (v_prod_id, v_attr_id, p_value);
    ELSE
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: Product or Attribute name not found.';
    END IF;
END$$

-- 2.c: Пакетна вставка 10 стрічок (Loop)
DROP PROCEDURE IF EXISTS batch_insert_dummy_users$$
CREATE PROCEDURE batch_insert_dummy_users()
BEGIN
    DECLARE i INT DEFAULT 1;
    WHILE i <= 10 DO
        INSERT INTO users (full_name, email, phone, password_hash)
        VALUES (CONCAT('Noname', i), CONCAT('noname', i, '@test.com'), '0000000000', 'hash');
        SET i = i + 1;
    END WHILE;
END$$

-- 2.d: Функція агрегації (Max Price) + Процедура виклику
-- Спочатку функція
DROP FUNCTION IF EXISTS get_max_product_price$$
CREATE FUNCTION get_max_product_price() RETURNS DECIMAL(10,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_max DECIMAL(10,2);
    SELECT MAX(price) INTO v_max FROM products;
    RETURN v_max;
END$$

-- Тепер процедура, яка викликає цю функцію
DROP PROCEDURE IF EXISTS show_max_price$$
CREATE PROCEDURE show_max_price()
BEGIN
    SELECT get_max_product_price() AS max_price_in_store;
END$$

-- 2.e: КУРСОР + Динамічні таблиці (Найскладніше)
-- Варіант 2.e.i: Створити 2 таблиці з часовою міткою і розкидати туди дані.
DROP PROCEDURE IF EXISTS cursor_random_copy$$
CREATE PROCEDURE cursor_random_copy()
BEGIN
    DECLARE done INT DEFAULT FALSE;
    DECLARE v_name VARCHAR(255);
    DECLARE v_price DECIMAL(10,2);
    
    -- Оголошуємо курсор для читання товарів
    DECLARE product_cursor CURSOR FOR SELECT name, price FROM products;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;

    -- Генеруємо імена нових таблиць
    SET @table1 = CONCAT('products_', REPLACE(REPLACE(REPLACE(NOW(), '-', ''), ' ', ''), ':', ''), '_1');
    SET @table2 = CONCAT('products_', REPLACE(REPLACE(REPLACE(NOW(), '-', ''), ' ', ''), ':', ''), '_2');

    -- Динамічний SQL для створення таблиць
    SET @sql1 = CONCAT('CREATE TABLE ', @table1, ' (name VARCHAR(255), price DECIMAL(10,2))');
    SET @sql2 = CONCAT('CREATE TABLE ', @table2, ' (name VARCHAR(255), price DECIMAL(10,2))');

    PREPARE stmt1 FROM @sql1; EXECUTE stmt1; DEALLOCATE PREPARE stmt1;
    PREPARE stmt2 FROM @sql2; EXECUTE stmt2; DEALLOCATE PREPARE stmt2;

    -- Відкриваємо курсор
    OPEN product_cursor;

    read_loop: LOOP
        FETCH product_cursor INTO v_name, v_price;
        IF done THEN
            LEAVE read_loop;
        END IF;

        -- Випадковий вибір (0 або 1)
        IF RAND() < 0.5 THEN
            SET @insert_sql = CONCAT('INSERT INTO ', @table1, ' VALUES (?, ?)');
        ELSE
            SET @insert_sql = CONCAT('INSERT INTO ', @table2, ' VALUES (?, ?)');
        END IF;

        -- Виконання динамічної вставки
        SET @val1 = v_name;
        SET @val2 = v_price;
        PREPARE stmt_ins FROM @insert_sql;
        EXECUTE stmt_ins USING @val1, @val2;
        DEALLOCATE PREPARE stmt_ins;

    END LOOP;

    CLOSE product_cursor;
END$$

DELIMITER ;