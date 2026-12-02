# Airline Delay & On-Time Performance Dashboard: Execution Plan

BI Data Analytics portfolio project. Stack: PostgreSQL, DBeaver, Tableau Public, Git/GitHub.

**Business question:** Which routes and causes drive delays, and what do they cost?

## How to use this document

Each phase lists: goal, steps, deliverable, and a done-check. Do not start a phase until the previous done-check passes. Commit to Git at the end of every phase.

| Phase | Name | Est. time | Main deliverable |
| --- | --- | --- | --- |
| 0 | Scope and definitions | 30 min | README skeleton |
| 1 | Environment and repo | 1–2 h | Repo on GitHub |
| 2 | Data acquisition | 2–3 h | Raw CSVs, data dictionary |
| 3 | Database setup and load | 2–3 h | Loaded `flights_raw` |
| 4 | Cleaning and modelling | 3–4 h | `flights` table, assumptions doc |
| 5 | Analysis queries | 1.5 days | `04_analysis.sql` |
| 6 | Cost model | 2 h | Cost assumption, cited |
| 7 | Export for Tableau | 3 h | Aggregated CSVs |
| 8 | Tableau dashboard | 3 days | `.twbx` workbook |
| 9 | Insights | 3 h | 3–5 findings |
| 10 | Publish and deploy | 4 h | Live dashboard and README |

## Phase 0: Scope and definitions

**Goal:** Lock the questions and metric definitions before touching data, so every later query has one meaning.

**Steps**

1. Create a notes file and write three analysis questions:
   - Q1: Which routes have the worst delay performance (frequency and total minutes)?
   - Q2: What share of delay minutes does each cause account for (carrier, weather, NAS, security, late aircraft)?
   - Q3: What is the estimated cost of those delays?
2. Write metric definitions:
   - **Delayed flight:** arrival delay ≥ 15 minutes (US DOT standard).
   - **On-time %:** share of completed (non-cancelled, non-diverted) flights not delayed.
   - **Delay minutes:** `GREATEST(arr_delay, 0)`, so early arrivals do not offset late ones.
   - **Route:** directional (`JFK-LAX` and `LAX-JFK` are separate). Decide now and keep it.
3. Choose scope: one calendar year of US domestic flights (about 7M rows). If your laptop is slow, start with one quarter and extend later.

**Deliverable:** definitions section drafted for the README.

**Done-check:** a stranger could read your definitions and reproduce your on-time % from raw data.

## Phase 1: Environment and repository

**Goal:** Working database, BI tool, and version-controlled project.

**Steps**

1. Install:
   - PostgreSQL 15 or later (note the superuser password and port, default 5432)
   - DBeaver Community (SQL client)
   - Tableau Public desktop (free)
   - Git and VS Code
2. Verify the installs:
   - `psql --version`
   - `git --version`
   - Open DBeaver, create a new PostgreSQL connection (localhost, 5432), and test it.
3. Create the database: `CREATE DATABASE airline_delays;` then reconnect DBeaver to it.
4. Create the repo structure:

```
airline-delay-dashboard/
├── data/raw/            # gitignored
├── data/processed/      # small CSV exports for Tableau
├── sql/
│   ├── 01_schema.sql
│   ├── 02_load.sql
│   ├── 03_clean.sql
│   ├── 04_analysis.sql
│   └── 05_export_views.sql
├── tableau/             # .twbx and screenshots
├── docs/                # data dictionary, assumptions
└── README.md
```

5. Add `.gitignore`:

```
data/raw/
*.zip
*.csv.gz
.DS_Store
```

6. Initialise and push:
   - `git init`
   - Create an empty repo on GitHub (no template files)
   - `git add . && git commit -m "Initial project structure"`
   - `git branch -M main`
   - `git remote add origin <repo-url>`
   - `git push -u origin main`

**Deliverable:** repo on GitHub with the folder skeleton and README stub.

**Done-check:** you can connect to `airline_delays` from DBeaver and the repo is visible on GitHub.

## Phase 2: Data acquisition

**Goal:** Obtain the raw data and document it.

**Sources**

- **Primary:** BTS TranStats, "Reporting Carrier On-Time Performance (1987–present)". Download month by month (12 files for one year). It has the five delay-cause columns.
- **Fallback:** Kaggle "Airline Delay and Cancellation Data". Simpler, partly pre-aggregated.
- **Lookups:** carrier codes (`L_UNIQUE_CARRIERS`) and airport codes (`L_AIRPORT_ID` / `L_AIRPORT`) from BTS. For airport latitude and longitude (needed for maps), use the free OurAirports dataset.

