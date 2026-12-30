"""Extract-load step: land raw Michigan NBI and SVI files in DuckDB's `raw` schema, untransformed.

The NBI arrives in two formats:
  * 2014-2018: FHWA fixed-width records (one 432-character line per bridge)
  * 2020+:     comma-delimited with single-quoted text fields

Both are landed as-is (every value VARCHAR); parsing, typing and cleaning happen in dbt.
Loads are idempotent per year: re-loading a year replaces that year's rows.

Usage:
    python scripts/extract_load.py                    # every year found in data/raw
    python scripts/extract_load.py --years 2022       # add or reload one year
"""
from __future__ import annotations

import argparse
import os
import re
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parents[1]
NBI_DIR = ROOT / "data" / "raw" / "nbi"
SVI_DIR = ROOT / "data" / "raw" / "svi"
DB_PATH = Path(os.environ.get("WAREHOUSE_PATH", ROOT / "warehouse.duckdb"))


def nbi_files() -> dict[int, Path]:
    files = {}
    for p in NBI_DIR.glob("MI*.txt"):
        m = re.fullmatch(r"MI(\d{2})\.txt", p.name, flags=re.IGNORECASE)
        if m:
            files[2000 + int(m.group(1))] = p
    return dict(sorted(files.items()))


def is_delimited(path: Path) -> bool:
    with path.open("r", encoding="latin-1") as f:
        return f.readline().startswith("STATE_CODE_001")


def load_nbi(con: duckdb.DuckDBPyConnection, year: int, path: Path) -> None:
    src = path.as_posix()
    if is_delimited(path):
        con.execute(
            f"""
            create table if not exists raw.nbi_delimited as
            select null::integer as nbi_year, null::varchar as source_file,
                   null::timestamp as loaded_at, *
            from read_csv('{src}', all_varchar = true) limit 0
            """
        )
        con.execute("delete from raw.nbi_delimited where nbi_year = ?", [year])
        con.execute(
            f"""
            insert into raw.nbi_delimited by name
            select {year} as nbi_year, '{path.name}' as source_file,
                   current_timestamp as loaded_at, *
            from read_csv('{src}', all_varchar = true)
            """
        )
        table = "raw.nbi_delimited"
    else:
        con.execute(
            """
            create table if not exists raw.nbi_fixed_width (
                nbi_year integer, source_file varchar, loaded_at timestamp,
                line_number bigint, record varchar
            )
            """
        )
        con.execute("delete from raw.nbi_fixed_width where nbi_year = ?", [year])
        # Read each line whole: a delimiter that never occurs keeps the record in one column.
        con.execute(
            f"""
            insert into raw.nbi_fixed_width
            select {year}, '{path.name}', current_timestamp,
                   row_number() over (), rtrim(record, chr(13))
            from read_csv('{src}', header = false, delim = chr(1), quote = '',
                          columns = {{'record': 'VARCHAR'}})
            """
        )
        table = "raw.nbi_fixed_width"
    n = con.execute(f"select count(*) from {table} where nbi_year = ?", [year]).fetchone()[0]
    print(f"  NBI {year}: {n:>6,} rows -> {table}")


def load_svi(con: duckdb.DuckDBPyConnection) -> None:
    files = sorted(SVI_DIR.glob("SVI_*_MI_county.csv"))
    paths = ", ".join(f"'{p.as_posix()}'" for p in files)
    con.execute(
        f"""
        create or replace table raw.svi_county as
        select cast(regexp_extract(filename, 'SVI_(\\d{{4}})_', 1) as integer) as svi_year,
               current_timestamp as loaded_at, * exclude (filename)
        from read_csv([{paths}], all_varchar = true, union_by_name = true, filename = true)
        """
    )
    for y, n in con.execute(
        "select svi_year, count(*) from raw.svi_county group by 1 order by 1"
    ).fetchall():
        print(f"  SVI {y}: {n:>6,} counties -> raw.svi_county")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--years", type=int, nargs="*", help="NBI years to load (default: all files found)")
    args = parser.parse_args()

    available = nbi_files()
    years = args.years or list(available)
    missing = [y for y in years if y not in available]
    if missing:
        raise SystemExit(f"No raw NBI file for {missing}; found {list(available)}")

    print(f"Loading into {DB_PATH}")
    with duckdb.connect(str(DB_PATH)) as con:
        con.execute("create schema if not exists raw")
        for y in years:
            load_nbi(con, y, available[y])
        load_svi(con)


if __name__ == "__main__":
    main()
