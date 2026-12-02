-- Phase 5: Analysis queries for answering the business questions.
-- Each query is written for a single use case and can be run independently.

-- Q1: Headline airline performance KPIs.
SELECT
    COUNT(*) AS flights,
    ROUND(100.0 * (1 - AVG(is_delayed)), 1) AS on_time_pct,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay,
    SUM(GREATEST(arr_delay, 0)) AS total_delay_min
FROM flights;

-- Q1: Top routes by total delay minutes; full-year minimum of 1,000 flights per route.
SELECT
    route,
    COUNT(*) AS flights,
    ROUND(100.0 * AVG(is_delayed), 1) AS pct_delayed,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay,
    SUM(GREATEST(arr_delay, 0)) AS total_delay_min
FROM flights
GROUP BY route
HAVING COUNT(*) >= 1000
ORDER BY total_delay_min DESC
LIMIT 20;

-- Q1: Top routes by delay rate (reliability), using the same 1,000-flight volume filter.
SELECT
    route,
    COUNT(*) AS flights,
    ROUND(100.0 * AVG(is_delayed), 1) AS pct_delayed,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay,
    SUM(GREATEST(arr_delay, 0)) AS total_delay_min
FROM flights
GROUP BY route
HAVING COUNT(*) >= 1000
ORDER BY pct_delayed DESC
LIMIT 20;

-- Q2: Total delay minutes by cause and share of delay minutes across all delayed flights.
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
) AS v(cause, minutes);

-- Q2: Cause mix by carrier.
SELECT
    carrier,
    SUM(carrier_delay) AS carrier_delay_min,
    SUM(weather_delay) AS weather_delay_min,
    SUM(nas_delay) AS nas_delay_min,
    SUM(security_delay) AS security_delay_min,
    SUM(late_aircraft_delay) AS late_aircraft_delay_min,
    SUM(GREATEST(arr_delay, 0)) AS total_delay_min
FROM flights
WHERE is_delayed = 1
GROUP BY carrier
ORDER BY total_delay_min DESC;

-- Q2: Time pattern by month for delay rate.
SELECT
    month,
    ROUND(100.0 * AVG(is_delayed), 1) AS pct_delayed,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay,
    ROUND(100.0 * AVG(is_delayed) - LAG(100.0 * AVG(is_delayed)) OVER (ORDER BY month), 1) AS mom_change_pct
FROM flights
GROUP BY month
ORDER BY month;

-- Q2: Carrier ranking by on-time percentage.
SELECT
    carrier,
    ROUND(100.0 * (1 - AVG(is_delayed)), 1) AS on_time_pct,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay,
    RANK() OVER (ORDER BY (1 - AVG(is_delayed)) DESC) AS rank_by_on_time
FROM flights
GROUP BY carrier
ORDER BY on_time_pct DESC;

-- Q2: Arrival delay rate by day-of-week.
SELECT
    dow,
    ROUND(100.0 * AVG(is_delayed), 1) AS pct_delayed,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay
FROM flights
GROUP BY dow
ORDER BY dow;

-- Q2: Cancellations by reason code.
SELECT
    cancellation_code,
    COUNT(*) AS cancellations
FROM flights_raw
WHERE cancelled = 1
GROUP BY cancellation_code
ORDER BY cancellations DESC;

-- Q2: Worst origin airports by total delay minutes.
SELECT
    origin,
    COUNT(*) AS flights,
    ROUND(AVG(arr_delay), 1) AS avg_arr_delay,
    SUM(GREATEST(arr_delay, 0)) AS total_delay_min
FROM flights
GROUP BY origin
ORDER BY total_delay_min DESC
LIMIT 20;
