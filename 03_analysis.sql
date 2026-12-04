-- 03_analysis.sql

-- ---------------------------------------------------------------

-- Q1A: What is each agency median resolution time 

SELECT agency,
       COUNT(*) AS closed_requests,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY resolution_hours) / 24)::numeric, 1)
           AS median_resolution_days -- PERCENTILE_CONT at 0.5 calculates the median
FROM requests_clean
WHERE closed_date IS NOT NULL
GROUP BY agency
HAVING COUNT(*) >= 1000 -- Skipped agenicies with fewer than 1,000 closed requests so sample sizes are bigger
ORDER BY median_resolution_days DESC;
-- Results: EDC is by far the largest median resolution days at around 328.8 days

-- Q1B: What is the median resloution time for each complaint type

SELECT complaint_type,
       COUNT(*) AS closed_requests,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY resolution_hours) / 24)::numeric, 1)
           AS median_resolution_days
FROM requests_clean
WHERE closed_date IS NOT NULL
GROUP BY complaint_type
HAVING COUNT(*) >= 1000
ORDER BY median_resolution_days DESC;

-- Results: Helicopter noise complaints have very high meidan resolution with a high number of closed request at 11120. 

-- Q2 Why does the EDC take so long to close requests
SELECT complaint_type,
       COUNT(*) AS closed_requests,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY resolution_hours) / 24)::numeric, 1)
           AS median_resolution_days
FROM requests_clean
WHERE closed_date IS NOT NULL
AND agency = 'EDC'
GROUP BY complaint_type
ORDER BY median_resolution_days DESC;

--Results they only have Noise - Helicopter complaints which is the longest median resloution days. 

-- Q3 How does each month trend in volume and resolution time?

WITH monthly AS (
    SELECT DATE_TRUNC('month', created_date)::date AS month,  -- groups dates into months
           COUNT(*) AS total_requests,
           COUNT(*) FILTER (WHERE closed_date IS NULL) AS still_open,
           ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY resolution_hours) / 24)::numeric, 1)
               AS median_resolution_days  -- open requests have NULL hours, so the median skips them
    FROM requests_clean
    GROUP BY DATE_TRUNC('month', created_date)
)
SELECT month,
       total_requests,
       ROUND(still_open::numeric / total_requests * 100, 1) AS pct_still_open,
       median_resolution_days,
       ROUND((total_requests - LAG(total_requests) OVER (ORDER BY month))::numeric
             / LAG(total_requests) OVER (ORDER BY month) * 100, 1) AS volume_change_pct
FROM monthly
ORDER BY month;

-- January Has the most request and one of the longest resolve time.

-- Q4 How does weather affect complaints? 

-- Using a CTE to find the results of complaint types per day
WITH daily AS (
    SELECT created_date::date AS day,
           COUNT(*) AS complaints
    FROM requests_clean
    WHERE complaint_type = 'Heat/Hot Water'   -- Swap out for other complaints 
    GROUP BY created_date::date
),
joined AS (
    SELECT daily.day, daily.complaints,
           weather_daily.temp_min_f, weather_daily.temp_max_f
    FROM daily
    JOIN weather_daily ON weather_daily.obs_date = daily.day
),
bucketed AS (
    SELECT day, complaints,
           CASE WHEN temp_min_f <= 32 THEN 'freezing'
                WHEN temp_min_f <= 45 THEN 'cool'
                ELSE 'warm' END AS temp_bucket
    FROM joined
)
SELECT temp_bucket,
       COUNT(*) AS days,
       ROUND(AVG(complaints), 0) AS avg_daily_complaints
FROM bucketed
GROUP BY temp_bucket
ORDER BY avg_daily_complaints DESC;

-- ---------------------------------------------------------------
-- Check for correlation 
WITH daily AS (
    SELECT created_date::date AS day,
           COUNT(*) AS complaints
    FROM requests_clean
    WHERE complaint_type = 'Heat/Hot Water'
    GROUP BY created_date::date
),
joined AS (
    SELECT daily.day, daily.complaints,
           weather_daily.temp_min_f, weather_daily.temp_max_f
    FROM daily
    JOIN weather_daily ON weather_daily.obs_date = daily.day
)
SELECT ROUND(CORR(complaints, temp_min_f)::numeric, 2) AS correlation
FROM joined;

-- Results: Correlation at -0.83 shows a strong negative correlation with temperature and heat complaints.

-- Q5A: Do noise complaints rise on hot days?
WITH daily AS (
    SELECT created_date::date AS day,
           COUNT(*) AS complaints
    FROM requests_clean
    WHERE complaint_type ILIKE 'noise%'   -- catches Noise - Residential, Street/Sidewalk, etc.
    GROUP BY created_date::date
),
joined AS (
    SELECT daily.day, daily.complaints,
           weather_daily.temp_max_f
    FROM daily
    JOIN weather_daily ON weather_daily.obs_date = daily.day
),
bucketed AS (
    SELECT day, complaints,
           CASE WHEN temp_max_f >= 85 THEN '3 hot'
                WHEN temp_max_f >= 60 THEN '2 mild'
                ELSE '1 cold' END AS temp_bucket
    FROM joined
)
SELECT temp_bucket,
       COUNT(*) AS days,
       ROUND(AVG(complaints), 0) AS avg_daily_complaints
FROM bucketed
GROUP BY temp_bucket
ORDER BY temp_bucket;

-- Q5B: Correlation between daily max temperature and noise complaints
WITH daily AS (
    SELECT created_date::date AS day,
           COUNT(*) AS complaints
    FROM requests_clean
    WHERE complaint_type ILIKE 'noise%'
    GROUP BY created_date::date
),
joined AS (
    SELECT daily.day, daily.complaints,
           weather_daily.temp_max_f
    FROM daily
    JOIN weather_daily ON weather_daily.obs_date = daily.day
)
SELECT ROUND(CORR(complaints, temp_max_f)::numeric, 2) AS correlation
FROM joined;

-- Correlation at 0.08 show there is little causation between temperature and noise complaints. 

-- Q6 What are the top 3 complaints per borough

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
WHERE rnk <= 3
ORDER BY borough, rnk;

-- Noise and illegal parking tend to be the most complaints across the boroughs