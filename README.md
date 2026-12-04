# Airline Delay & On-Time Performance Dashboard

Analysis of all 7.0 million US domestic flights in 2025, showing which routes and causes drive delays and what those delays cost. About 72% of delay minutes come from causes airlines control, at an estimated $11.7B in direct operating cost.

**Tools:** PostgreSQL 18 · DBeaver · Python (data prep) · Tableau Public · Git/GitHub
**Status:** Analysis complete; dashboard in progress
**Live dashboard:** coming soon <!-- TODO: replace with the Tableau Public link -->

<!-- TODO: add the dashboard screenshot once it is published:
![Dashboard preview](tableau/screenshots/dashboard.png)
-->

## Business question

Which routes and delay causes cost the most, and where should operations focus first?

- **Q1:** Which routes have the worst delay performance, by frequency and by total minutes?
- **Q2:** What share of delay minutes does each cause account for (carrier, weather, NAS, security, late aircraft)?
- **Q3:** What is the estimated cost of those delays?

## Headline numbers (2025)

| Completed flights | On-time % | Avg arrival delay | Delay minutes | Estimated cost* |
| ---: | ---: | ---: | ---: | ---: |
| 6,879,484 | 77.7% | 8.5 min | 118.8M | $11.69B |

\* At $98.41 per delay minute (Airlines for America, 2025). The rate is adjustable on the dashboard.

## Key findings

**1. Delays snowball through the day.**
- Late-arriving aircraft are the largest single cause: 39.2% of delay minutes, about $4.32B.
- Their share rises from 13% for flights departing at 05:00 to about 50% by 19:00–20:00. Over the same hours, the delay rate climbs from 8.9% to 32.6%.
- Flights departing from 15:00 onwards are 40% of flights but carry 55% of delay minutes ($6.39B).

**2. Most delay is within airlines' control.**
- Carrier causes (32.5%) and late aircraft (39.2%) together make up 71.6% of delay minutes, about $7.89B.
- Weather causes only 6.4% of delay minutes, but 61.6% of the 102,876 cancellations.
- American Airlines alone accounts for 21.4M delay minutes ($2.10B), with an on-time rate of 74.3%, the fourth-lowest of 14 carriers.

**3. Delay is spread across the network, but concentrated at a few big hubs.**
- The 10% of routes with the most delay minutes hold only 22.1% of them, so fixing routes one at a time has limited reach.
- Four hubs, Chicago O'Hare, Dallas-Fort Worth, Denver and Atlanta, generate 20.7% of all delay minutes ($2.43B) from 18.2% of departures. DFW has the highest delay rate of the four at 28.7%.

**4. New York-area delays are mostly congestion, which airlines can't schedule away.**
- Airspace and airport congestion (NAS) causes 36.1% of attributed delay on flights to or from EWR, LGA and JFK, against 19.8% elsewhere.
- On Newark routes it reaches 48–54%.
- LGA–ORD is the highest-impact route pair (607K minutes in both directions).
- ATL–EWR is the only route that is both among the 20 highest-impact routes and among the 20 least reliable (35.1% delayed).

**5. Delay is seasonal and peaks on weekends.**
- June, July and December carry 34.3% of delay minutes on 25.9% of flights ($4.01B). The delay rate peaks at 28.9% in July and bottoms out at 16.6% in September.
- Sunday is the worst day (26.4% delayed) and Tuesday the best (18.4%).

## Recommendations

- **Protect afternoon and evening rotations.** Add turnaround buffer to aircraft rotations after midday, and protect on-time first departures of the day. Cutting late-aircraft minutes by 10% would save about 4.4M minutes, or roughly $430M a year.
- **Target operations at the four hubs.** Staff ground turns and gates for the busiest arrival and departure waves at ORD, DFW, DEN and ATL. These four airports are where network-wide delay starts.
- **Plan around Newark rather than trying to fix it.** Where NAS delay dominates, pad block times on EWR routes and avoid scheduling extra flights in peak hours. Report NAS delay separately, so airlines' own operations aren't blamed for it.
- **Build seasonal resilience.** Hold extra spare aircraft and reserve crews for June–July and the December holidays, and add schedule buffer to Sunday and Monday flying.

## Data

