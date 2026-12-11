USE bytebites;


DELIMITER //

CREATE TRIGGER trg_businesses_roles_insert
BEFORE INSERT ON businesses
FOR EACH ROW
BEGIN
  IF (SELECT role FROM users WHERE user_id = NEW.owner_id) <> 'owner' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'businesses.owner_id must reference a user with role owner';
  END IF;
  IF NEW.reviewed_by IS NOT NULL
     AND (SELECT role FROM users WHERE user_id = NEW.reviewed_by) <> 'admin' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'businesses.reviewed_by must reference a user with role admin';
  END IF;
END//

DELIMITER ;
