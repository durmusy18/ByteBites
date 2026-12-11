USE bytebites;
-- Ali: integrity constraint tests for businesses and pickup_slots.
-- Each "Expected: ERROR" statement must fail. Everything runs in one transaction that is
-- rolled back at the end, so no test data stays in the database.
-- Requires the role triggers in sql/triggers/ (trg_businesses_roles_insert/update) to be loaded.
-- MySQL Workbench: turn off Query > "Stop Script Execution on Errors" (or run statements one by one).
-- Command line: mysql -u root -p --force < sql/tests_ali.sql

START TRANSACTION;

-- Test fixture: demo accounts from seed.py and one pending business with one future slot
SET @owner    := (SELECT user_id FROM users WHERE email = 'owner@bytebites.test');
SET @admin    := (SELECT user_id FROM users WHERE email = 'admin@bytebites.test');
SET @customer := (SELECT user_id FROM users WHERE email = 'customer@bytebites.test');
SET @slot_start := TIMESTAMP(CURDATE() + INTERVAL 7 DAY, '18:00:00');

INSERT INTO businesses (owner_id, name, business_type, address, district, phone,
                        opening_time, closing_time)
VALUES (@owner, 'Test Bakery', 'bakery', 'Test Street No: 1, Kadıköy/Istanbul', 'Kadıköy',
        '0532 000 00 00', '08:00:00', '22:00:00');
SET @biz := LAST_INSERT_ID();
INSERT INTO pickup_slots (business_id, start_time, end_time, capacity)
VALUES (@biz, @slot_start, @slot_start + INTERVAL 1 HOUR, 10);

-- ---------------------------------------------------------------- businesses

-- T1 trigger: owner_id must be a user with role owner                Expected: ERROR 1644
INSERT INTO businesses (owner_id, name, business_type, address, district, phone,
                        opening_time, closing_time)
VALUES (@customer, 'Customer Cafe', 'cafe', 'Test Street No: 2, Kadıköy/Istanbul', 'Kadıköy',
        '0532 000 00 01', '08:00:00', '22:00:00');

-- T2 trigger: reviewed_by must be a user with role admin (approval)  Expected: ERROR 1644
UPDATE businesses
SET approval_status = 'approved', reviewed_by = @customer, reviewed_at = NOW()
WHERE business_id = @biz;

-- T3 CHECK ((approval_status = 'pending') = (reviewed_by IS NULL))   Expected: ERROR 3819
INSERT INTO businesses (owner_id, name, business_type, address, district, phone,
                        opening_time, closing_time, approval_status, reviewed_at)
VALUES (@owner, 'No Reviewer Market', 'market', 'Test Street No: 3, Kadıköy/Istanbul', 'Kadıköy',
        '0532 000 00 02', '08:00:00', '22:00:00', 'approved', NOW());

-- T4 CHECK: reviewed_at is NULL exactly when pending                 Expected: ERROR 3819
UPDATE businesses
SET approval_status = 'approved', reviewed_by = @admin
WHERE business_id = @biz;

-- T5 CHECK: rejection_reason only when rejected                      Expected: ERROR 3819
UPDATE businesses SET rejection_reason = 'Address could not be verified.'
WHERE business_id = @biz;

-- T6 CHECK (closing_time > opening_time)                             Expected: ERROR 3819
UPDATE businesses SET closing_time = '07:00:00' WHERE business_id = @biz;

-- T7 CHECK: name has at least 2 non-space characters                 Expected: ERROR 3819
UPDATE businesses SET name = ' A ' WHERE business_id = @biz;

-- T8 CHECK: phone length 10-20                                       Expected: ERROR 3819
UPDATE businesses SET phone = '12345' WHERE business_id = @biz;

-- T9 CHECK: basic e-mail pattern                                     Expected: ERROR 3819
UPDATE businesses SET email = 'not-an-email' WHERE business_id = @biz;

-- T10 invalid ENUM business_type                                     Expected: ERROR 1265
UPDATE businesses SET business_type = 'bar' WHERE business_id = @biz;

-- T11 FK owner_id must exist                                         Expected: ERROR 1452
INSERT INTO businesses (owner_id, name, business_type, address, district, phone,
                        opening_time, closing_time)
