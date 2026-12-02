# Assumptions and metric definitions

## Metric definitions

1. Delayed flight: `arr_delay >= 15` minutes.
2. On-time %: share of completed, non-cancelled flights with arrival delay under 15 minutes.
3. Delay minutes: `GREATEST(arr_delay, 0)`, so early arrivals do not offset late arrivals.
4. Route: directional; `JFK-LAX` and `LAX-JFK` are treated as different values.
5. Delay causes: `carrier_delay`, `weather_delay`, `nas_delay`, `security_delay`, `late_aircraft_delay`.

## Cleaning filters used in the SQL

- `cancelled = 0` excludes cancelled flights from the main analysis table.
- `diverted = 0` excludes diverted flights from the main analysis table.
- `arr_delay IS NOT NULL` removes incomplete records before KPI computation.
- The raw data may require a further outlier review if there are impossible dates or delay values outside a plausible range.
- The January 2025 pilot has 539,747 raw rows and 522,269 clean rows. In this file, 17,478 rows have null arrival delay; cancelled and diverted records are contained in that excluded set, so exclusion counts must not be added as if disjoint.
- Route ranking uses a 100-flight minimum for this one-month pilot. Raise the threshold for a full-year analysis (the original plan specifies 1,000).

## Why these filters are needed

The business question concerns completed flights and their operational delay performance. Cancelled and diverted flights have different operational failure modes and would distort route and delay-cause analysis if included in the same model.

## Cost model assumption

The project will use a transparent per-minute estimate when calculating total delay cost in Tableau, rather than embedding a hard-coded total in SQL. This keeps the dashboard interactive and adjustable. No cost estimate should be published until its source, year, and value have been verified.

A practical baseline is the Airlines for America (A4A) direct operating cost estimate, which has historically been around $100 per aircraft block minute. The exact figure should be validated against the current year before publication. This estimate is a simplification and should be treated as an operational approximation, not an accounting statement.

## Limitations

- It captures airline operating cost per minute only.
- It excludes passenger time value, missed-connection cost, and compensation cost.
- It assumes all delay minutes are equal in cost, which is not perfectly realistic.
- This is a single-year view and is not a causal model for weather or airline behavior.