**Steps**

1. On the BTS download page, select the fields you need:
   - Date: `FlightDate`
   - Carrier: `Reporting_Airline` (or `Marketing_Airline_Network` if you prefer marketing carriers)
   - Route: `Origin`, `Dest`
   - Times: `CRSDepTime`, `DepDelay`, `ArrDelay`
   - Status: `Cancelled`, `CancellationCode`, `Diverted`
   - `Distance`
   - Causes: `CarrierDelay`, `WeatherDelay`, `NASDelay`, `SecurityDelay`, `LateAircraftDelay`
2. Download each month as a ZIP, unzip into `data/raw/`, and name the files `ontime_2023_01.csv` (and so on).
3. Note the exact column names in the downloaded header. BTS names differ from the generic names in the schema below, so you will map them at load time.
4. Download the carrier and airport lookups into `data/raw/lookups/`.
5. Write `docs/data_dictionary.md` with a table: column, type, meaning, notes (for example, "cause columns are populated only when arrival delay ≥ 15").

**Deliverable:** raw files plus a data dictionary.

**Done-check:** 12 monthly files (or your chosen scope) exist and the dictionary covers every column you will use.

## Phase 3: Database setup and load

**Goal:** Raw data in PostgreSQL, untouched.

**Steps**

1. Create the schema in `sql/01_schema.sql`:

```sql
CREATE TABLE flights_raw (
  fl_date DATE, carrier VARCHAR(5), origin CHAR(3), dest CHAR(3),
  crs_dep_time INT, dep_delay NUMERIC, arr_delay NUMERIC,
  cancelled NUMERIC, cancellation_code CHAR(1), diverted NUMERIC,
  distance NUMERIC, carrier_delay NUMERIC, weather_delay NUMERIC,
  nas_delay NUMERIC, security_delay NUMERIC, late_aircraft_delay NUMERIC
);
CREATE TABLE dim_carrier (carrier VARCHAR(5) PRIMARY KEY, carrier_name TEXT);
CREATE TABLE dim_airport (
  airport CHAR(3) PRIMARY KEY, airport_name TEXT, city TEXT, state CHAR(2),
  latitude NUMERIC, longitude NUMERIC
);
```

2. Load the data. Two options:
   - **DBeaver import wizard:** right-click `flights_raw`, Import Data, CSV, map source columns to target columns by name, run per file.
   - **psql `\copy`:** if you trimmed each CSV to exactly the target column order, run `\copy flights_raw FROM 'data/raw/ontime_2023_01.csv' CSV HEADER;` once per file. Put these lines in `sql/02_load.sql`.
   - If the BTS file has extra columns or a different order, load into a staging table with all columns first, then `INSERT INTO flights_raw SELECT ...` only the ones you need.
3. Load the lookup tables into `dim_carrier` and `dim_airport`.
4. Verify the load:

```sql
SELECT COUNT(*) FROM flights_raw;
SELECT MIN(fl_date), MAX(fl_date) FROM flights_raw;
SELECT COUNT(*) FILTER (WHERE arr_delay IS NULL) FROM flights_raw;
```

5. Add indexes:

```sql
CREATE INDEX idx_raw_date ON flights_raw(fl_date);
CREATE INDEX idx_raw_origin ON flights_raw(origin);
CREATE INDEX idx_raw_dest ON flights_raw(dest);
CREATE INDEX idx_raw_carrier ON flights_raw(carrier);
```

**Deliverable:** `01_schema.sql`, `02_load.sql`, loaded tables.

**Done-check:** row count matches the sum of the source files (record it in your notes), and the date range is correct.

## Phase 4: Cleaning and modelling

**Goal:** A trustworthy analysis table with every exclusion documented.

**Steps**

1. Profile the raw data before changing anything:
   - Row count per month (look for a missing or short month)
   - NULL counts per column
   - Duplicate check: `SELECT fl_date, carrier, origin, dest, crs_dep_time, COUNT(*) FROM flights_raw GROUP BY 1,2,3,4,5 HAVING COUNT(*) > 1;` (some duplicates can be legitimate, such as repeated flight numbers, so inspect before deleting)
   - Impossible values (negative distance, delays beyond ±1,500 minutes)
   - Orphan codes: carriers or airports in `flights_raw` missing from the dimension tables
2. Build the clean table in `sql/03_clean.sql`:

