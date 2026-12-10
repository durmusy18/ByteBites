USE bytebites;
-- Arda: complex queries Q-01 and Q-11 (M2 Section 9).
-- The SET lines are example inputs; in Flask they are %s parameters, and a filter
-- the user leaves empty is simply not added to the WHERE clause.

-- Q-01: Listing search with filters (FR-12, NFR-05, NFR-06)
-- Example: listings in Sarıyer, at most 150 TL, without gluten or milk,
-- with a pickup slot in the next 24 hours; best discount first, first page.
SET @district   := 'Sarıyer';
SET @max_price  := 150.00;
SET @win_start  := NOW();
SET @win_end    := NOW() + INTERVAL 1 DAY;

SELECT l.listing_id,
       f.name  AS item,
       c.name  AS category,
       b.name  AS business,
       b.district,
       f.original_price,
       l.discounted_price,
       ROUND(100 * (1 - l.discounted_price / f.original_price)) AS discount_pct,
       l.quantity_available,
       l.best_before
FROM listings l
JOIN food_items f ON f.item_id     = l.item_id
JOIN businesses b ON b.business_id = f.business_id
JOIN categories c ON c.category_id = f.category_id
JOIN users o      ON o.user_id     = b.owner_id
WHERE b.approval_status = 'approved'          -- customer-facing visibility
  AND o.status = 'active'                     -- owner not suspended or deleted
  AND f.is_active = TRUE
  AND l.status = 'active'
  AND l.quantity_available > 0                -- derived: not sold out
  AND l.best_before > NOW()                   -- derived: not expired
  AND b.district = @district                  -- optional filters
  AND l.discounted_price <= @max_price
  AND f.allergens_known = TRUE                -- only when an allergen filter is used
  AND NOT EXISTS (SELECT 1
                  FROM food_item_allergens fa
                  JOIN allergens a ON a.allergen_id = fa.allergen_id
                  WHERE fa.item_id = f.item_id
                    AND a.name IN ('gluten', 'milk'))
  AND EXISTS (SELECT 1                        -- a bookable pickup slot exists
              FROM pickup_slots s
              WHERE s.business_id = b.business_id
                AND s.status = 'open'
                AND s.start_time > NOW()
                AND s.start_time BETWEEN @win_start AND @win_end
                AND s.end_time <= l.best_before
                AND s.capacity > (SELECT COUNT(*)  -- remaining capacity > 0
                                  FROM reservations r
                                  WHERE r.slot_id = s.slot_id
                                    AND r.status IN ('pending', 'confirmed', 'picked_up', 'no_show')))
ORDER BY discount_pct DESC, l.best_before
LIMIT 20 OFFSET 0;

-- Q-11: Listings expiring soon with stock (FR-11, FR-12)
-- Last-chance offers: best_before within the next 2 hours, nearest first.
SELECT l.listing_id,
       f.name AS item,
       b.name AS business,
       b.district,
       l.discounted_price,
       l.quantity_available,
       l.best_before,
       TIMESTAMPDIFF(MINUTE, NOW(), l.best_before) AS minutes_left
FROM listings l
JOIN food_items f ON f.item_id     = l.item_id
JOIN businesses b ON b.business_id = f.business_id
JOIN users o      ON o.user_id     = b.owner_id
WHERE b.approval_status = 'approved'
  AND o.status = 'active'
  AND f.is_active = TRUE
  AND l.status = 'active'
  AND l.quantity_available > 0
  AND l.best_before > NOW()
  AND l.best_before <= NOW() + INTERVAL 2 HOUR
  AND EXISTS (SELECT 1                        -- same bookable-slot rule as Q-01
              FROM pickup_slots s
              WHERE s.business_id = b.business_id
                AND s.status = 'open'
                AND s.start_time > NOW()
                AND s.end_time <= l.best_before
                AND s.capacity > (SELECT COUNT(*)
                                  FROM reservations r
                                  WHERE r.slot_id = s.slot_id
                                    AND r.status IN ('pending', 'confirmed', 'picked_up', 'no_show')))
ORDER BY l.best_before
LIMIT 20 OFFSET 0;
