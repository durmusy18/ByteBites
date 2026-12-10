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

INSERT INTO allergens (name) VALUES
 ('gluten'), ('crustaceans'), ('eggs'), ('fish'), ('peanuts'), ('soy'), ('milk'),
 ('nuts'), ('celery'), ('mustard'), ('sesame'), ('sulphites'),
 ('lupin'), ('molluscs');
