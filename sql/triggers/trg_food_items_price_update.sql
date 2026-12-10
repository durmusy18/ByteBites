USE bytebites;

-- Arda: a CHECK sees only its own row and cannot use NOW() or other tables,
-- so this rule is a trigger. Run after seed.py has finished loading data.
DELIMITER //

-- NFR-03: the original price cannot drop to or below the discounted price
-- of an active listing (status = 'active' and not expired)
CREATE TRIGGER trg_food_items_price_update
BEFORE UPDATE ON food_items
FOR EACH ROW
BEGIN
  IF NEW.original_price < OLD.original_price AND EXISTS (
       SELECT 1
       FROM listings l
       WHERE l.item_id = NEW.item_id
         AND l.status = 'active'
         AND l.best_before > NOW()
         AND l.discounted_price >= NEW.original_price) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'original_price must stay above the discounted_price of active listings';
  END IF;
END//

DELIMITER ;
