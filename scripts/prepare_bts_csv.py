"""Normalize BTS on-time zips and lookup files into CSVs that match sql/01_schema.sql.

Flights are read straight from the monthly BTS zips (no unzipping needed).
Airports come from OurAirports (coordinates, city, state); carriers from a small
reference CSV. Only airports and carriers that appear in the flights are written.

Usage (from the repository root):
    python scripts/prepare_bts_csv.py
"""
import argparse
import csv
import io
import zipfile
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

AIRPORT_FIELDS = ["airport", "airport_name", "city", "state", "latitude", "longitude"]

# Preference when OurAirports has several rows for one IATA code.
TYPE_RANK = {"large_airport": 0, "medium_airport": 1, "small_airport": 2}


def open_zipped_csv(path: Path) -> io.TextIOWrapper:
    archive = zipfile.ZipFile(path)
    csv_names = [n for n in archive.namelist() if n.lower().endswith(".csv")]
    if len(csv_names) != 1:
        raise ValueError(f"{path} should contain exactly one CSV, found {csv_names}")
    return io.TextIOWrapper(archive.open(csv_names[0]), encoding="utf-8-sig", newline="")


def convert_flights(zips: list[Path], destination: Path) -> tuple[set[str], set[str]]:
    airports: set[str] = set()
    carriers: set[str] = set()
    total = 0
    with destination.open("w", encoding="utf-8", newline="") as output_file:
        writer = csv.DictWriter(output_file, fieldnames=list(FLIGHT_COLUMNS))
        writer.writeheader()
        for path in zips:
            with open_zipped_csv(path) as input_file:
                reader = csv.DictReader(input_file)
                missing = set(FLIGHT_COLUMNS.values()) - set(reader.fieldnames or [])
                if missing:
                    raise ValueError(f"{path} is missing columns: {', '.join(sorted(missing))}")
                rows = 0
                for row in reader:
                    out = {target: row[source] for target, source in FLIGHT_COLUMNS.items()}
                    writer.writerow(out)
                    airports.update((out["origin"], out["dest"]))
                    carriers.add(out["carrier"])
                    rows += 1
            print(f"  {path.name}: {rows:,} rows")
            total += rows
    print(f"Flights: {total:,} rows from {len(zips)} file(s)")
    return airports, carriers


def state_code(row: dict[str, str]) -> str:
    # US regions look like "US-NY"; territories (PR, VI, GU, AS, MP) use their country code.
    if row["iso_country"] == "US":
        return row["iso_region"].split("-", 1)[1]
    return row["iso_country"]


def convert_airports(source: Path, destination: Path, needed: set[str]) -> None:
    with source.open("r", encoding="utf-8", newline="") as input_file:
        rows = list(csv.DictReader(input_file))

    def pick(codes_of) -> dict[str, tuple[tuple, dict[str, str]]]:
        found: dict[str, tuple[tuple, dict[str, str]]] = {}
        for row in rows:
            rank = (row["type"] == "closed", row["scheduled_service"] != "yes", TYPE_RANK.get(row["type"], 9))
            for code in codes_of(row):
                if code in needed and (code not in found or rank < found[code][0]):
                    found[code] = (rank, row)
        return found

    best = pick(lambda row: [row["iata_code"].strip()])
    # Renamed airports keep their old IATA code in "keywords" (e.g. PBI is now listed as DJT),
    # while BTS still reports the old code. Use that only for codes with no direct match.
    fallback = pick(lambda row: [k.strip() for k in row["keywords"].split(",")])
    for code, match in fallback.items():
        if code not in best:
            best[code] = match
            print(f"  {code}: matched via OurAirports keywords ({match[1]['ident']}, now IATA {match[1]['iata_code']})")

    with destination.open("w", encoding="utf-8", newline="") as output_file:
        writer = csv.DictWriter(output_file, fieldnames=AIRPORT_FIELDS)
        writer.writeheader()
        for code in sorted(best):
            row = best[code][1]
            writer.writerow({
                "airport": code,
                "airport_name": row["name"],
                "city": row["municipality"],
                "state": state_code(row),
                "latitude": row["latitude_deg"],
                "longitude": row["longitude_deg"],
            })
    missing = sorted(needed - set(best))
    print(f"Airports: {len(best):,} of {len(needed):,} matched in OurAirports")
    if missing:
        print(f"  WARNING no OurAirports match for: {', '.join(missing)}")


def convert_carriers(source: Path, destination: Path, needed: set[str]) -> None:
    with source.open("r", encoding="utf-8", newline="") as input_file:
        names = {row["carrier"]: row["carrier_name"] for row in csv.DictReader(input_file)}
    matched = sorted(needed & set(names))
    with destination.open("w", encoding="utf-8", newline="") as output_file:
        writer = csv.writer(output_file)
        writer.writerow(["carrier", "carrier_name"])
        for code in matched:
            writer.writerow([code, names[code]])
    missing = sorted(needed - set(names))
    print(f"Carriers: {len(matched)} of {len(needed)} matched in {source}")
    if missing:
        print(f"  WARNING add these codes to {source}: {', '.join(missing)}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--bts-dir", type=Path, default=Path("data/raw/bts"), help="folder of ontime_YYYY_MM.zip files")
    parser.add_argument("--airports", type=Path, default=Path("data/raw/ourairports/airports.csv"))
    parser.add_argument("--carriers", type=Path, default=Path("data/reference/carriers.csv"))
    parser.add_argument("--output-dir", type=Path, default=Path("data/raw/prepared"))
    args = parser.parse_args()

    zips = sorted(args.bts_dir.glob("ontime_*.zip"))
    if not zips:
        raise SystemExit(f"No ontime_*.zip files in {args.bts_dir}")
    args.output_dir.mkdir(parents=True, exist_ok=True)

    airports, carriers = convert_flights(zips, args.output_dir / "flights_raw.csv")
    convert_airports(args.airports, args.output_dir / "airports.csv", airports)
    convert_carriers(args.carriers, args.output_dir / "carriers.csv", carriers)


if __name__ == "__main__":
    main()
