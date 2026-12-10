USE bytebites;

-- FR-13: validate the customer's role and the pickup slot.
-- Run after seed.py has finished loading historical data.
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
          AND start_time > NOW()
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'the pickup slot is cancelled or has already started';
    END IF;
END//

DELIMITER ;
