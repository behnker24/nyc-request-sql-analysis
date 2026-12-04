-- 02_cleaning.sql
-- Profile the raw data, then build a clean view for analysis.

-- ---------------------------------------------------------------
-- Data quality profile: how messy is the raw data?
-- ---------------------------------------------------------------
SELECT
  COUNT(*) AS total,
  COUNT(*) FILTER (WHERE closed_date IS NULL) AS still_open,
  COUNT(*) FILTER (WHERE closed_date < created_date) AS closed_before_created,
  COUNT(*) FILTER (WHERE incident_zip IS NULL OR incident_zip !~ '^\d{5}$') AS bad_zip,
  COUNT(*) FILTER (WHERE borough IS NULL OR borough = 'Unspecified') AS bad_borough
FROM requests_311;

-- ---------------------------------------------------------------
-- Clean view:
--   * standardize capitalization of complaint type and borough
--   * null out invalid ZIP codes instead of dropping the rows
--   * drop rows where the close date is before the creation date
--   * add resolution time in hours
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW requests_clean AS
SELECT unique_key, created_date, closed_date, agency, agency_name,
       INITCAP(complaint_type) AS complaint_type,
       descriptor,
       INITCAP(borough) AS borough,
       CASE WHEN incident_zip ~ '^\d{5}$' THEN incident_zip END AS zip,
       status,
       EXTRACT(EPOCH FROM (closed_date - created_date)) / 3600.0 AS resolution_hours
FROM requests_311
WHERE closed_date IS NULL OR closed_date >= created_date;