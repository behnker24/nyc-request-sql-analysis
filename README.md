# NYC 311 Service Requests: SQL Analysis and Power BI Dashboard

An end-to-end analysis of every NYC 311 service request created in 2025, joined to daily weather, using PostgreSQL for the analysis and Power BI for the dashboard. The project asks how quickly the city resolves requests, how that varies by agency and complaint type, and how much weather explains the volume of complaints.

![Dashboard screenshot](dashboard/dashboard.png)

*A PDF export of the dashboard is in [`dashboard/`](dashboard/).*

## Key findings

- **Heat complaints track cold nights closely.** Daily Heat/Hot Water complaints and the overnight low temperature have a correlation of **-0.83**. Freezing days (low of 32°F or below) average [X] complaints per day versus [Y] on warm days (low above 45°F).
- **Noise complaints barely respond to temperature.** The correlation between daily noise complaints and the daily high is **0.08**, so temperature explains well under 1% of day-to-day variation. The contrast with heat complaints is the main weather finding.
- **EDC has by far the longest median resolution time (about 329 days), but only because of one complaint type.** Every EDC request in the data is a helicopter noise complaint, so that number reflects one unusual process, not general agency speed. It is excluded from the agency chart on the dashboard.
- **[Fill in: busiest month and what happens to resolution time through the year, from `v_monthly_trend`.]**
- **[Fill in: the top complaint types by borough, from `v_borough_top3`.]**

## Data

| Source | What I used |
|---|---|
| [NYC Open Data: 311 Service Requests from 2010 to Present](https://data.cityofnewyork.us/) | All requests with a created date in 2025 (exported as CSV) |
| [Open-Meteo Historical Weather API](https://open-meteo.com/) | Daily max/min temperature (°F) and precipitation (inches) for 2025, using Central Park coordinates (40.78, -73.97) |

The raw CSV files are not stored in this repo because of their size (see `.gitignore`). See [`data/README.md`](data/README.md) for how to download them.

## Tools

PostgreSQL, pgAdmin 4, SQL (CTEs, window functions, percentiles, conditional aggregation), Power BI Desktop

## Repository structure

```
nyc-311-sql-analysis/
├── README.md
├── data/
│   └── README.md              download instructions
├── sql/
│   ├── 01_schema.sql          tables, staging load, staging-to-clean insert
│   ├── 02_cleaning.sql        data quality profile and requests_clean view
│   ├── 03_analysis.sql        analysis queries with result notes
│   └── 04_dashboard_views.sql views that feed the dashboard
└── dashboard/
    ├── dashboard.png
    ├── dashboard.pdf
    └── nyc311_dashboard.pbix
```

## Approach

1. **Load.** The 311 export is loaded into an all-text staging table, then converted into a typed `requests_311` table (timestamps parsed, ZIP codes kept as text to preserve leading zeros). Weather is loaded into `weather_daily`.
2. **Clean.** A data quality profile counts open requests, impossible dates (closed before created), invalid ZIP codes, and unspecified boroughs. The `requests_clean` view standardizes label capitalization, nulls out invalid ZIPs, drops rows with impossible dates, and adds resolution time in hours.
3. **Analyze.** Queries cover resolution time by agency and complaint type, monthly trends, heat and noise against temperature, and the top complaint types per borough.
4. **Visualize.** Four small aggregated views feed Power BI, so the dashboard never touches the multi-million-row raw table.

## SQL techniques used

- CTEs and multi-step query layering
- Window functions: `LAG()` for month-over-month change, `RANK()` with `PARTITION BY` for top-N per group, `SUM() OVER` for share of total
- `PERCENTILE_CONT` for medians (used instead of averages because a few very slow requests skew the mean)
- Conditional aggregation with `COUNT(*) FILTER (WHERE ...)`
- `CORR()` for correlation, `CASE` for temperature buckets
- Joins between a request table and a daily weather table
- Data profiling and cleaning in a reusable view

## Limitations

- **Only requests created in 2025 are included, but some closed in 2026.** Grouping by close date would pull in 2026 rows made up entirely of slow stragglers, so monthly trends are grouped by creation month instead.
- **Resolution medians use closed requests only.** Requests still open are excluded, which makes slow categories look somewhat faster than they are. The monthly view reports the share still open so the effect can be judged.
- **Agencies and complaint types with fewer than 1,000 closed requests are excluded** from the median comparisons so medians are not based on tiny samples.
- **Correlation is not causation.** Temperature and complaint volume both follow the seasons, and noise complaints also follow a weekly pattern that this analysis does not control for.
- **Weather is a single point for the whole city** (Central Park), not neighborhood-level.
- **One year of data for one city**, so these patterns may not generalize.

## Reproducing this project

1. Install PostgreSQL and create a database named `nyc311`.
2. Download the data as described in [`data/README.md`](data/README.md).
3. Run `sql/01_schema.sql` to create the tables, then load the CSVs with `psql`'s `\copy` (the commands are in comments in that file). On Windows, include `ENCODING 'UTF8'` for the 311 file.
4. Run `sql/02_cleaning.sql`, then `sql/03_analysis.sql` and `sql/04_dashboard_views.sql`.
5. Open `dashboard/nyc311_dashboard.pbix` in Power BI Desktop and point the PostgreSQL connection at your local `nyc311` database.

## Possible next steps

- Per-capita complaint rates by ZIP code using Census population data
- A backlog analysis of requests open more than 30 days, by agency
- Rolling-average spike detection to see whether the busiest days line up with storms
