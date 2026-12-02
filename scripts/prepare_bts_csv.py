import argparse
import csv
from pathlib import Path


FLIGHT_COLUMNS = {
    "fl_date": "FlightDate",
    "carrier": "Reporting_Airline",
    "origin": "Origin",
    "dest": "Dest",
    "crs_dep_time": "CRSDepTime",
    "dep_delay": "DepDelay",
    "arr_delay": "ArrDelay",
    "cancelled": "Cancelled",
    "cancellation_code": "CancellationCode",
    "diverted": "Diverted",
    "distance": "Distance",
    "carrier_delay": "CarrierDelay",
    "weather_delay": "WeatherDelay",
    "nas_delay": "NASDelay",
    "security_delay": "SecurityDelay",
    "late_aircraft_delay": "LateAircraftDelay",
}


def convert_csv(source: Path, destination: Path, columns: dict[str, str]) -> int:
    with source.open("r", encoding="utf-8-sig", newline="") as input_file:
        reader = csv.DictReader(input_file)
        missing = set(columns.values()) - set(reader.fieldnames or [])
        if missing:
            raise ValueError(f"{source} is missing required columns: {', '.join(sorted(missing))}")

        with destination.open("w", encoding="utf-8", newline="") as output_file:
            writer = csv.DictWriter(output_file, fieldnames=list(columns))
            writer.writeheader()
            rows = 0
            for row in reader:
                writer.writerow({target: row[source_name] for target, source_name in columns.items()})
                rows += 1
    return rows


def convert_lookup(source: Path, destination: Path, columns: dict[str, str]) -> int:
    return convert_csv(source, destination, columns)


def convert_airports(source: Path, destination: Path) -> int:
    with source.open("r", encoding="cp1252", newline="") as input_file:
        reader = csv.DictReader(input_file)
        required = {"Code", "Description"}
        missing = required - set(reader.fieldnames or [])
        if missing:
            raise ValueError(f"{source} is missing required columns: {', '.join(sorted(missing))}")

        with destination.open("w", encoding="utf-8", newline="") as output_file:
            fields = ["airport", "airport_name", "city", "state", "latitude", "longitude"]
            writer = csv.DictWriter(output_file, fieldnames=fields)
            writer.writeheader()
            rows = 0
            for row in reader:
                writer.writerow({
                    "airport": row["Code"],
                    "airport_name": row["Description"],
                    "city": "",
                    "state": "",
                    "latitude": "",
                    "longitude": "",
                })
                rows += 1
    return rows


def main() -> None:
    parser = argparse.ArgumentParser(description="Normalize BTS flight and lookup CSV files for PostgreSQL.")
    parser.add_argument("--flights", type=Path, required=True, help="BTS monthly flight CSV")
    parser.add_argument("--carriers", type=Path, required=True, help="BTS carrier lookup CSV")
    parser.add_argument("--airports", type=Path, required=True, help="BTS airport lookup CSV")
    parser.add_argument("--output-dir", type=Path, default=Path("data/raw/prepared"))
    args = parser.parse_args()

    args.output_dir.mkdir(parents=True, exist_ok=True)
    flight_rows = convert_csv(args.flights, args.output_dir / "flights_raw.csv", FLIGHT_COLUMNS)
    carrier_rows = convert_lookup(
        args.carriers,
        args.output_dir / "carriers.csv",
        {"carrier": "Code", "carrier_name": "Description"},
    )
    airport_rows = convert_airports(args.airports, args.output_dir / "airports.csv")
    print(f"Prepared {flight_rows:,} flight rows, {carrier_rows:,} carrier rows, and {airport_rows:,} airport rows.")


if __name__ == "__main__":
    main()