```sql
CREATE TABLE flights AS
SELECT fl_date, carrier, origin, dest,
       origin || '-' || dest AS route,
       EXTRACT(MONTH FROM fl_date)::INT AS month,
       EXTRACT(DOW FROM fl_date)::INT AS dow,
       crs_dep_time/100 AS dep_hour,
       dep_delay, arr_delay, distance,
       COALESCE(carrier_delay,0) AS carrier_delay,
       COALESCE(weather_delay,0) AS weather_delay,
       COALESCE(nas_delay,0) AS nas_delay,
       COALESCE(security_delay,0) AS security_delay,
       COALESCE(late_aircraft_delay,0) AS late_aircraft_delay,
       CASE WHEN arr_delay >= 15 THEN 1 ELSE 0 END AS is_delayed
FROM flights_raw
WHERE cancelled = 0 AND diverted = 0 AND arr_delay IS NOT NULL;
```

3. Build a separate cancellations view:

```sql
CREATE VIEW v_cancellations AS
SELECT fl_date, carrier, origin, dest, cancellation_code
FROM flights_raw WHERE cancelled = 1;
```

4. Validate the clean table:
   - Cause columns should sum to arrival delay for delayed flights (allow small rounding differences). Test: `SELECT COUNT(*) FROM flights WHERE is_delayed=1 AND ABS(carrier_delay+weather_delay+nas_delay+security_delay+late_aircraft_delay - arr_delay) > 1;`
   - Row count of `flights` plus cancelled plus diverted plus null-arrival rows equals the raw count.
5. Add indexes on `flights` (`route`, `carrier`, `month`).
6. Write `docs/assumptions.md` listing every filter, its reason, and the rows it removed.

**Deliverable:** `flights` table, `v_cancellations`, assumptions doc.

**Done-check:** the row reconciliation balances and the cause-sum test returns near zero.

## Phase 5: Analysis queries

**Goal:** Answer Q1 and Q2 in SQL. Keep everything in `sql/04_analysis.sql`, each query with a comment stating the question it answers.

**Query list**

1. **Headline KPIs**

```sql
SELECT COUNT(*) AS flights,
       ROUND(100.0*(1-AVG(is_delayed)),1) AS on_time_pct,
       ROUND(AVG(arr_delay),1) AS avg_arr_delay,
       SUM(GREATEST(arr_delay,0)) AS total_delay_min
FROM flights;
```

2. **Worst routes** (minimum volume filter is mandatory)

```sql
SELECT route, COUNT(*) AS flights,
       ROUND(100.0*AVG(is_delayed),1) AS pct_delayed,
       ROUND(AVG(arr_delay),1) AS avg_arr_delay,
       SUM(GREATEST(arr_delay,0)) AS total_delay_min
FROM flights
GROUP BY route HAVING COUNT(*) >= 1000
ORDER BY total_delay_min DESC LIMIT 20;
```

Run it twice: ranked by total delay minutes (impact) and by `pct_delayed` (reliability). Note which routes appear in both.

3. **Delay minutes by cause and share**

```sql
WITH t AS (
  SELECT SUM(carrier_delay) c, SUM(weather_delay) w, SUM(nas_delay) n,
         SUM(security_delay) s, SUM(late_aircraft_delay) l
  FROM flights WHERE is_delayed = 1)
SELECT cause, minutes, ROUND(100.0*minutes/SUM(minutes) OVER (),1) AS share_pct
FROM t, LATERAL (VALUES ('Carrier',c),('Weather',w),('NAS',n),
                        ('Security',s),('Late aircraft',l)) v(cause, minutes);
```

4. **Cause mix per carrier and per route:** `SUM(CASE ...)` pivot, or the same LATERAL pattern with `GROUP BY carrier`. Include a share-of-total column using a window function.
5. **Time patterns:** delay rate and average delay by month, day of week, and departure hour. Add month-over-month change with `LAG()`:

```sql
SELECT month, pct_delayed,
       pct_delayed - LAG(pct_delayed) OVER (ORDER BY month) AS mom_change
FROM (SELECT month, ROUND(100.0*AVG(is_delayed),1) AS pct_delayed
      FROM flights GROUP BY month) m;
```

6. **Carrier ranking** with a CTE, joined to `dim_carrier` for names, using `RANK()` over on-time %.
7. **Cancellations** by `cancellation_code` (A carrier, B weather, C NAS, D security) and by carrier.
8. **Airport view:** worst origin airports by total delay minutes, joined to `dim_airport`.

**Working method:** run each query, save the result to a scratch note, and write one sentence of interpretation beside it. These sentences become Phase 9 findings.

**Deliverable:** `04_analysis.sql` with commented queries and interpretation notes.

