USE bytebites;

DROP TRIGGER IF EXISTS trg_reservation_items_insert;

DELIMITER //

CREATE TRIGGER trg_reservation_items_insert
BEFORE INSERT ON reservation_items
FOR EACH ROW
BEGIN
    DECLARE v_slot_business INT;
    DECLARE v_slot_end DATETIME;
    DECLARE v_reserved_at DATETIME;
    DECLARE v_item_business INT;
    DECLARE v_best_before DATETIME;

    SELECT s.business_id, s.end_time, r.created_at
    INTO v_slot_business, v_slot_end, v_reserved_at
    FROM reservations r
    JOIN pickup_slots s ON s.slot_id = r.slot_id
    WHERE r.reservation_id = NEW.reservation_id;

    SELECT f.business_id, l.best_before
    INTO v_item_business, v_best_before
    FROM listings l
    JOIN food_items f ON f.item_id = l.item_id
    WHERE l.listing_id = NEW.listing_id;

    IF v_item_business <> v_slot_business THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'all listings in a reservation must belong to the business of the pickup slot';
    END IF;

    IF v_best_before < v_slot_end THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'the listing expires before the end of the pickup slot';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM listings l
        JOIN food_items f ON f.item_id = l.item_id
        JOIN businesses b ON b.business_id = f.business_id
        WHERE l.listing_id = NEW.listing_id
          AND (
              l.status = 'active'
              OR (
                  COALESCE(@seeding, 0) = 1
                  AND l.status = 'cancelled'
                  AND v_reserved_at <= l.updated_at
              )
          )
          AND l.best_before > CASE
              WHEN COALESCE(@seeding, 0) = 1 THEN v_reserved_at
              ELSE NOW()
          END
          AND f.is_active = TRUE
          AND b.approval_status = 'approved'
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'the listing is not bookable right now';
    END IF;
END//

DELIMITER ;