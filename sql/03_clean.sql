-- Phase 4: Clean and prepare the analysis-ready flights table.
-- The goal is to keep only completed flights with valid arrival delays and to derive route and delay flags.

DROP TABLE IF EXISTS flights;
CREATE TABLE flights AS
SELECT
    fl_date,
    carrier,
    origin,
    dest,
    origin || '-' || dest AS route,
    EXTRACT(MONTH FROM fl_date)::INT AS month,
    EXTRACT(DOW FROM fl_date)::INT AS dow,
    crs_dep_time / 100 AS dep_hour,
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
