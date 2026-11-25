-- stg_class_bookings
-- One row per class booking. No cleaning needed on its own (notebook 01).
-- The 1,072 bookings by Base-access members (notebook 02) are kept; checking
-- them needs the billing table, so that happens in the marts.

CREATE OR REPLACE TABLE stg_class_bookings AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/class_bookings.csv')
)

SELECT
    booking_id,
    member_id,
    location_id,
    class_type,
    class_datetime,
    booked_at,
    attended,
    cancelled_booking
FROM source;