VALUES (999999, 'Ghost Bakery', 'bakery', 'Test Street No: 4, Kadıköy/Istanbul', 'Kadıköy',
        '0532 000 00 03', '08:00:00', '22:00:00');

-- T12 1:N: the same owner can register a second business             Expected: OK, count >= 2
INSERT INTO businesses (owner_id, name, business_type, address, district, phone,
                        opening_time, closing_time)
VALUES (@owner, 'Test Bakery Two', 'bakery', 'Test Street No: 5, Kadıköy/Istanbul', 'Kadıköy',
        '0532 000 00 04', '08:00:00', '22:00:00');
SELECT COUNT(*) AS businesses_of_demo_owner FROM businesses WHERE owner_id = @owner;

-- T13 valid approval by an admin                                     Expected: OK, approved
UPDATE businesses
SET approval_status = 'approved', reviewed_by = @admin, reviewed_at = NOW()
WHERE business_id = @biz;
SELECT approval_status, reviewed_by = @admin AS reviewed_by_admin
FROM businesses WHERE business_id = @biz;

-- T14 FK owner_id ON DELETE RESTRICT: owner with businesses          Expected: ERROR 1451
DELETE FROM users WHERE user_id = @owner;

-- T15 FK reviewed_by ON DELETE RESTRICT: admin who approved          Expected: ERROR 1451
DELETE FROM users WHERE user_id = @admin;

-- T16 a business with reservation history cannot be deleted          Expected: ERROR 1451
--     (the cascade reaches its listings, which reservation_items protects with ON DELETE RESTRICT)
SET @biz_with_res := (SELECT s.business_id
                      FROM reservations r JOIN pickup_slots s ON s.slot_id = r.slot_id
                      ORDER BY r.reservation_id LIMIT 1);
DELETE FROM businesses WHERE business_id = @biz_with_res;

-- ---------------------------------------------------------------- pickup_slots

-- T17 UNIQUE (business_id, start_time)                               Expected: ERROR 1062
INSERT INTO pickup_slots (business_id, start_time, end_time, capacity)
VALUES (@biz, @slot_start, @slot_start + INTERVAL 30 MINUTE, 5);

-- T18 CHECK (end_time > start_time)                                  Expected: ERROR 3819
INSERT INTO pickup_slots (business_id, start_time, end_time, capacity)
VALUES (@biz, @slot_start + INTERVAL 2 HOUR, @slot_start + INTERVAL 2 HOUR, 5);

-- T19 CHECK: end_time on the same day as start_time                  Expected: ERROR 3819
INSERT INTO pickup_slots (business_id, start_time, end_time, capacity)
VALUES (@biz, @slot_start + INTERVAL 5 HOUR, @slot_start + INTERVAL 7 HOUR, 5);

-- T20 CHECK (capacity BETWEEN 1 AND 200): capacity = 0               Expected: ERROR 3819
INSERT INTO pickup_slots (business_id, start_time, end_time, capacity)
VALUES (@biz, @slot_start + INTERVAL 1 HOUR, @slot_start + INTERVAL 2 HOUR, 0);

-- T21 CHECK (capacity BETWEEN 1 AND 200): capacity = 201             Expected: ERROR 3819
INSERT INTO pickup_slots (business_id, start_time, end_time, capacity)
VALUES (@biz, @slot_start + INTERVAL 1 HOUR, @slot_start + INTERVAL 2 HOUR, 201);

-- T22 invalid ENUM status                                            Expected: ERROR 1265
UPDATE pickup_slots SET status = 'closed' WHERE business_id = @biz;

-- T23 FK business_id must exist                                      Expected: ERROR 1452
INSERT INTO pickup_slots (business_id, start_time, end_time, capacity)
VALUES (999999, @slot_start, @slot_start + INTERVAL 1 HOUR, 5);

-- T24 deleting a business without reservations cascades to its slots Expected: OK, 0 0
DELETE FROM businesses WHERE business_id = @biz;
SELECT (SELECT COUNT(*) FROM businesses   WHERE business_id = @biz) AS businesses,
       (SELECT COUNT(*) FROM pickup_slots WHERE business_id = @biz) AS slots;

ROLLBACK;
