USE bytebites;
-- Arda: CRUD on food_items, food_item_allergens and listings (M2 Section 8).
-- Runs on the seeded database and deletes its own demo rows at the end.

SET @biz := (SELECT MIN(business_id) FROM businesses
             WHERE approval_status = 'approved' AND business_type = 'bakery');
SET @cat := (SELECT category_id FROM categories WHERE name = 'Bakery');

-- C: add a food item and its allergens in one transaction (Manage food items, FR-09)
START TRANSACTION;
INSERT INTO food_items (business_id, category_id, name, description, original_price, allergens_known)
VALUES (@biz, @cat, 'Demo Simit', 'Fresh sesame bagel', 20.00, TRUE);
SET @item := LAST_INSERT_ID();
INSERT INTO food_item_allergens (item_id, allergen_id)
SELECT @item, allergen_id FROM allergens WHERE name IN ('gluten', 'sesame');
COMMIT;

-- C: publish a surplus listing (FR-10)
INSERT INTO listings (item_id, discounted_price, quantity_total, quantity_available, best_before)
VALUES (@item, 10.00, 15, 15, NOW() + INTERVAL 6 HOUR);
SET @listing := LAST_INSERT_ID();

-- R: the item with its allergens and the listing with its derived state (FR-11)
SELECT f.item_id, f.name, f.original_price, f.allergens_known,
       GROUP_CONCAT(a.name ORDER BY a.name) AS allergens
FROM food_items f
LEFT JOIN food_item_allergens fa ON fa.item_id = f.item_id
LEFT JOIN allergens a ON a.allergen_id = fa.allergen_id
WHERE f.item_id = @item
GROUP BY f.item_id;

SELECT l.listing_id, l.discounted_price, l.quantity_total, l.quantity_available, l.best_before,
       CASE WHEN l.status = 'cancelled'     THEN 'cancelled'
            WHEN l.best_before <= NOW()     THEN 'expired'
            WHEN l.quantity_available = 0   THEN 'sold_out'
            ELSE 'active' END AS state
FROM listings l
WHERE l.listing_id = @listing;

-- U: edit the item and replace its allergen list in one transaction
START TRANSACTION;
UPDATE food_items SET original_price = 22.50 WHERE item_id = @item;
DELETE FROM food_item_allergens WHERE item_id = @item;
INSERT INTO food_item_allergens (item_id, allergen_id)
SELECT @item, allergen_id FROM allergens WHERE name IN ('gluten', 'sesame', 'milk');
COMMIT;

-- U: edit the listing. quantity_total and quantity_available change by the same amount,
-- so the reserved quantity (total - available) stays the same; if the new total were lower
-- than the reserved quantity, quantity_available would go below 0 and the UNSIGNED column rejects it
UPDATE listings
SET discounted_price = 9.00,
    quantity_total = quantity_total - 5,
    quantity_available = quantity_available - 5
WHERE listing_id = @listing;

-- U: cancel the listing: it leaves search, existing reservations stay valid
UPDATE listings SET status = 'cancelled' WHERE listing_id = @listing;

-- D: an item that was never reserved is deleted (its listings and allergen rows cascade);
-- an item with reservation history is only deactivated (soft delete)
DELETE FROM food_items
WHERE item_id = @item
  AND NOT EXISTS (SELECT 1 FROM listings l
                  JOIN reservation_items ri ON ri.listing_id = l.listing_id
                  WHERE l.item_id = @item);
UPDATE food_items SET is_active = FALSE WHERE item_id = @item;

SELECT (SELECT COUNT(*) FROM food_items          WHERE item_id = @item) AS items_left,
       (SELECT COUNT(*) FROM listings            WHERE item_id = @item) AS listings_left,
       (SELECT COUNT(*) FROM food_item_allergens WHERE item_id = @item) AS allergen_rows_left;
