USE bytebites;

-- Arda: a CHECK sees only its own row and cannot use NOW() or other tables,
-- so this rule is a trigger. Run after seed.py has finished loading data.
DELIMITER //

-- NFR-03: same rule when the price changes; FR-13: best_before cannot be
-- moved before the end of a slot that already has a pending/confirmed reservation
CREATE TRIGGER trg_listings_update
BEFORE UPDATE ON listings
FOR EACH ROW
BEGIN
  IF (NEW.discounted_price <> OLD.discounted_price OR NEW.item_id <> OLD.item_id)
     AND NEW.discounted_price >= (SELECT original_price FROM food_items WHERE item_id = NEW.item_id) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'discounted_price must be lower than the original_price of the food item';
  END IF;

  IF NEW.best_before < OLD.best_before AND EXISTS (
       SELECT 1
       FROM reservation_items ri
       JOIN reservations r  ON r.reservation_id = ri.reservation_id
       JOIN pickup_slots s ON s.slot_id = r.slot_id
       WHERE ri.listing_id = NEW.listing_id
         AND r.status IN ('pending', 'confirmed')
         AND s.end_time > NEW.best_before) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'best_before cannot be earlier than the end of a reserved pickup slot';
  END IF;
END//

DELIMITER ;