**Done-check:** Q1 and Q2 are answerable from the output, and every route ranking has a volume filter.

## Phase 6: Cost model

**Goal:** Answer Q3 with a transparent, adjustable assumption.

**Steps**

1. Find the latest Airlines for America (A4A) figure for average direct operating cost per aircraft block minute. It has been roughly $100 per minute in recent years. Verify the current value and record the source, year, and URL in `docs/assumptions.md`.
2. Define: `est_cost = delay_minutes × cost_per_minute`.
3. Keep the cost out of SQL. Apply it in Tableau as a **parameter** so viewers can change it.
4. State the limits in the README:
   - Airline-side direct operating cost only
   - Excludes passenger time value, missed connections, and compensation
   - Treats every delay minute as equal cost, which overstates short delays and understates long ones
5. Optional: add a second parameter for passenger time value per hour, and a toggle to include it.

**Deliverable:** cited cost assumption and written limitations.

**Done-check:** the source is cited with year and the limitations are written.

## Phase 7: Export for Tableau

**Goal:** Small aggregated files, since Tableau Public cannot connect to a live PostgreSQL database.

**Steps**

1. In `sql/05_export_views.sql`, create one view per dashboard need:

| View | Grain | Used by |
| --- | --- | --- |
| `v_kpi` | one row overall | KPI tiles |
| `v_route_summary` | route | top routes bar, route filter |
| `v_cause_by_month` | month × cause | cause chart |
| `v_carrier_summary` | carrier | carrier comparison |
| `v_time_heatmap` | month × dow × hour | heatmap, hour trend |
| `v_airport_summary` | origin airport (with lat/long) | map |

2. Keep each file well under 100k rows. Include the raw components needed for Tableau calculations (flights, delayed flights, delay minutes by cause), not pre-computed percentages, so ratios re-aggregate correctly when users filter.
3. Export:

```sql
\copy (SELECT * FROM v_route_summary) TO 'data/processed/route_summary.csv' CSV HEADER;
```

Repeat per view. In DBeaver you can instead right-click a result, Export Data, CSV. 4. Open each CSV briefly and check headers, encoding (UTF-8), and that no columns hold stray quotes. 5. Commit the processed CSVs (they are small).

**Deliverable:** CSVs in `data/processed/`.

**Done-check:** each file loads in Tableau without type errors and totals match your Phase 5 KPI query.

## Phase 8: Build the Tableau dashboard

**Goal:** One clear, interactive dashboard answering the three questions.

**Step 1: Connect.** Open Tableau Public, connect to Text file, load the CSVs. Where the grain allows, relate tables on shared keys (carrier, route, month). Otherwise use separate data sources.

**Step 2: Parameters and calculated fields**

- Parameter `Cost per Minute` (float, default your A4A value, range with step)
- Parameter `Top N` (integer, default 10, range 5–25)
- `On-Time %` = `1 - SUM([delayed_flights]) / SUM([flights])`
- `Delay Cost` = `SUM([delay_minutes]) * [Cost per Minute]`
- `Cause Share %` = `SUM([minutes]) / TOTAL(SUM([minutes]))`
- Top N route filter: rank by `SUM([delay_minutes])` and filter where rank ≤ `[Top N]`

**Step 3: Build sheets (one at a time, name each clearly)**

1. KPI tiles: on-time %, average delay, total delay minutes, estimated cost
2. Top N routes by delay minutes (horizontal bar, sorted, cost in tooltip)
3. Delay minutes by cause (stacked bar by month, or treemap)
4. Month × day-of-week heatmap of delay rate
5. Hour-of-day delay trend (line)
6. Origin airport map sized by delay minutes (optional)
7. Carrier comparison (bar of on-time %, with delay minutes as secondary measure)

**Step 4: Assemble the dashboard**

- Layout: KPIs across the top, route and cause charts in the middle, time patterns and carrier comparison below.
- Filters: carrier, month, origin airport. Apply to all sheets that share fields.
- Filter actions: clicking a route, cause, or carrier filters the other sheets.
- Show the parameter controls (`Cost per Minute`, `Top N`) visibly.
- Add a title, subtitle with the data period and source, and a short "How to read this" text box.
- Tooltips: format every tooltip to show metric names in plain language.

**Step 5: Quality pass**

- Consistent number formats (thousands separators, one decimal for percentages)
- Colour: one colour per delay cause, used consistently on every sheet; check colour-blind safety
- Build a tablet and phone layout
- Test each filter and action combination for broken views
- Cross-check dashboard totals against Phase 5 SQL results

