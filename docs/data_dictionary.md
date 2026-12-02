# Data dictionary

This project uses the U.S. Department of Transportation Bureau of Transportation Statistics (BTS) on-time performance data. The January 2025 BTS file has more than 100 source columns; `scripts/prepare_bts_csv.py` maps the required fields below into the project schema.

| Column | Type | Meaning | Notes |
| --- | --- | --- | --- |
| fl_date | DATE | Flight date | Used for month and day-of-week grouping |
| carrier | VARCHAR(10) | Reporting carrier code | Maps to `dim_carrier` |
| origin | CHAR(3) | Origin airport code | Maps to `dim_airport` |
| dest | CHAR(3) | Destination airport code | Maps to `dim_airport` |
| crs_dep_time | INT | Scheduled departure time | Stored as an integer in HHMM format |
| dep_delay | NUMERIC | Departure delay in minutes | Can be negative if early |
| arr_delay | NUMERIC | Arrival delay in minutes | Primary KPI and filter target |
| cancelled | NUMERIC | Cancelled flight flag | 1 = cancelled |
| cancellation_code | CHAR(1) | Reason for cancellation | A = carrier, B = weather, C = NAS, D = security |
| diverted | NUMERIC | Diverted flight flag | 1 = diverted |
| distance | NUMERIC | Air distance in miles | Used for route and perf context |
| carrier_delay | NUMERIC | Delay minutes attributable to carrier | Cause column |
| weather_delay | NUMERIC | Delay minutes attributable to weather | Cause column |
| nas_delay | NUMERIC | Delay minutes attributable to National Airspace System | Cause column |
| security_delay | NUMERIC | Delay minutes attributable to security | Cause column |
| late_aircraft_delay | NUMERIC | Delay minutes caused by late arriving aircraft | Cause column |

## Derived fields in the clean table

The cleaned table `flights` adds the following business logic:

- `route`: origin-dest string, directional by design
- `month`: month number extracted from `fl_date`
- `dow`: day of week extracted from `fl_date`
- `dep_hour`: scheduled departure hour
- `is_delayed`: 1 when arrival delay is at least 15 minutes
- Delay minutes are calculated in analysis and export queries as `GREATEST(arr_delay, 0)`; they are not stored as a column in `flights`.

## Data quality assumptions

- Cancelled and diverted flights are excluded from the analysis table because they are operationally different from completed flights.
- Rows with missing `arr_delay` values are excluded before KPI generation to avoid skewed delay metrics.
- Cause columns are treated as additive components that should roughly reconcile to the total arrival delay when `is_delayed = 1`.
- The BTS airport lookup provides airport descriptions but no coordinates. `dim_airport.latitude` and `dim_airport.longitude` are currently null, so map exports need a separate coordinate source.
