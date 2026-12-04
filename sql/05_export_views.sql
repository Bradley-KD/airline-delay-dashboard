-- Phase 7: Export-ready views for Tableau.
-- Each view is summarized to keep the files small, and carries raw components
-- (flights, delayed flights, minutes) rather than percentages, so ratios
-- re-aggregate correctly when the dashboard is filtered.
-- carrier and month are included wherever possible so dashboard filters work across sheets.
-- sum_arr_delay is the signed sum used for average delay: SUM(sum_arr_delay) / SUM(flights).
-- Views are dropped first because CREATE OR REPLACE cannot change a view's columns.

DROP VIEW IF EXISTS v_kpi, v_route_summary, v_cause_by_month, v_carrier_summary, v_time_heatmap, v_airport_summary;

-- One row overall: used to cross-check the dashboard totals (not filterable).
CREATE VIEW v_kpi AS
SELECT
    (SELECT COUNT(*) FROM flights_raw) AS scheduled_flights,
    (SELECT COUNT(*) FROM flights_raw WHERE cancelled = 1) AS cancelled_flights,
    (SELECT COUNT(*) FROM flights_raw WHERE cancelled = 0 AND diverted = 1) AS diverted_flights,
    COUNT(*) AS flights,
    SUM(is_delayed) AS delayed_flights,
    SUM(GREATEST(arr_delay, 0)) AS delay_minutes,
    SUM(arr_delay) AS sum_arr_delay
FROM flights;

-- Route x carrier x month, for routes with at least 1,000 flights in the year.
CREATE VIEW v_route_summary AS
WITH qualifying AS (
    SELECT route FROM flights GROUP BY route HAVING COUNT(*) >= 1000
)
SELECT
    f.route,
    f.origin,
    f.dest,
    o.city AS origin_city,
    d.city AS dest_city,
    f.carrier,
    c.carrier_name,
    f.month,
    COUNT(*) AS flights,
    SUM(f.is_delayed) AS delayed_flights,
    SUM(GREATEST(f.arr_delay, 0)) AS delay_minutes,
    SUM(f.arr_delay) AS sum_arr_delay,
    SUM(f.carrier_delay) AS carrier_delay_min,
    SUM(f.weather_delay) AS weather_delay_min,
    SUM(f.nas_delay) AS nas_delay_min,
    SUM(f.security_delay) AS security_delay_min,
    SUM(f.late_aircraft_delay) AS late_aircraft_delay_min
FROM flights f
JOIN qualifying q ON q.route = f.route
LEFT JOIN dim_airport o ON o.airport = f.origin
LEFT JOIN dim_airport d ON d.airport = f.dest
LEFT JOIN dim_carrier c ON c.carrier = f.carrier
GROUP BY f.route, f.origin, f.dest, o.city, d.city, f.carrier, c.carrier_name, f.month;

-- Month x carrier x cause, in long format (one row per cause) for stacked bars and treemaps.
CREATE VIEW v_cause_by_month AS
SELECT
    f.month,
    f.carrier,
    c.carrier_name,
    v.cause,
    SUM(v.minutes) AS minutes
FROM flights f
LEFT JOIN dim_carrier c ON c.carrier = f.carrier
CROSS JOIN LATERAL (VALUES
    ('Carrier', f.carrier_delay),
    ('Weather', f.weather_delay),
    ('NAS', f.nas_delay),
    ('Security', f.security_delay),
    ('Late aircraft', f.late_aircraft_delay)
) AS v(cause, minutes)
WHERE f.is_delayed = 1
GROUP BY f.month, f.carrier, c.carrier_name, v.cause;

