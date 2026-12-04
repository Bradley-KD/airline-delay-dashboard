-- Phase 5: Analysis queries for the business questions.
-- Each query answers one question and can be run on its own. Results and
-- one-line interpretations are recorded in docs/analysis_notes.md.
-- Route rankings use a minimum of 1,000 flights per route (see docs/assumptions.md).

-- A1. Headline KPIs.
SELECT
    COUNT(*) AS flights,
    SUM(is_delayed) AS delayed_flights,
    ROUND(100.0 * (1 - AVG(is_delayed)), 1) AS on_time_pct,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay,
    SUM(GREATEST(arr_delay, 0)) AS total_delay_min,
    ROUND(SUM(GREATEST(arr_delay, 0)) / NULLIF(SUM(is_delayed), 0), 1) AS avg_min_per_delayed_flight
FROM flights;

-- Q1a. Worst routes by impact: total delay minutes.
SELECT
    f.route,
    o.city || ' → ' || d.city AS cities,
    COUNT(*) AS flights,
    ROUND(100.0 * AVG(f.is_delayed), 1) AS pct_delayed,
    ROUND(AVG(f.arr_delay), 1) AS avg_arr_delay,
    SUM(GREATEST(f.arr_delay, 0)) AS total_delay_min
FROM flights f
LEFT JOIN dim_airport o ON o.airport = f.origin
LEFT JOIN dim_airport d ON d.airport = f.dest
GROUP BY f.route, o.city, d.city
HAVING COUNT(*) >= 1000
ORDER BY total_delay_min DESC
LIMIT 20;

-- Q1b. Worst routes by reliability: share of flights delayed.
SELECT
    f.route,
    o.city || ' → ' || d.city AS cities,
    COUNT(*) AS flights,
    ROUND(100.0 * AVG(f.is_delayed), 1) AS pct_delayed,
    ROUND(AVG(f.arr_delay), 1) AS avg_arr_delay,
    SUM(GREATEST(f.arr_delay, 0)) AS total_delay_min
FROM flights f
LEFT JOIN dim_airport o ON o.airport = f.origin
LEFT JOIN dim_airport d ON d.airport = f.dest
GROUP BY f.route, o.city, d.city
HAVING COUNT(*) >= 1000
ORDER BY pct_delayed DESC
LIMIT 20;

-- Q1c. Routes that appear in both top-20 lists (high impact and unreliable).
WITH r AS (
    SELECT route, COUNT(*) AS flights, AVG(is_delayed) AS rate, SUM(GREATEST(arr_delay, 0)) AS minutes
    FROM flights GROUP BY route HAVING COUNT(*) >= 1000
),
ranked AS (
    SELECT *, RANK() OVER (ORDER BY minutes DESC) AS impact_rank, RANK() OVER (ORDER BY rate DESC) AS reliability_rank
    FROM r
)
SELECT route, flights, ROUND(100.0 * rate, 1) AS pct_delayed, minutes AS total_delay_min, impact_rank, reliability_rank
FROM ranked
WHERE impact_rank <= 20 AND reliability_rank <= 20
ORDER BY impact_rank;

-- Q1d. Concentration: share of all delay minutes on the top 1% / 10% of qualifying routes.
WITH r AS (
    SELECT route, SUM(GREATEST(arr_delay, 0)) AS minutes
    FROM flights GROUP BY route HAVING COUNT(*) >= 1000
),
ranked AS (
    SELECT minutes, NTILE(100) OVER (ORDER BY minutes DESC) AS pct_bucket FROM r
)
SELECT
    COUNT(*) AS qualifying_routes,
    ROUND(100.0 * SUM(minutes) FILTER (WHERE pct_bucket = 1) / (SELECT SUM(GREATEST(arr_delay, 0)) FROM flights), 1) AS top_1pct_routes_share,
    ROUND(100.0 * SUM(minutes) FILTER (WHERE pct_bucket <= 10) / (SELECT SUM(GREATEST(arr_delay, 0)) FROM flights), 1) AS top_10pct_routes_share
FROM ranked;

-- Q2a. Delay minutes by cause, with share of attributed minutes (delayed flights only).
WITH t AS (
    SELECT
        SUM(carrier_delay) AS c,
        SUM(weather_delay) AS w,
        SUM(nas_delay) AS n,
        SUM(security_delay) AS s,
        SUM(late_aircraft_delay) AS l
    FROM flights
    WHERE is_delayed = 1
)
SELECT
    cause,
    minutes,
    ROUND(100.0 * minutes / NULLIF(SUM(minutes) OVER (), 0), 1) AS share_pct
FROM t,
LATERAL (VALUES
    ('Carrier', c),
    ('Weather', w),
    ('NAS', n),
    ('Security', s),
    ('Late aircraft', l)
) AS v(cause, minutes)
ORDER BY minutes DESC;

-- Q2b. Cause mix by carrier, as shares of each carrier's attributed minutes.
SELECT
    f.carrier,
    c.carrier_name,
    SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay) AS attributed_min,
    ROUND(100.0 * SUM(f.carrier_delay) / NULLIF(SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay), 0), 1) AS carrier_pct,
    ROUND(100.0 * SUM(f.weather_delay) / NULLIF(SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay), 0), 1) AS weather_pct,
    ROUND(100.0 * SUM(f.nas_delay) / NULLIF(SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay), 0), 1) AS nas_pct,
    ROUND(100.0 * SUM(f.security_delay) / NULLIF(SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay), 0), 1) AS security_pct,
    ROUND(100.0 * SUM(f.late_aircraft_delay) / NULLIF(SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay), 0), 1) AS late_aircraft_pct,
    ROUND(100.0 * SUM(f.arr_delay) / SUM(SUM(f.arr_delay)) OVER (), 1) AS share_of_delayed_flight_min
