# Assumptions and data decisions

This report records how the analysis dataset was built: the definitions used, the checks run on the raw data, what each check found, and the decision taken. All figures come from the full-year load (January–December 2025) and can be reproduced by running `sql/01_schema.sql` → `02_load.sql` → `03_clean.sql`; the data-quality queries are at the end of `03_clean.sql`.

## 1. Scope and sources

| Item | Detail |
| --- | --- |
| Flights | BTS Reporting Carrier On-Time Performance, 12 monthly files for 2025 (see `docs/data_dictionary.md` for links) |
| Period | 1 January 2025 – 31 December 2025 |
| Raw rows loaded | 7,001,619 |
| Carriers | 14 reporting carriers, all matched to `dim_carrier` |
| Airports | 352 airports, all matched to OurAirports with coordinates |

Every month is present. Monthly volume ranges from 504,884 rows (February) to 631,428 (July), with no short or missing month.

## 2. Metric definitions

These definitions were fixed before analysis and are applied the same way in SQL and in Tableau.

| Metric | Definition | Why |
| --- | --- | --- |
| Delayed flight | `arr_delay >= 15` minutes | US DOT standard for an on-time arrival |
| On-time % | Share of completed flights (not cancelled, not diverted) with `arr_delay < 15` | Cancellations and diversions are different failure modes and are reported separately |
| Delay minutes | `GREATEST(arr_delay, 0)` | Early arrivals would otherwise offset late ones and understate delay |
| Route | Directional `origin-dest` (`JFK-LAX` ≠ `LAX-JFK`) | The two directions have different schedules, congestion and delay patterns |
| Delay causes | `carrier_delay`, `weather_delay`, `nas_delay`, `security_delay`, `late_aircraft_delay` | BTS attribution; reported only for delayed flights |

## 3. Row reconciliation

Each raw row falls into exactly one category, and the categories add up to the raw total.

| Category | Rows | Share of raw | Treatment |
| --- | ---: | ---: | --- |
| Cancelled | 102,876 | 1.47% | Excluded from `flights`; kept in `v_cancellations` |
| Diverted (not cancelled) | 19,258 | 0.28% | Excluded from `flights` |
| Completed, arrival delay missing | 1 | <0.01% | Excluded from `flights` |
| **Kept in `flights`** | **6,879,484** | **98.26%** | Analysis table |
| **Total** | **7,001,619** | 100% | |

All 122,135 rows with a null `arr_delay` belong to the first three categories, so the `arr_delay IS NOT NULL` filter removes only the single extra row shown above.

## 4. Data-quality checks and decisions

| Check | Finding | Decision and reason |
| --- | --- | --- |
| Orphan codes | 0 carriers and 0 airports missing from the dimension tables | No action needed |
| Renamed airport | BTS reports Palm Beach as `PBI`; OurAirports now lists it as `DJT` | Matched through the OurAirports `keywords` field, which keeps the old code. The map shows the airport's current name |
| Possible duplicates | 2,644 groups (2,656 extra rows, 0.04%) share date, carrier, origin, destination and scheduled departure; 28 of these are identical in every column | **Kept.** The extract has no flight number or tail number, so separate flights with the same schedule cannot be told apart from true duplicates. The 28 identical rows (0.0004%) cannot move any result |
| Extreme delays | 512 completed flights have `arr_delay` over 1,500 minutes (maximum 4,336 minutes, about 72 hours) | **Kept.** For all 512 flights, the cause minutes add up to the arrival delay, so these are delays BTS recorded and attributed, not entry errors. They account for 0.78% of total delay minutes |
| Early arrivals | Earliest arrival is 128 minutes ahead of schedule; 3 flights arrived more than 100 minutes early | **Kept.** They do not affect delay minutes because those are floored at zero |
| Cause attribution | All 1,534,638 delayed flights have cause fields filled in. For 14 of them (all Southwest, 8 Sep – 30 Nov 2025), every cause is 0 even though they were delayed (3,569 minutes in total) | **Kept.** They count towards delay frequency and delay minutes but add nothing to cause shares. Cause shares are therefore calculated over attributed minutes. The gap is 0.003% of delay minutes |
| Scheduled departure time | 1 flight is scheduled at `2400` (midnight) | Mapped to `dep_hour = 0` so hours run 0–23 |
| Other implausible values | No zero or negative distances and no invalid scheduled times | No action needed |

## 5. Analysis rules

- **Route volume filter:** route rankings include only routes with at least 1,000 flights in the year. 2,296 of 6,927 routes meet this threshold, and together they carry 5,396,955 flights (78.4% of the analysis table). Without the filter, low-volume routes with only a few flights would top the rankings.
- **Raw components for Tableau:** the export views carry flight counts, delayed-flight counts and delay minutes rather than only percentages, so ratios re-aggregate correctly when the dashboard is filtered.

## 6. Cost model

| Item | Value |
| --- | --- |
| Cost per delay minute | $98.41 |
| Source | Airlines for America (A4A), *U.S. Passenger Carrier Delay Costs*, 2025 figure: https://www.airlines.org/dataset/u-s-passenger-carrier-delay-costs/ |
| Accessed | 2 December 2026 |
| Formula | `estimated cost = delay minutes × cost per minute` |
| Where it is applied | In Tableau as the `Cost per Minute` parameter, not in SQL, so viewers can change the rate |

At the default rate, the 118,781,929 delay minutes in 2025 correspond to an estimated **$11.69 billion** in direct operating cost.

The figure is an operational approximation, not an accounting result:

- It covers airline direct operating cost only. It excludes passenger time, missed connections and compensation.
- It treats every delay minute as costing the same, which overstates short delays and understates long ones.
- A4A's rate is a cost per aircraft block minute, applied here to arrival-delay minutes.

## 7. Headline figures (for cross-checking the dashboard)

| Measure | Value |
| --- | ---: |
| Completed flights | 6,879,484 |
| Delayed flights (≥ 15 min) | 1,534,638 |
| On-time % | 77.7% |
| Average arrival delay | 8.5 min |
| Total delay minutes | 118,781,929 |

With no filters applied, the dashboard KPI tiles should match these values.

## 8. Limitations

- **Single year:** one year of data (2025), so year-over-year trends and long-run seasonality are out of scope.
- **Reporting carriers only:** marketing-carrier codeshares are attributed to the operating carrier.
- **Descriptive, not causal:** the analysis describes where delays occur and how BTS attributes them; it does not establish why. BTS cause codes are reported by the carriers.
- **Duplicates not fully checked:** possible duplicates cannot be fully resolved without flight numbers. Adding `Flight_Number_Reporting_Airline` to the extract would remove this ambiguity.
