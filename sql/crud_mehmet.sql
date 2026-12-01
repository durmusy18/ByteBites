USE bytebites;

INSERT INTO reservations (customer_id, slot_id, pickup_code, status)
VALUES (
    2,          -- Example customer_id. This customer does not exist yet. 
    5,          -- Example slot_id. This pickup slot does not exist yet. 
    'DEMO0001',
    'confirmed'
);

-- READ
-- If you change the customer_id above, use the same ID here.
SELECT reservation_id, pickup_code, status, created_at
FROM reservations
WHERE customer_id = 2
ORDER BY created_at DESC, reservation_id DESC;
