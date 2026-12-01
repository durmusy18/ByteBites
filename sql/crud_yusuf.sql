-- C
INSERT INTO reviews (reservation_id, rating, comment) VALUES (1, 5, 'Eline saglik ustam sifa hazirlamis');
INSERT INTO favorites (customer_id, business_id) VALUES (2, 1);
-- R
SELECT * FROM reviews WHERE reservation_id = 1;
SELECT * FROM favorites WHERE customer_id = 2;
-- U
UPDATE reviews SET owner_reply = 'Eyv kingo :)))', replied_at = NOW() WHERE review_id = 1;
-- D
DELETE FROM favorites WHERE customer_id = 2 AND business_id = 1;
