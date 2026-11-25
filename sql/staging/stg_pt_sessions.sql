-- stg_pt_sessions
-- One row per personal training session. A blank package_id means a free
-- intro session (expected). The 19 sessions after a member's cancellation
-- date (notebook 02) are handled in the marts, where cancellations are joined.

CREATE OR REPLACE TABLE stg_pt_sessions AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/pt_sessions.csv')
)

SELECT
    session_id,
    member_id,
    trainer_id,
    session_datetime,
    session_type,
    package_id
FROM source;
