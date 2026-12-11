USE bytebites;
-- Hussein: integrity constraint tests for users and categories (report 3.3).
-- Each statement marked "Expected: ERROR" must fail with the given MySQL error code.
-- Everything runs in one transaction that is rolled back at the end, so no test data
-- stays in the database.
-- MySQL Workbench: turn off Query > "Stop Script Execution on Errors" (or run statements one by one).
-- Command line: mysql -u root -p --force < sql/tests_hussein.sql

START TRANSACTION;

-- Fixture values (found with SELECT, no fixed IDs)
SET @customer_email := 'customer@bytebites.test';
SET @used_category  := (SELECT c.name FROM categories c
                        WHERE EXISTS (SELECT 1 FROM food_items f WHERE f.category_id = c.category_id)
                        ORDER BY c.category_id LIMIT 1);

-- T1 UNIQUE (email), collation is case-insensitive    Expected: ERROR 1062
-- Same e-mail as the demo customer, written in capital letters.
INSERT INTO users (full_name, email, password_hash, role)
VALUES ('Test Duplicate', UPPER(@customer_email), 'test-hash', 'customer');

-- T2 ENUM role: 'superuser' is not a valid role       Expected: ERROR 1265
INSERT INTO users (full_name, email, password_hash, role)
VALUES ('Test Role', 'test.role@bytebites.test', 'test-hash', 'superuser');

-- T3 ENUM status: 'banned' is not a valid status      Expected: ERROR 1265
INSERT INTO users (full_name, email, password_hash, role, status)
VALUES ('Test Status', 'test.status@bytebites.test', 'test-hash', 'customer', 'banned');

-- T4 NOT NULL (full_name)                             Expected: ERROR 1048
INSERT INTO users (full_name, email, password_hash, role)
VALUES (NULL, 'test.null@bytebites.test', 'test-hash', 'customer');

-- T5 UNIQUE (categories.name), case-insensitive       Expected: ERROR 1062
-- An existing category written in lower case.
INSERT INTO categories (name, description)
VALUES (LOWER(@used_category), 'duplicate name test');

-- T6 FK food_items.category_id ON DELETE RESTRICT     Expected: ERROR 1451
-- Deleting a category that food items still use.
DELETE FROM categories WHERE name = @used_category;

-- Positive control: a valid user is accepted (rolled back below)
INSERT INTO users (full_name, email, password_hash, role)
VALUES ('Test Valid', 'test.valid@bytebites.test', 'test-hash', 'customer');
SELECT user_id, full_name, email, role, status FROM users WHERE email = 'test.valid@bytebites.test';

ROLLBACK;

-- Clean-up check: both counts must be 0 (nothing left behind), the category must still exist
SELECT COUNT(*) AS leftover_test_users FROM users WHERE email LIKE 'test.%@bytebites.test';
SELECT COUNT(*) AS leftover_test_categories FROM categories WHERE description = 'duplicate name test';
SELECT COUNT(*) AS used_category_still_exists FROM categories WHERE name = @used_category;