FROM flights f
LEFT JOIN dim_carrier c ON c.carrier = f.carrier
WHERE f.is_delayed = 1
GROUP BY f.carrier, c.carrier_name
ORDER BY attributed_min DESC;

-- Q2c. Cause mix on the 10 highest-impact routes.
WITH top_routes AS (
    SELECT route FROM flights GROUP BY route HAVING COUNT(*) >= 1000
    ORDER BY SUM(GREATEST(arr_delay, 0)) DESC LIMIT 10
)
SELECT
    f.route,
    SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay) AS attributed_min,
    ROUND(100.0 * SUM(f.carrier_delay) / NULLIF(SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay), 0), 1) AS carrier_pct,
    ROUND(100.0 * SUM(f.weather_delay) / NULLIF(SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay), 0), 1) AS weather_pct,
    ROUND(100.0 * SUM(f.nas_delay) / NULLIF(SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay), 0), 1) AS nas_pct,
    ROUND(100.0 * SUM(f.late_aircraft_delay) / NULLIF(SUM(f.carrier_delay + f.weather_delay + f.nas_delay + f.security_delay + f.late_aircraft_delay), 0), 1) AS late_aircraft_pct
FROM flights f
JOIN top_routes t ON t.route = f.route
WHERE f.is_delayed = 1
GROUP BY f.route
ORDER BY attributed_min DESC;

-- Q2d. Monthly pattern with month-over-month change in delay rate.
SELECT
    month,
    flights,
    pct_delayed,
    avg_arr_delay,
    ROUND(pct_delayed - LAG(pct_delayed) OVER (ORDER BY month), 1) AS mom_change_pts
FROM (
    SELECT month, COUNT(*) AS flights, ROUND(100.0 * AVG(is_delayed), 1) AS pct_delayed, ROUND(AVG(arr_delay), 1) AS avg_arr_delay
    FROM flights GROUP BY month
) m
ORDER BY month;

-- Q2e. Day of week (0 = Sunday).
SELECT
    dow,
    COUNT(*) AS flights,
    ROUND(100.0 * AVG(is_delayed), 1) AS pct_delayed,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay
FROM flights
GROUP BY dow
ORDER BY dow;

-- Q2f. Scheduled departure hour: delay rate and late-aircraft share through the day.
SELECT
    dep_hour,
    COUNT(*) AS flights,
    ROUND(100.0 * AVG(is_delayed), 1) AS pct_delayed,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay,
    ROUND(100.0 * SUM(late_aircraft_delay) / NULLIF(SUM(carrier_delay + weather_delay + nas_delay + security_delay + late_aircraft_delay), 0), 1) AS late_aircraft_pct
FROM flights
GROUP BY dep_hour
ORDER BY dep_hour;

-- Q2g. Carrier ranking by on-time percentage.
WITH c AS (
    SELECT carrier, COUNT(*) AS flights, AVG(is_delayed) AS rate, AVG(arr_delay) AS avg_delay, SUM(GREATEST(arr_delay, 0)) AS minutes
    FROM flights GROUP BY carrier
)
SELECT
    RANK() OVER (ORDER BY c.rate) AS rank_by_on_time,
    c.carrier,
    d.carrier_name,
    c.flights,
    ROUND(100.0 * (1 - c.rate), 1) AS on_time_pct,
    ROUND(c.avg_delay, 1) AS avg_arr_delay,
    c.minutes AS total_delay_min
FROM c
LEFT JOIN dim_carrier d ON d.carrier = c.carrier
ORDER BY rank_by_on_time;

-- Q2h. Cancellations by reason (A carrier, B weather, C NAS, D security).
SELECT
    cancellation_code,
    CASE cancellation_code WHEN 'A' THEN 'Carrier' WHEN 'B' THEN 'Weather' WHEN 'C' THEN 'NAS' WHEN 'D' THEN 'Security' END AS reason,
    COUNT(*) AS cancellations,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS share_pct
FROM flights_raw
WHERE cancelled = 1
GROUP BY cancellation_code
ORDER BY cancellations DESC;

-- Q2i. Cancellation rate by carrier.
SELECT
    r.carrier,
    d.carrier_name,
    COUNT(*) AS scheduled_flights,
    SUM(CASE WHEN r.cancelled = 1 THEN 1 ELSE 0 END) AS cancellations,
    ROUND(100.0 * AVG(CASE WHEN r.cancelled = 1 THEN 1.0 ELSE 0.0 END), 2) AS cancel_rate_pct
FROM flights_raw r
LEFT JOIN dim_carrier d ON d.carrier = r.carrier
GROUP BY r.carrier, d.carrier_name
ORDER BY cancel_rate_pct DESC;

-- Q2j. Worst origin airports by total delay minutes.
SELECT
    f.origin,
    a.airport_name,
    a.city,
    a.state,
    COUNT(*) AS flights,
    ROUND(100.0 * AVG(f.is_delayed), 1) AS pct_delayed,
    ROUND(AVG(f.arr_delay), 1) AS avg_arr_delay,
    SUM(GREATEST(f.arr_delay, 0)) AS total_delay_min,
    ROUND(100.0 * SUM(GREATEST(f.arr_delay, 0)) / SUM(SUM(GREATEST(f.arr_delay, 0))) OVER (), 1) AS share_of_all_delay_min
FROM flights f
LEFT JOIN dim_airport a ON a.airport = f.origin
GROUP BY f.origin, a.airport_name, a.city, a.state
ORDER BY total_delay_min DESC
LIMIT 20;
