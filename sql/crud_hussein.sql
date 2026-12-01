-- C
INSERT INTO users (full_name,email,password_hash) VALUES ('Ali Veli','ali@x.com','hash3');
-- R
SELECT * FROM users WHERE email = 'ali@x.com';
-- U
UPDATE users SET status = 'suspended' WHERE email = 'ali@x.com';
-- D
DELETE FROM categories WHERE name = 'Desserts';
