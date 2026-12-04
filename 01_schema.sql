-- 01_schema.sql
-- NYC 311 service requests (2025) + daily weather
-- Database: nyc311 (PostgreSQL)

-- ---------------------------------------------------------------
-- Staging table: raw NYC 311 export, every column as TEXT so the
-- import never fails on messy values.
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS staging_311 (
  "unique_key" TEXT,
  "created_date" TEXT,
  "closed_date" TEXT,
  "agency" TEXT,
  "agency_name" TEXT,
  "problem_formerly_complaint_type" TEXT,
  "problem_detail_formerly_descriptor" TEXT,
  "additional_details" TEXT,
  "location_type" TEXT,
  "incident_zip" TEXT,
  "incident_address" TEXT,
  "street_name" TEXT,
  "cross_street_1" TEXT,
  "cross_street_2" TEXT,
  "intersection_street_1" TEXT,
  "intersection_street_2" TEXT,
  "address_type" TEXT,
  "city" TEXT,
  "landmark" TEXT,
  "facility_type" TEXT,
  "status" TEXT,
  "due_date" TEXT,
  "resolution_description" TEXT,
  "resolution_action_updated_date" TEXT,
  "community_board" TEXT,
  "council_district" TEXT,
  "police_precinct" TEXT,
  "bbl" TEXT,
  "borough" TEXT,
  "x_coordinate_state_plane" TEXT,
  "y_coordinate_state_plane" TEXT,
  "open_data_channel_type" TEXT,
  "park_facility_name" TEXT,
  "park_borough" TEXT,
  "vehicle_type" TEXT,
  "taxi_company_borough" TEXT,
  "taxi_pick_up_location" TEXT,
  "bridge_highway_name" TEXT,
  "bridge_highway_direction" TEXT,
  "road_ramp" TEXT,
  "bridge_highway_segment" TEXT,
  "latitude" TEXT,
  "longitude" TEXT,
  "location" TEXT
);

-- ---------------------------------------------------------------
-- Clean tables
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS requests_311 (
    unique_key      BIGINT PRIMARY KEY,
    created_date    TIMESTAMP,
    closed_date     TIMESTAMP,
    agency          VARCHAR(20),
    agency_name     TEXT,
    complaint_type  TEXT,
    descriptor      TEXT,
    borough         TEXT,
    incident_zip    TEXT,   -- TEXT on purpose: ZIPs have leading zeros and messy values
    status          TEXT
);

CREATE TABLE IF NOT EXISTS weather_daily (
    obs_date    DATE PRIMARY KEY,
    temp_max_f  NUMERIC,
    temp_min_f  NUMERIC,
    precip_in   NUMERIC
);

CREATE TABLE IF NOT EXISTS zip_population ( -- Will use later for per capita questions 
    zip         TEXT PRIMARY KEY,
    population  INTEGER
);

-- ---------------------------------------------------------------
-- Loading the data (run these outside the Query Tool)
-- ---------------------------------------------------------------
-- psql (PowerShell), adjust the version folder and file paths:
--   & "C:\Program Files\PostgreSQL\19\bin\psql.exe" -U postgres -d nyc311 -c "\copy weather_daily FROM 'C:/Users/Patron/Downloads/weather_2025.csv' CSV HEADER"
--   & "C:\Program Files\PostgreSQL\19\bin\psql.exe" -U postgres -d nyc311 -c "\copy staging_311 FROM 'C:/Users/Patron/Downloads/311_2025.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')"
-- Note: ENCODING 'UTF8' is required on Windows, otherwise psql defaults
-- to WIN1252 and fails on special characters.

-- ---------------------------------------------------------------
-- Copy staging -> clean table (dates arrive as 'MM/DD/YYYY HH12:MI:SS AM')
-- ON CONFLICT makes this safe to rerun.
-- ---------------------------------------------------------------
INSERT INTO requests_311
SELECT unique_key::BIGINT,
       to_timestamp(NULLIF(created_date,''), 'MM/DD/YYYY HH12:MI:SS AM'),
       to_timestamp(NULLIF(closed_date,''),  'MM/DD/YYYY HH12:MI:SS AM'),
       agency, agency_name,
       problem_formerly_complaint_type,
       problem_detail_formerly_descriptor,
       borough, incident_zip, status
FROM staging_311
ON CONFLICT (unique_key) DO NOTHING;