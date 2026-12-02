-- Phase 3: Raw data schema for an airline delay analysis project
-- This script creates the raw flights staging table and the lookup dimensions.

CREATE TABLE IF NOT EXISTS flights_raw (
    fl_date DATE,
    carrier VARCHAR(10),
    origin CHAR(3),
    dest CHAR(3),
    crs_dep_time INT,
    dep_delay NUMERIC,
    arr_delay NUMERIC,
    cancelled NUMERIC,
    cancellation_code CHAR(1),
    diverted NUMERIC,
    distance NUMERIC,
    carrier_delay NUMERIC,
    weather_delay NUMERIC,
    nas_delay NUMERIC,
    security_delay NUMERIC,
    late_aircraft_delay NUMERIC
);

CREATE TABLE IF NOT EXISTS dim_carrier (
    carrier VARCHAR(10) PRIMARY KEY,
    carrier_name TEXT
);

CREATE TABLE IF NOT EXISTS dim_airport (
    airport CHAR(3) PRIMARY KEY,
    airport_name TEXT,
    city TEXT,
    state CHAR(2),
    latitude NUMERIC,
    longitude NUMERIC
);

CREATE INDEX IF NOT EXISTS idx_raw_date ON flights_raw (fl_date);
CREATE INDEX IF NOT EXISTS idx_raw_origin ON flights_raw (origin);
CREATE INDEX IF NOT EXISTS idx_raw_dest ON flights_raw (dest);
CREATE INDEX IF NOT EXISTS idx_raw_carrier ON flights_raw (carrier);
