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