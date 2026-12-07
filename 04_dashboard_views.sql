-- 04_dashboard_views.sql
-- Small, aggregated views that feed the Power BI dashboard.

-- ---------------------------------------------------------------
-- 1. Monthly trend (from Q3): volume, share still open, median resolution
--    Grouped by CREATION month, since the export only has 2025 creations.
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_monthly_trend AS
WITH monthly AS (
    SELECT DATE_TRUNC('month', created_date)::date AS month,
           COUNT(*) AS total_requests,
           COUNT(*) FILTER (WHERE closed_date IS NULL) AS still_open,
           ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY resolution_hours) / 24)::numeric, 1)
               AS median_resolution_days
    FROM requests_clean
    GROUP BY DATE_TRUNC('month', created_date)
)
SELECT month,
       total_requests,
       ROUND(still_open::numeric / total_requests * 100, 1) AS pct_still_open,
       median_resolution_days,
       ROUND((total_requests - LAG(total_requests) OVER (ORDER BY month))::numeric
             / LAG(total_requests) OVER (ORDER BY month) * 100, 1) AS volume_change_pct
FROM monthly;

-- ---------------------------------------------------------------
-- 2. Median resolution time by agency (from Q1A)
--    Closed requests only; agencies under 1,000 closed requests excluded.
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_agency_medians AS
SELECT agency,
       COUNT(*) AS closed_requests,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY resolution_hours) / 24)::numeric, 1)
           AS median_resolution_days
FROM requests_clean
WHERE closed_date IS NOT NULL
GROUP BY agency
HAVING COUNT(*) >= 1000;

-- ---------------------------------------------------------------
-- 3. Top 3 complaint types per borough (from Q6)
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_borough_top3 AS
WITH counts AS (
    SELECT borough,
           complaint_type,
           COUNT(*) AS requests
    FROM requests_clean
    WHERE borough IS NOT NULL
      AND borough <> 'Unspecified'
    GROUP BY borough, complaint_type
),
ranked AS (
    SELECT borough,
           complaint_type,
           requests,
           RANK() OVER (PARTITION BY borough ORDER BY requests DESC) AS rnk,
           ROUND(requests::numeric
                 / SUM(requests) OVER (PARTITION BY borough) * 100, 1) AS pct_of_borough
    FROM counts
)
SELECT borough, rnk, complaint_type, requests, pct_of_borough
FROM ranked
WHERE rnk <= 3;

-- ---------------------------------------------------------------
-- 4. Daily complaints + weather (from Q4 and Q5)
--    One row per day. Starts from weather_daily so days with zero
--    complaints of a type still appear (as 0) instead of dropping out.
-- ---------------------------------------------------------------
CREATE OR REPLACE VIEW v_daily_weather_complaints AS
WITH daily AS (
    SELECT created_date::date AS day,
           COUNT(*) AS total_complaints,
           COUNT(*) FILTER (WHERE complaint_type = 'Heat/Hot Water') AS heat_complaints,
           COUNT(*) FILTER (WHERE complaint_type ILIKE 'noise%') AS noise_complaints
    FROM requests_clean
    GROUP BY created_date::date
)
SELECT w.obs_date AS day,
       COALESCE(d.total_complaints, 0) AS total_complaints,
       COALESCE(d.heat_complaints, 0) AS heat_complaints,
       COALESCE(d.noise_complaints, 0) AS noise_complaints,
       w.temp_min_f,
       w.temp_max_f,
       w.precip_in
FROM weather_daily w
LEFT JOIN daily d ON d.day = w.obs_date;