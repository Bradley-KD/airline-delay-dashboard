# Data dictionary

This project uses the U.S. Department of Transportation Bureau of Transportation Statistics (BTS) on-time performance data for January–December 2025. Each monthly BTS file has more than 100 source columns; `scripts/prepare_bts_csv.py` reads the zips directly and maps the required fields below into the project schema.

## Sources

| File | Source | Notes |
| --- | --- | --- |
| `data/raw/bts/ontime_2025_MM.zip` | BTS pre-zipped monthly files: `https://transtats.bts.gov/PREZIP/On_Time_Reporting_Carrier_On_Time_Performance_1987_present_2025_<M>.zip` (M = 1–12, no leading zero) | Direct links; avoids the TranStats query form |
| `data/raw/ourairports/airports.csv` | OurAirports, `https://davidmegginson.github.io/ourairports-data/airports.csv` (public domain) | Airport name, city, state, latitude, longitude; matched on `iata_code` |
| `data/reference/carriers.csv` | The 2025 reporting carriers, with names copied from BTS `L_UNIQUE_CARRIERS` (verified against the downloaded lookup; committed to the repo) | Small and stable, so it needs no download; the prep script warns if a carrier code in the data is missing |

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
- `dim_airport` comes from OurAirports and holds only airports that appear in the flights. When an IATA code has several OurAirports rows, the prep script prefers open airports with scheduled service, then larger airport types. Codes with no `iata_code` match fall back to OurAirports `keywords`, which keep old codes of renamed airports: BTS 2025 reports Palm Beach as `PBI`, while OurAirports now lists it as `DJT`. `state` is the US state code, or the territory code (PR, VI, GU, AS, MP).
- `dim_carrier` holds only carriers that appear in the flights.
