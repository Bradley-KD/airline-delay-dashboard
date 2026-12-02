-- Phase 3: Load the prepared BTS CSVs using psql from the repository root.
-- Generate these normalized files first with scripts/prepare_bts_csv.py.
\set ON_ERROR_STOP on

-- Empty the tables first so the script can be re-run without duplicating rows.
TRUNCATE flights_raw, dim_carrier, dim_airport;

\copy flights_raw (fl_date, carrier, origin, dest, crs_dep_time, dep_delay, arr_delay, cancelled, cancellation_code, diverted, distance, carrier_delay, weather_delay, nas_delay, security_delay, late_aircraft_delay) FROM 'data/raw/prepared/flights_raw.csv' WITH (FORMAT csv, HEADER true);
\copy dim_carrier (carrier, carrier_name) FROM 'data/raw/prepared/carriers.csv' WITH (FORMAT csv, HEADER true);
\copy dim_airport (airport, airport_name, city, state, latitude, longitude) FROM 'data/raw/prepared/airports.csv' WITH (FORMAT csv, HEADER true);

-- Verification queries.
SELECT COUNT(*) AS raw_flights FROM flights_raw;
SELECT MIN(fl_date) AS min_date, MAX(fl_date) AS max_date FROM flights_raw;
SELECT COUNT(*) AS null_arr_delay_rows FROM flights_raw WHERE arr_delay IS NULL;
