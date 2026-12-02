-- Phase 4: Clean and prepare the analysis-ready flights table.
-- The goal is to keep only completed flights with valid arrival delays and to derive route and delay flags.

-- CASCADE also drops the export views built on flights; re-run 05_export_views.sql afterwards.
DROP TABLE IF EXISTS flights CASCADE;
CREATE TABLE flights AS
SELECT
    fl_date,
    carrier,
    origin,
    dest,
    origin || '-' || dest AS route,
    EXTRACT(MONTH FROM fl_date)::INT AS month,
    EXTRACT(DOW FROM fl_date)::INT AS dow,
    (crs_dep_time / 100) % 24 AS dep_hour,  -- BTS uses 2400 for midnight; map it to hour 0
    dep_delay,
    arr_delay,
    distance,
    COALESCE(carrier_delay, 0) AS carrier_delay,
    COALESCE(weather_delay, 0) AS weather_delay,
    COALESCE(nas_delay, 0) AS nas_delay,
    COALESCE(security_delay, 0) AS security_delay,
    COALESCE(late_aircraft_delay, 0) AS late_aircraft_delay,
    CASE WHEN arr_delay >= 15 THEN 1 ELSE 0 END AS is_delayed
FROM flights_raw
WHERE cancelled = 0
  AND diverted = 0
  AND arr_delay IS NOT NULL;

-- Separate cancellations table for operational review.
CREATE OR REPLACE VIEW v_cancellations AS
SELECT fl_date, carrier, origin, dest, cancellation_code
FROM flights_raw
WHERE cancelled = 1;

-- Data-quality checks.
SELECT COUNT(*) AS flights_in_clean_table FROM flights;

SELECT COUNT(*) AS cause_mismatch_rows
FROM flights
WHERE is_delayed = 1
  AND ABS(
      carrier_delay + weather_delay + nas_delay + security_delay + late_aircraft_delay - arr_delay
  ) > 1;

CREATE INDEX IF NOT EXISTS idx_flights_route ON flights (route);
CREATE INDEX IF NOT EXISTS idx_flights_carrier ON flights (carrier);
CREATE INDEX IF NOT EXISTS idx_flights_month ON flights (month);

-- Data-quality profile of the raw load. Results are reported in docs/assumptions.md.

-- Rows per month (look for missing or short months).
SELECT EXTRACT(MONTH FROM fl_date)::INT AS month, COUNT(*) AS raw_rows
FROM flights_raw GROUP BY 1 ORDER BY 1;

-- Row reconciliation: each raw row falls into exactly one bucket.
SELECT
    COUNT(*) AS raw_rows,
    COUNT(*) FILTER (WHERE cancelled = 1) AS cancelled,
    COUNT(*) FILTER (WHERE cancelled = 0 AND diverted = 1) AS diverted,
    COUNT(*) FILTER (WHERE cancelled = 0 AND diverted = 0 AND arr_delay IS NULL) AS completed_missing_arr_delay,
    COUNT(*) FILTER (WHERE cancelled = 0 AND diverted = 0 AND arr_delay IS NOT NULL) AS kept_in_flights
FROM flights_raw;

-- Possible duplicates on the plan's key (repeated flight numbers can make some legitimate).
SELECT COUNT(*) AS duplicate_groups, COALESCE(SUM(n - 1), 0) AS extra_rows
FROM (
    SELECT COUNT(*) AS n
    FROM flights_raw
    GROUP BY fl_date, carrier, origin, dest, crs_dep_time
    HAVING COUNT(*) > 1
) d;

-- Implausible values.
SELECT
    COUNT(*) FILTER (WHERE distance <= 0) AS non_positive_distance,
    COUNT(*) FILTER (WHERE ABS(arr_delay) > 1500) AS arr_delay_beyond_1500,
    COUNT(*) FILTER (WHERE ABS(dep_delay) > 1500) AS dep_delay_beyond_1500,
    COUNT(*) FILTER (WHERE crs_dep_time NOT BETWEEN 0 AND 2400 OR crs_dep_time % 100 > 59) AS bad_crs_dep_time
FROM flights_raw;

-- Orphan codes: carriers or airports missing from the dimension tables.
SELECT
    (SELECT COUNT(DISTINCT carrier) FROM flights_raw r
      WHERE NOT EXISTS (SELECT 1 FROM dim_carrier c WHERE c.carrier = r.carrier)) AS orphan_carriers,
    (SELECT COUNT(*) FROM (SELECT origin AS code FROM flights_raw UNION SELECT dest FROM flights_raw) a
      WHERE NOT EXISTS (SELECT 1 FROM dim_airport d WHERE d.airport = a.code)) AS orphan_airports;
