USE bytebites;
-- Uses the 'Bakery' category (crud/schema_hussein) and business_id 1 (crud_ali).
-- C
INSERT INTO food_items (business_id, category_id, name, description, original_price) VALUES
 (1, (SELECT category_id FROM categories WHERE name = 'Bakery'), 'Simit', 'Fresh sesame bagel', 20.00);
INSERT INTO food_item_allergens (item_id, allergen_id) VALUES
 ((SELECT item_id FROM food_items WHERE business_id = 1 AND name = 'Simit'),
  (SELECT allergen_id FROM allergens WHERE name = 'gluten'));
INSERT INTO listings (item_id, discounted_price, quantity_total, quantity_available, best_before) VALUES
 ((SELECT item_id FROM food_items WHERE business_id = 1 AND name = 'Simit'), 10.00, 15, 15, '2026-12-05 21:00:00');
-- R
SELECT l.listing_id, f.name, f.original_price, l.discounted_price, l.quantity_available, l.best_before
FROM listings l JOIN food_items f ON f.item_id = l.item_id
WHERE l.status = 'active' AND l.quantity_available > 0 AND l.best_before > NOW();
-- U
UPDATE listings SET discounted_price = 8.00 WHERE item_id = (SELECT item_id FROM food_items WHERE business_id = 1 AND name = 'Simit');
-- D
DELETE FROM food_item_allergens WHERE item_id = (SELECT item_id FROM food_items WHERE business_id = 1 AND name = 'Simit');