-- Carrier x month: KPI tiles, carrier comparison and cancellations.
CREATE VIEW v_carrier_summary AS
WITH perf AS (
    SELECT
        carrier,
        month,
        COUNT(*) AS flights,
        SUM(is_delayed) AS delayed_flights,
        SUM(GREATEST(arr_delay, 0)) AS delay_minutes,
        SUM(arr_delay) AS sum_arr_delay,
        SUM(carrier_delay) AS carrier_delay_min,
        SUM(weather_delay) AS weather_delay_min,
        SUM(nas_delay) AS nas_delay_min,
        SUM(security_delay) AS security_delay_min,
        SUM(late_aircraft_delay) AS late_aircraft_delay_min
    FROM flights
    GROUP BY carrier, month
),
sched AS (
    SELECT
        carrier,
        EXTRACT(MONTH FROM fl_date)::INT AS month,
        COUNT(*) AS scheduled_flights,
        SUM(CASE WHEN cancelled = 1 THEN 1 ELSE 0 END) AS cancelled_flights,
        SUM(CASE WHEN cancelled = 0 AND diverted = 1 THEN 1 ELSE 0 END) AS diverted_flights
    FROM flights_raw
    GROUP BY carrier, EXTRACT(MONTH FROM fl_date)
)
SELECT
    s.carrier,
    c.carrier_name,
    s.month,
    s.scheduled_flights,
    s.cancelled_flights,
    s.diverted_flights,
    COALESCE(p.flights, 0) AS flights,
    COALESCE(p.delayed_flights, 0) AS delayed_flights,
    COALESCE(p.delay_minutes, 0) AS delay_minutes,
    COALESCE(p.sum_arr_delay, 0) AS sum_arr_delay,
    COALESCE(p.carrier_delay_min, 0) AS carrier_delay_min,
    COALESCE(p.weather_delay_min, 0) AS weather_delay_min,
    COALESCE(p.nas_delay_min, 0) AS nas_delay_min,
    COALESCE(p.security_delay_min, 0) AS security_delay_min,
    COALESCE(p.late_aircraft_delay_min, 0) AS late_aircraft_delay_min
FROM sched s
LEFT JOIN perf p ON p.carrier = s.carrier AND p.month = s.month
LEFT JOIN dim_carrier c ON c.carrier = s.carrier;

-- Month x day of week x departure hour x carrier: heatmap and hour-of-day trend.
CREATE VIEW v_time_heatmap AS
SELECT
    month,
    dow,
    dep_hour,
    carrier,
    COUNT(*) AS flights,
    SUM(is_delayed) AS delayed_flights,
    SUM(GREATEST(arr_delay, 0)) AS delay_minutes,
    SUM(late_aircraft_delay) AS late_aircraft_delay_min,
    SUM(carrier_delay + weather_delay + nas_delay + security_delay + late_aircraft_delay) AS attributed_delay_min
FROM flights
GROUP BY month, dow, dep_hour, carrier;

-- Origin airport x carrier x month, with coordinates for the map.
CREATE VIEW v_airport_summary AS
SELECT
    f.origin AS airport,
    a.airport_name,
    a.city,
    a.state,
    a.latitude,
    a.longitude,
    f.carrier,
    f.month,
    COUNT(*) AS flights,
    SUM(f.is_delayed) AS delayed_flights,
    SUM(GREATEST(f.arr_delay, 0)) AS delay_minutes,
    SUM(f.nas_delay) AS nas_delay_min,
    SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay) AS attributed_delay_min
FROM flights f
LEFT JOIN dim_airport a ON a.airport = f.origin
GROUP BY f.origin, a.airport_name, a.city, a.state, a.latitude, a.longitude, f.carrier, f.month;

-- Export to data/processed (run with psql from the repository root):
\copy (SELECT * FROM v_kpi) TO 'data/processed/kpi.csv' WITH (FORMAT csv, HEADER true);
\copy (SELECT * FROM v_route_summary ORDER BY route, carrier, month) TO 'data/processed/route_summary.csv' WITH (FORMAT csv, HEADER true);
\copy (SELECT * FROM v_cause_by_month ORDER BY month, carrier, cause) TO 'data/processed/cause_by_month.csv' WITH (FORMAT csv, HEADER true);
\copy (SELECT * FROM v_carrier_summary ORDER BY carrier, month) TO 'data/processed/carrier_summary.csv' WITH (FORMAT csv, HEADER true);
\copy (SELECT * FROM v_time_heatmap ORDER BY month, dow, dep_hour, carrier) TO 'data/processed/time_heatmap.csv' WITH (FORMAT csv, HEADER true);
\copy (SELECT * FROM v_airport_summary ORDER BY airport, carrier, month) TO 'data/processed/airport_summary.csv' WITH (FORMAT csv, HEADER true);
