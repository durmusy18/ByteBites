DROP DATABASE IF EXISTS bytebites;
CREATE DATABASE bytebites;
USE bytebites;
CREATE TABLE users (
  user_id INT AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(100) NOT NULL,
  email VARCHAR(255) NOT NULL UNIQUE,
  phone VARCHAR(20) NULL,
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('customer','owner','admin') NOT NULL DEFAULT 'customer',
  district VARCHAR(50) NULL,
  status ENUM('active','suspended','deleted') NOT NULL DEFAULT 'active',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  last_login_at DATETIME NULL,
  INDEX (role, status)
) ENGINE=InnoDB;

CREATE TABLE categories (
  category_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(50) NOT NULL UNIQUE,
  description VARCHAR(255) NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE businesses (
  business_id      INT            PRIMARY KEY AUTO_INCREMENT,
  owner_id         INT            NOT NULL,
  reviewed_by      INT            NULL,
  name             VARCHAR(120)   NOT NULL,
  business_type    ENUM('restaurant','cafe','bakery','market') NOT NULL,
  description      TEXT           NULL,
  address          VARCHAR(255)   NOT NULL,
  district         VARCHAR(50)    NOT NULL,
  phone            VARCHAR(20)    NOT NULL,
  email            VARCHAR(255)   NULL,
  opening_time     TIME           NOT NULL,
  closing_time     TIME           NOT NULL,
  approval_status  ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  reviewed_at      DATETIME       NULL,
  rejection_reason VARCHAR(255)   NULL,
  created_at       DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at       DATETIME       NULL DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (owner_id)    REFERENCES users (user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (reviewed_by) REFERENCES users (user_id) ON DELETE SET NULL ON UPDATE CASCADE,
  UNIQUE (owner_id),
  INDEX (district, approval_status),
  CHECK (CHAR_LENGTH(REPLACE(name, ' ', '')) >= 2),
  CHECK (CHAR_LENGTH(phone) BETWEEN 10 AND 20),
  CHECK (email IS NULL OR email LIKE '_%@_%._%'),
  CHECK (closing_time > opening_time),
  CHECK ((approval_status = 'pending'  AND reviewed_at IS NULL)
      OR (approval_status <> 'pending' AND reviewed_at IS NOT NULL)),
  CHECK (rejection_reason IS NULL OR approval_status = 'rejected')
) ENGINE=InnoDB;

CREATE TABLE pickup_slots (
  slot_id      INT                PRIMARY KEY AUTO_INCREMENT,
  business_id  INT                NOT NULL,
  start_time   DATETIME           NOT NULL,
  end_time     DATETIME           NOT NULL,
  capacity     SMALLINT UNSIGNED  NOT NULL,
  status       ENUM('open','cancelled') NOT NULL DEFAULT 'open',
  created_at   DATETIME           NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (business_id) REFERENCES businesses (business_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CHECK (end_time > start_time),
  CHECK (DATE(end_time) = DATE(start_time)),
  CHECK (capacity BETWEEN 1 AND 200)
) ENGINE=InnoDB;

CREATE TABLE allergens (
  allergen_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(30) NOT NULL UNIQUE
) ENGINE=InnoDB;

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
) ENGINE=InnoDB;

CREATE TABLE food_item_allergens (
  item_id INT NOT NULL,
  allergen_id INT NOT NULL,
  PRIMARY KEY (item_id, allergen_id),
  INDEX (allergen_id),
  FOREIGN KEY (item_id) REFERENCES food_items(item_id) ON DELETE CASCADE,
  FOREIGN KEY (allergen_id) REFERENCES allergens(allergen_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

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
) ENGINE=InnoDB;

CREATE TABLE reservations (
    reservation_id INT NOT NULL AUTO_INCREMENT,
    customer_id INT NOT NULL,
    slot_id INT NOT NULL,
    pickup_code CHAR(8) NOT NULL,
    pickup_address VARCHAR(255) NOT NULL,
    status ENUM('pending', 'confirmed', 'picked_up', 'no_show', 'cancelled')
        NOT NULL DEFAULT 'pending',
    picked_up_at DATETIME NULL DEFAULT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NULL DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP,

    PRIMARY KEY (reservation_id),
    UNIQUE KEY uq_reservations_pickup_code (pickup_code),
    KEY idx_reservations_customer_status (customer_id, status),

    CONSTRAINT fk_reservations_customer FOREIGN KEY (customer_id)
        REFERENCES users (user_id) ON DELETE RESTRICT,
    CONSTRAINT fk_reservations_slot FOREIGN KEY (slot_id)
        REFERENCES pickup_slots (slot_id) ON DELETE RESTRICT,
    CONSTRAINT chk_reservations_picked_up_at
        CHECK ((status = 'picked_up') = (picked_up_at IS NOT NULL))
) ENGINE=InnoDB;

CREATE TABLE reservation_items (
    reservation_id INT NOT NULL,
    listing_id INT NOT NULL,
    quantity SMALLINT UNSIGNED NOT NULL,
    unit_price DECIMAL(8,2) NOT NULL,
    original_unit_price DECIMAL(8,2) NOT NULL,

    PRIMARY KEY (reservation_id, listing_id),

    CONSTRAINT fk_reservation_items_reservation FOREIGN KEY (reservation_id)
        REFERENCES reservations (reservation_id) ON DELETE CASCADE,
    CONSTRAINT fk_reservation_items_listing FOREIGN KEY (listing_id)
        REFERENCES listings (listing_id) ON DELETE RESTRICT,
    CONSTRAINT chk_reservation_items_quantity
        CHECK (quantity > 0),
    CONSTRAINT chk_reservation_items_unit_price
        CHECK (unit_price > 0),
    CONSTRAINT chk_reservation_items_original_unit_price
        CHECK (original_unit_price > 0),
    CONSTRAINT chk_reservation_items_discount
        CHECK (original_unit_price > unit_price)
) ENGINE=InnoDB;

CREATE VIEW v_reservation_total AS
SELECT
    reservation_id,
    SUM(quantity * unit_price) AS total_amount
FROM reservation_items
GROUP BY reservation_id;

CREATE VIEW v_slot_capacity AS
SELECT
    s.slot_id,
    s.business_id,
    s.start_time,
    s.end_time,
    s.capacity,
    s.status,
    s.capacity - COUNT(r.reservation_id) AS remaining
FROM pickup_slots s
LEFT JOIN reservations r
    ON r.slot_id = s.slot_id
    AND r.status <> 'cancelled'
GROUP BY s.slot_id;



CREATE TABLE reviews (
  review_id INT AUTO_INCREMENT PRIMARY KEY,
  reservation_id INT NOT NULL UNIQUE,
  removed_by INT NULL,
  rating TINYINT UNSIGNED NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment TEXT NULL,
  owner_reply TEXT NULL,
  replied_at DATETIME NULL,
  status ENUM('visible','removed') NOT NULL DEFAULT 'visible',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NULL ON UPDATE CURRENT_TIMESTAMP,
  CHECK (owner_reply IS NULL OR replied_at IS NOT NULL),
  FOREIGN KEY (reservation_id) REFERENCES reservations(reservation_id) ON DELETE CASCADE,
  FOREIGN KEY (removed_by) REFERENCES users(user_id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE favorites (
  customer_id INT NOT NULL,
  business_id INT NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (customer_id, business_id),
  FOREIGN KEY (customer_id) REFERENCES users(user_id) ON DELETE CASCADE,
  FOREIGN KEY (business_id) REFERENCES businesses(business_id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE VIEW v_slot_capacity AS
SELECT
    s.slot_id,
    s.business_id,
    s.start_time,
    s.end_time,
    s.capacity,
    s.status,
    s.capacity - COUNT(r.reservation_id) AS remaining
FROM pickup_slots s
LEFT JOIN reservations r
    ON r.slot_id = s.slot_id
    AND r.status <> 'cancelled'
GROUP BY s.slot_id;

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