| Item | Detail |
| --- | --- |
| Source | US DOT Bureau of Transportation Statistics, [Reporting Carrier On-Time Performance (1987–present)](https://www.transtats.bts.gov/Fields.asp?gnoyr_VQ=FGJ) |
| Airport coordinates | [OurAirports](https://ourairports.com/data/) (public domain) |
| Accessed | December 2026 |
| Period | 1 January – 31 December 2025 |
| Size | 7,001,619 rows × 16 fields used (6,879,484 after cleaning) |
| Licence | BTS data is US government public domain; OurAirports is public domain |

**Cleaning:**
- **Excluded from the analysis table:** cancelled flights (1.47%), diverted flights (0.28%) and one completed flight with no arrival delay. Every raw row is accounted for.
- **Kept:**
  - 512 extreme delays over 25 hours, because their cause minutes reconcile, so they are genuine
  - possible duplicates (0.04%), because the extract has no flight numbers to tell them apart
  - 14 delayed flights with no cause recorded
- **Fixed:**
  - a scheduled time of 2400 is mapped to hour 0
  - Palm Beach is matched under its old code, PBI

Full details are in [`docs/assumptions.md`](docs/assumptions.md), and column definitions in [`docs/data_dictionary.md`](docs/data_dictionary.md).

## Metric definitions

- **Delayed flight:** arrival delay of 15 minutes or more (the US DOT standard).
- **On-time %:** share of completed flights (not cancelled or diverted) that were not delayed.
- **Delay minutes:** `GREATEST(arr_delay, 0)`, so early arrivals do not offset late ones.
- **Route:** directional, so `JFK-LAX` and `LAX-JFK` are separate routes. Route rankings include only routes with at least 1,000 flights in the year.
- **Estimated cost:** delay minutes × cost per minute. The cost covers airline direct operating cost only.

## Methodology

1. **Acquire:** download 12 monthly BTS zips. `scripts/prepare_bts_csv.py` reads them directly and maps the 16 fields needed. It also builds the airport and carrier lookups from OurAirports and `data/reference/carriers.csv`.
2. **Load:** `sql/01_schema.sql` creates the tables and `sql/02_load.sql` bulk-loads them with `\copy`.
3. **Clean and profile:** `sql/03_clean.sql` builds the `flights` analysis table and the `v_cancellations` view, then runs the data-quality profile (reconciliation, duplicates, outliers, orphan codes).
4. **Analyse:** `sql/04_analysis.sql` holds 15 queries for Q1 and Q2. They use CTEs and window functions (`RANK`, `NTILE`, `LAG`, share-of-total). The results and their interpretation are in [`docs/analysis_notes.md`](docs/analysis_notes.md).
5. **Export:** `sql/05_export_views.sql` builds six summary views and exports them to `data/processed/`. The views carry raw totals rather than percentages, so ratios stay correct when the dashboard is filtered.
6. **Visualise:** a Tableau Public dashboard with KPI tiles, a top-N route ranking, cause mix by month, a day-by-hour heatmap, a carrier comparison and an airport map. A cost-per-minute parameter drives the cost figures.

## How to reproduce

Prerequisites: PostgreSQL 15 or later with `psql` on your PATH, Python 3.10 or later (standard library only), and Tableau Public. To connect without typing a host and user each time, see [`docs/postgres_setup.md`](docs/postgres_setup.md).

```bash
git clone https://github.com/Bradley-KD/airline-delay-dashboard.git
cd airline-delay-dashboard
```

1. Download the 2025 monthly files into `data/raw/bts/` as `ontime_2025_01.zip` … `ontime_2025_12.zip`. Each comes from `https://transtats.bts.gov/PREZIP/On_Time_Reporting_Carrier_On_Time_Performance_1987_present_2025_<M>.zip` (M = 1–12).
2. Download `https://davidmegginson.github.io/ourairports-data/airports.csv` to `data/raw/ourairports/airports.csv`.
3. Prepare the CSVs, then run the SQL in order from the repository root:

```bash
python scripts/prepare_bts_csv.py
createdb airline_delays
psql -d airline_delays -f sql/01_schema.sql
psql -d airline_delays -f sql/02_load.sql
psql -d airline_delays -f sql/03_clean.sql
psql -d airline_delays -f sql/04_analysis.sql
psql -d airline_delays -f sql/05_export_views.sql
```

The last script writes the Tableau inputs to `data/processed/`; they are already committed if you only want to open the dashboard. Every script can be re-run safely.

## Repository structure

```text
airline-delay-dashboard/
├── data/
│   ├── raw/                 # BTS zips, OurAirports file, prepared CSVs (gitignored)
│   ├── reference/           # carriers.csv lookup
│   └── processed/           # summary CSVs for Tableau
├── docs/
│   ├── analysis_notes.md    # query results and interpretations
│   ├── assumptions.md       # definitions, data-quality checks and decisions, cost model
│   ├── data_dictionary.md   # sources and column definitions
│   ├── postgres_setup.md    # project login role and DBeaver connection
│   └── tableau_build_guide.md  # step-by-step dashboard build
├── scripts/
│   └── prepare_bts_csv.py   # BTS zips → load-ready CSVs
├── sql/                     # 01–05, run in order
└── tableau/                 # workbook and screenshots
```

## Limitations and next steps

- **Single year:** one year of data (2025), so there are no year-over-year trends.
- **Descriptive, not causal:** the analysis shows where delays occur and how BTS attributes them, not why. The cause codes are reported by the carriers themselves.
- **Cost is approximate:** it treats every delay minute as costing the same, and leaves out passenger time, missed connections and compensation.
- **Possible duplicates unresolved:** they can't be ruled out without flight numbers.
- **Next steps:**
  - add 2023–2024 for trends
  - add flight and tail numbers to trace how late aircraft pass delays down a rotation
  - add a passenger-time-value parameter

## Author

Bradley Kuubu Donkor | BSc Computer Science and Engineering, UMaT
<!-- TODO: add your LinkedIn and portfolio links -->

## Licence

<!-- TODO: add a LICENSE file (e.g. MIT) for the code. -->
Data: BTS (US government, public domain) and OurAirports (public domain).
