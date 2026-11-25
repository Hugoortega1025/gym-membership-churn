-- stg_contacts
-- One row per message the gym sent a member: automated "we miss you"
-- emails, the 2025 price notice emails, and the spring 2026 pilot texts.
-- No cleaning needed (notebook 01). Blank offer and sent_by_location_id are
-- expected for the emails, which have no offer and are not sent by a location.

CREATE OR REPLACE TABLE stg_contacts AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/contacts.csv')
)

SELECT
    contact_id,
    member_id,
    contact_date,
    contact_type,
    campaign,
    offer,
    sent_by_location_id
FROM source;
