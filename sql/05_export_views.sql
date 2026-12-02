-- Phase 7: Export-ready views for Tableau.
-- Keep each output at a summarized grain so the files remain small and easy to publish.

CREATE OR REPLACE VIEW v_kpi AS
SELECT
    COUNT(*) AS flights,
    SUM(CASE WHEN arr_delay >= 15 THEN 1 ELSE 0 END) AS delayed_flights,
    SUM(GREATEST(arr_delay, 0)) AS delay_minutes,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay,
    ROUND(100.0 * (1 - AVG(CASE WHEN arr_delay >= 15 THEN 1.0 ELSE 0.0 END)), 1) AS on_time_pct
FROM flights;

CREATE OR REPLACE VIEW v_route_summary AS
SELECT
    route,
    carrier,
    COUNT(*) AS flights,
    SUM(CASE WHEN arr_delay >= 15 THEN 1 ELSE 0 END) AS delayed_flights,
    SUM(GREATEST(arr_delay, 0)) AS delay_minutes,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay
FROM flights
GROUP BY route, carrier;

CREATE OR REPLACE VIEW v_cause_by_month AS
SELECT
    month,
    SUM(carrier_delay) AS carrier_delay_min,
    SUM(weather_delay) AS weather_delay_min,
    SUM(nas_delay) AS nas_delay_min,
    SUM(security_delay) AS security_delay_min,
    SUM(late_aircraft_delay) AS late_aircraft_delay_min
FROM flights
GROUP BY month
ORDER BY month;

CREATE OR REPLACE VIEW v_carrier_summary AS
SELECT
    carrier,
    COUNT(*) AS flights,
    SUM(CASE WHEN arr_delay >= 15 THEN 1 ELSE 0 END) AS delayed_flights,
    SUM(GREATEST(arr_delay, 0)) AS delay_minutes,
    ROUND(100.0 * (1 - AVG(CASE WHEN arr_delay >= 15 THEN 1.0 ELSE 0.0 END)), 1) AS on_time_pct
FROM flights
GROUP BY carrier;

CREATE OR REPLACE VIEW v_time_heatmap AS
SELECT
    month,
    dow,
    dep_hour,
    COUNT(*) AS flights,
    SUM(CASE WHEN arr_delay >= 15 THEN 1 ELSE 0 END) AS delayed_flights,
    ROUND(100.0 * AVG(CASE WHEN arr_delay >= 15 THEN 1.0 ELSE 0.0 END), 1) AS delay_rate_pct
FROM flights
GROUP BY month, dow, dep_hour
ORDER BY month, dow, dep_hour;

CREATE OR REPLACE VIEW v_airport_summary AS
SELECT
    f.origin AS airport,
    a.airport_name,
    a.city,
    a.state,
    a.latitude,
    a.longitude,
    COUNT(*) AS flights,
    SUM(CASE WHEN arr_delay >= 15 THEN 1 ELSE 0 END) AS delayed_flights,
    SUM(GREATEST(arr_delay, 0)) AS delay_minutes
FROM flights f
LEFT JOIN dim_airport a ON a.airport = f.origin
GROUP BY f.origin, a.airport_name, a.city, a.state, a.latitude, a.longitude;

-- Example exports as CSV (run from a psql session connected to the database)
-- \copy (SELECT * FROM v_route_summary) TO 'data/processed/route_summary.csv' WITH (FORMAT csv, HEADER true);
-- \copy (SELECT * FROM v_cause_by_month) TO 'data/processed/cause_by_month.csv' WITH (FORMAT csv, HEADER true);
-- \copy (SELECT * FROM v_carrier_summary) TO 'data/processed/carrier_summary.csv' WITH (FORMAT csv, HEADER true);
-- \copy (SELECT * FROM v_time_heatmap) TO 'data/processed/time_heatmap.csv' WITH (FORMAT csv, HEADER true);
-- \copy (SELECT * FROM v_airport_summary) TO 'data/processed/airport_summary.csv' WITH (FORMAT csv, HEADER true);
