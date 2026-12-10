USE bytebites;

-- Arda: a CHECK sees only its own row and cannot use NOW() or other tables,
-- so this rule is a trigger. Run after seed.py has finished loading data.
DELIMITER //

-- NFR-03: a new listing must be cheaper than its food item
CREATE TRIGGER trg_listings_price_insert
BEFORE INSERT ON listings
FOR EACH ROW
BEGIN
  IF NEW.discounted_price >= (SELECT original_price FROM food_items WHERE item_id = NEW.item_id) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'discounted_price must be lower than the original_price of the food item';
  END IF;
END//

DELIMITER ;
