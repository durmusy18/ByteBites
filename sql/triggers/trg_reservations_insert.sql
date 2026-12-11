USE bytebites;

DROP TRIGGER IF EXISTS trg_reservations_insert;

DELIMITER //

CREATE TRIGGER trg_reservations_insert
BEFORE INSERT ON reservations
FOR EACH ROW
BEGIN
    IF (SELECT role FROM users WHERE user_id = NEW.customer_id) <> 'customer' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'reservations.customer_id must reference a user with role customer';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pickup_slots
        WHERE slot_id = NEW.slot_id
          AND status = 'open'
          AND start_time > CASE
              WHEN COALESCE(@seeding, 0) = 1 THEN NEW.created_at
              ELSE NOW()
          END
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'the pickup slot is cancelled or has already started';
    END IF;
END//

DELIMITER ;