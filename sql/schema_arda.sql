USE bytebites;
-- Arda: food_items, allergens, food_item_allergens, listings
-- Needs categories (Hussein) and businesses (Ali) first.
-- The triggers also read reservations, reservation_items (Mehmet) and pickup_slots (Ali).

CREATE TABLE allergens (
  allergen_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(30) NOT NULL UNIQUE
);

CREATE TABLE food_items (
  item_id INT AUTO_INCREMENT PRIMARY KEY,
  business_id INT NOT NULL,
  category_id INT NOT NULL,
  name VARCHAR(120) NOT NULL,
  description TEXT NULL,
  original_price DECIMAL(8,2) NOT NULL CHECK (original_price > 0),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  allergens_known BOOLEAN NOT NULL DEFAULT FALSE,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (business_id, name),
  FOREIGN KEY (business_id) REFERENCES businesses(business_id) ON DELETE CASCADE,
  FOREIGN KEY (category_id) REFERENCES categories(category_id) ON DELETE RESTRICT
);

CREATE TABLE food_item_allergens (
  item_id INT NOT NULL,
  allergen_id INT NOT NULL,
  PRIMARY KEY (item_id, allergen_id),
  INDEX (allergen_id),
  FOREIGN KEY (item_id) REFERENCES food_items(item_id) ON DELETE CASCADE,
  FOREIGN KEY (allergen_id) REFERENCES allergens(allergen_id) ON DELETE RESTRICT
);

-- sold out (quantity_available = 0) and expired (best_before < NOW()) are derived in queries
CREATE TABLE listings (
  listing_id INT AUTO_INCREMENT PRIMARY KEY,
  item_id INT NOT NULL,
  discounted_price DECIMAL(8,2) NOT NULL CHECK (discounted_price > 0),
  quantity_total SMALLINT UNSIGNED NOT NULL CHECK (quantity_total > 0),
  quantity_available SMALLINT UNSIGNED NOT NULL,
  best_before DATETIME NOT NULL,
  status ENUM('active','cancelled') NOT NULL DEFAULT 'active',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NULL ON UPDATE CURRENT_TIMESTAMP,
  CHECK (quantity_available <= quantity_total),
  CHECK (best_before > created_at),
  INDEX (status, best_before),
  FOREIGN KEY (item_id) REFERENCES food_items(item_id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------
-- Triggers (Arda): rules a CHECK cannot express, because a CHECK
-- sees only its own row and cannot use NOW()
-- ---------------------------------------------------------------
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

INSERT INTO allergens (name) VALUES
 ('gluten'), ('crustaceans'), ('eggs'), ('fish'), ('peanuts'), ('soy'), ('milk'),
 ('nuts'), ('celery'), ('mustard'), ('sesame'), ('sulphites'),
 ('lupin'), ('molluscs');