**Deliverable:** `.twbx` workbook and screenshots.

**Done-check:** KPI tiles equal the SQL KPIs when no filters are applied, and the dashboard works on a phone-sized layout.

## Phase 9: Insights

**Goal:** Turn charts into decisions. This is what separates a BI project from a chart gallery.

**Steps**

1. From your Phase 5 notes, pick 3–5 findings.
2. Write each as **finding, evidence, recommendation**:
   - *Finding:* Late-aircraft delays make up X% of delay minutes.
   - *Evidence:* the figure, the chart it appears on, and the comparison (for example, hub routes versus the rest).
   - *Recommendation:* the operational lever (for example, add turnaround buffer on high-rotation hub routes).
3. Quantify each with delay minutes and estimated cost at the default cost per minute.
4. Be honest about limits: one year of data, correlation is not cause, cost is an estimate.
5. Place the findings in a text panel on the dashboard and in the README.

**Deliverable:** 3–5 findings.

**Done-check:** every finding has a number, a source chart, and an action.

## Phase 10: Publish and deploy

**Goal:** A public dashboard link and a README that a hiring manager can follow in two minutes.

**Steps**

1. **Tableau Public:** File, Save to Tableau Public. Sign in, name the workbook, confirm it is visible, and copy the URL. Open the link in a private browser window to test it.
2. **Screenshots:** export the full dashboard and each key view into `tableau/screenshots/`.
3. **Workbook:** copy the `.twbx` into `tableau/` if it is under GitHub's 100 MB file limit (it should be far smaller).
4. **README.md structure:**
   - Title and one-line summary with the dashboard screenshot at the top
   - Business problem and the three questions
   - Live dashboard link (prominent)
   - Data source, period, and link to the data dictionary
   - Tools
   - Methodology: definitions, cleaning filters, cost assumption with citation
   - Key findings with screenshots
   - How to reproduce: prerequisites and the SQL run order (01 through 05)
   - Limitations and next steps
5. **Repo polish:**
   - Add a repo description and topics: `tableau`, `sql`, `postgresql`, `data-analytics`, `business-intelligence`
   - Pin the repo on your GitHub profile
   - Check that no large raw files or credentials were committed
   - Tag a release: `git tag v1.0 && git push --tags`
6. **Share:** add the project to your CV and LinkedIn with the dashboard link and one headline finding.

**Deliverable:** public dashboard, complete README, pinned repo.

**Done-check:** someone with only the repo link can find the live dashboard, understand the findings, and re-run the SQL.

## Timeline

| Days | Phases | Output |
| --- | --- | --- |
| 1 | 0, 1 | Scope, environment, repo |
| 2 | 2, 3 | Data downloaded and loaded |
| 3 | 4 | Clean table, assumptions |
| 4–5 | 5 | Analysis queries |
| 6 | 6, 7 | Cost model, CSV exports |
| 7–9 | 8 | Tableau dashboard |
| 10 | 9, 10 | Insights, README, publish |

## Commit plan

| After | Commit message |
| --- | --- |
| Phase 1 | Initial project structure and gitignore |
| Phase 2 | Add data dictionary |
| Phase 3 | Add schema and load scripts |
| Phase 4 | Add cleaning script and assumptions doc |
| Phase 5 | Add analysis queries |
| Phase 6 | Document cost model assumptions |
| Phase 7 | Add export views and processed CSVs |
| Phase 8 | Add Tableau workbook and screenshots |
| Phase 9–10 | Add findings and complete README |

## Risks and fixes

| Risk | Fix |
| --- | --- |
| Laptop slow on 7M rows | Load one quarter first, index after loading, or drop to 3 months |
| BTS column names do not match schema | Load into a staging table, then select and rename |
| Tiny routes top the rankings | Minimum 1,000 flights filter, stated in the README |
| Directional route confusion | Decide in Phase 0, document in assumptions |
| Tableau Public size or performance limits | Export aggregates, never row-level data |
| Percentages wrong after filtering | Export numerators and denominators, compute ratios in Tableau |
| Cost figure challenged | Cite A4A with year, make it a parameter, state limitations |

## Final checklist

- Definitions written and used consistently
- Row counts reconciled from raw to clean
- Every filter documented
- Route rankings use a volume filter
- Cost per minute cited and adjustable
- Dashboard totals match SQL totals
- 3–5 findings with evidence and recommendations
- Live Tableau link works in a private window
- README lets a stranger reproduce the project
- Repo pinned, topics added, no large or sensitive files committed
