USE bytebites;
-- Arda: integrity constraint tests for food_items, food_item_allergens, allergens, listings.
-- Each "Expected: ERROR" statement must fail. Everything runs in one transaction that is
-- rolled back at the end, so no test data stays in the database.
-- MySQL Workbench: turn off Query > "Stop Script Execution on Errors" (or run statements one by one).
-- Command line: mysql -u root -p --force < sql/tests_arda.sql

START TRANSACTION;

-- Test fixture: one item (original price 100) with one active listing (discounted price 60)
SET @biz := (SELECT MIN(business_id) FROM businesses WHERE approval_status = 'approved');
SET @cat := (SELECT MIN(category_id) FROM categories);
INSERT INTO food_items (business_id, category_id, name, original_price, allergens_known)
VALUES (@biz, @cat, 'Test Item', 100.00, TRUE);
SET @item := LAST_INSERT_ID();
INSERT INTO listings (item_id, discounted_price, quantity_total, quantity_available, best_before)
VALUES (@item, 60.00, 10, 10, NOW() + INTERVAL 1 DAY);
SET @listing := LAST_INSERT_ID();

-- T1 CHECK (original_price > 0)                       Expected: ERROR 3819
INSERT INTO food_items (business_id, category_id, name, original_price)
VALUES (@biz, @cat, 'Free Item', 0);

-- T2 UNIQUE (business_id, name)                       Expected: ERROR 1062
INSERT INTO food_items (business_id, category_id, name, original_price)
VALUES (@biz, @cat, 'Test Item', 50.00);

-- T3 FK category ON DELETE RESTRICT                   Expected: ERROR 1451
DELETE FROM categories WHERE category_id = @cat;

-- T4 composite PK (item_id, allergen_id)              Expected: ERROR 1062 on the second insert
INSERT INTO food_item_allergens VALUES (@item, (SELECT allergen_id FROM allergens WHERE name = 'gluten'));
INSERT INTO food_item_allergens VALUES (@item, (SELECT allergen_id FROM allergens WHERE name = 'gluten'));

-- T5 FK allergen ON DELETE RESTRICT                   Expected: ERROR 1451
DELETE FROM allergens WHERE name = 'gluten';

-- T6 CHECK (discounted_price > 0)                     Expected: ERROR 3819
INSERT INTO listings (item_id, discounted_price, quantity_total, quantity_available, best_before)
VALUES (@item, 0, 5, 5, NOW() + INTERVAL 1 DAY);

-- T7 CHECK (quantity_available <= quantity_total)     Expected: ERROR 3819
UPDATE listings SET quantity_available = 11 WHERE listing_id = @listing;

-- T8 UNSIGNED stock cannot go below 0 (NFR-07)        Expected: ERROR 1690
UPDATE listings SET quantity_available = quantity_available - 11 WHERE listing_id = @listing;

-- T9 CHECK (best_before > created_at)                 Expected: ERROR 3819
UPDATE listings SET best_before = created_at - INTERVAL 1 HOUR WHERE listing_id = @listing;

-- T10 trigger: new listing not cheaper than the item  Expected: ERROR 1644
INSERT INTO listings (item_id, discounted_price, quantity_total, quantity_available, best_before)
VALUES (@item, 100.00, 5, 5, NOW() + INTERVAL 1 DAY);

-- T11 trigger: price raised to the original price     Expected: ERROR 1644
UPDATE listings SET discounted_price = 100.00 WHERE listing_id = @listing;

-- T12 trigger: original price lowered to the price of an active listing   Expected: ERROR 1644
UPDATE food_items SET original_price = 60.00 WHERE item_id = @item;

-- T13 the same price change is allowed when the listing is cancelled      Expected: OK
UPDATE listings SET status = 'cancelled' WHERE listing_id = @listing;
UPDATE food_items SET original_price = 60.00 WHERE item_id = @item;
SELECT original_price FROM food_items WHERE item_id = @item;

-- T14 trigger: best_before moved before the end of a reserved slot        Expected: ERROR 1644
SELECT ri.listing_id, s.end_time INTO @r_listing, @r_end
FROM reservation_items ri
JOIN reservations r  ON r.reservation_id = ri.reservation_id
JOIN pickup_slots s ON s.slot_id = r.slot_id
WHERE r.status IN ('pending', 'confirmed') AND s.end_time > NOW()
ORDER BY s.end_time LIMIT 1;
UPDATE listings SET best_before = @r_end - INTERVAL 1 MINUTE WHERE listing_id = @r_listing;

-- T15 deleting a never-reserved item cascades to its listings and allergen rows   Expected: OK, 0 0 0
DELETE FROM food_items WHERE item_id = @item;
SELECT (SELECT COUNT(*) FROM food_items          WHERE item_id = @item) AS items,
       (SELECT COUNT(*) FROM listings            WHERE item_id = @item) AS listings,
       (SELECT COUNT(*) FROM food_item_allergens WHERE item_id = @item) AS allergen_rows;

-- T16 an item with reservation history cannot be deleted   Expected: ERROR 1451
--     (its listings cascade, but reservation_items.listing_id is ON DELETE RESTRICT)
SELECT l.item_id INTO @reserved_item
FROM listings l JOIN reservation_items ri ON ri.listing_id = l.listing_id LIMIT 1;
DELETE FROM food_items WHERE item_id = @reserved_item;

-- T17 so it is soft-deleted instead                         Expected: OK
UPDATE food_items SET is_active = FALSE WHERE item_id = @reserved_item;
SELECT item_id, name, is_active FROM food_items WHERE item_id = @reserved_item;

ROLLBACK;
