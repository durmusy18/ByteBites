USE ByteBites;
-- C
INSERT INTO users (full_name, email, phone, password_hash, role, district) VALUES 
    ('Ali Efe Ucar', 'ucartest@bytebites.com', '05003334455', 'pAssWord33', 'owner', 'Kadikoy');
INSERT INTO businesses (owner_id, name, business_type, description, address, district, phone, email, opening_time, closing_time)
VALUES (
    (SELECT user_id FROM users WHERE email = 'ucartest@bytebites.com'),
    'Simit Sarayi', 'bakery', 'Gunluk taze simit ve pogaca', 'Bagdat Cad. No:12', 'Kadikoy',
    '05321234567', 'info@simitsarayi.com', '07:00:00', '22:00:00'
);
INSERT INTO pickup_slots (business_id, start_time, end_time, capacity) VALUES 
    (1, '2026-12-05 20:00:00', '2026-12-05 21:00:00', 15);
-- R
SELECT * FROM businesses WHERE district = 'Kadikoy';
SELECT * FROM pickup_slots WHERE business_id = 1;
-- U
UPDATE businesses SET approval_status = 'approved', reviewed_by = 1, reviewed_at = NOW() WHERE business_id = 1;
-- D
DELETE FROM pickup_slots WHERE business_id = 1 AND start_time = '2026-12-05 20:00:00';
