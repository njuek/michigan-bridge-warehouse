# Michigan Bridge Condition Warehouse

A tested analytics warehouse for ten years of Michigan bridge inspection data, built with **DuckDB** and **dbt**.
It turns five releases of the FHWA National Bridge Inventory (2014–2022, ~11,300 bridges each) and the
CDC Social Vulnerability Index into a star schema that answers questions like:

- Which bridges fell into poor condition in the latest inspection cycle, and how much traffic do they carry?
- Which counties have the highest share of poor bridges, by count and by deck area?
- Do the most socially vulnerable counties carry more poor bridges?

```
raw files ──► scripts/extract_load.py ──► raw.* (DuckDB) ──► dbt: staging ► intermediate ► marts ──► dashboards / SQL
```

## What it shows (2022 NBI)

| | |
|---|---|
| Bridges in the inventory | 11,314 |
| In poor condition | 1,269 (11.2% by count, 8.0% by deck area) |
| Daily vehicle crossings on poor bridges | ~6.8 million |
| Newly poor since 2020 | 264. The busiest is I-696 over I-75 (Oakland County), 209,000 vehicles/day |

Counties in the third SVI quartile have the highest burden in every year: about 0.19 poor bridges per 1,000 residents,
against 0.06–0.13 elsewhere. The most-vulnerable quartile has only 1–6 Michigan counties (SVI ranks are national), so
that group is too small to compare on its own. See [`analyses/`](analyses/).

## Data model

```mermaid
erDiagram
    dim_county ||--o{ dim_bridge : "located in"
    dim_county ||--o{ fct_bridge_inspection : ""
    dim_bridge ||--o{ fct_bridge_inspection : "inspected"
    dim_county ||--o{ fct_county_svi : ""
    dim_county ||--o{ mart_county_condition : ""

    dim_bridge {
        varchar structure_number PK
        varchar county_fips FK
        varchar owner_group
        varchar material_family
        varchar design_name
        smallint year_built
        double latitude
        double longitude
    }
    dim_county {
        varchar county_fips PK
        varchar county_name
        integer latest_population
    }
    fct_bridge_inspection {
        varchar bridge_inspection_id PK
        varchar structure_number FK
        varchar county_fips FK
        integer nbi_year
        tinyint lowest_rating
        varchar condition_class
        boolean is_newly_poor
        integer adt
        double deck_area_m2
    }
    fct_county_svi {
        varchar county_svi_id PK
        varchar county_fips FK
        integer svi_year
        double svi_overall_pctl
    }
    mart_county_condition {
        varchar county_year_id PK
        varchar county_fips FK
        integer nbi_year
        double pct_poor_by_count
        double pct_poor_by_deck_area
        double svi_overall_pctl
    }
```

| Layer | Models | Purpose |
|---|---|---|
| **raw** | `nbi_fixed_width`, `nbi_delimited`, `svi_county` | Files landed as-is, every column VARCHAR |
| **staging** (views) | `stg_nbi__fixed_width`, `stg_nbi__delimited`, `stg_svi__county` | Parse, rename, type, decode. One model per source format |
| **intermediate** (view) | `int_nbi__inspections_unioned` | Both formats unioned. Derives lowest rating, FHWA Good/Fair/Poor, deck area and age, and gets the previous cycle's rating with `lag()` |
| **marts** (tables) | `dim_bridge`, `dim_county`, `fct_bridge_inspection`, `fct_county_svi`, `mart_county_condition` | Star schema plus a county-year reporting table for BI |
| **seeds** | FHWA code lists for owner, material and design type | Turn NBI codes into readable labels |

## Data quality: what the tests catch

The NBI changed format in 2020, from fixed-width records to delimited files. Parsing errors here fail silently: in an
earlier analysis, a 20-byte position error made ~85% of bridges disappear without raising any error. The tests are
built around that risk.

| Test | Why it exists |
|---|---|
| `assert_fixed_width_aligned_with_delimited` | Year built, county, design type and facility must agree ≥97% for bridges present in both 2018 (fixed-width) and 2020 (delimited). **Shifting one field by a single byte fails this test and stops the build.** |
| `assert_condition_class_matches_fhwa` | The derived Good/Fair/Poor must match FHWA's own classification in the 2020+ files. It currently matches 22,585 of 22,585. |
| `assert_bridge_count_per_year_in_range` | Guards against bridges silently dropping out of the data |
| `assert_every_county_every_year` | All 83 counties should appear in every NBI year |
| `assert_no_future_inspection_dates` | Caught two-digit years being read as 2092 instead of 1992. Fixed by pivoting on the submission year. |
| `value_between` (custom generic) | Ratings 0–9, percentages 0–1, coordinates inside Michigan |
| `unique`, `not_null`, `relationships`, `accepted_values` | Keys, grain and referential integrity across the star schema |

Data issues found and handled:

- **Missing or impossible coordinates.** 185 records have none or fall outside Michigan. 130 of them are 2014 records
  with no coordinates, and most of the rest are 2018 records with a dropped digit (e.g. latitude 4.5). `dim_bridge`
  uses each bridge's most recent valid pair from any year. Six bridges have no valid pair at all and are flagged with
  `has_valid_coordinates = false`.
- **Missing ratings.** 21 records from 2014–2018 have no component ratings. These are reported as a warning, not
  hidden.

`dbt build` runs 61 nodes: 9 models, 3 seeds and 49 tests. Result: 60 pass, plus 1 expected warning.

## Run it

```bash
pip install -r requirements.txt
python scripts/extract_load.py          # land raw NBI + SVI files in warehouse.duckdb
dbt build --profiles-dir .              # seeds, models and tests
dbt docs generate --profiles-dir . && dbt docs serve --profiles-dir .   # lineage graph and column docs
```

Adding a new NBI year: drop `MI24.txt` into `data/raw/nbi/` and run `python scripts/extract_load.py --years 2024`,
then `dbt build`. Loads are idempotent per year.

## Roadmap

- [ ] `dbt snapshot` (SCD Type 2) for bridge attribute history: reconstruction, owner and posting changes
- [ ] Incremental `fct_bridge_inspection` keyed on `nbi_year`, demonstrated by loading 2014–2020 first and then appending 2022
- [ ] Power BI report on `mart_county_condition` and `fct_bridge_inspection`

## Sources

- FHWA [National Bridge Inventory](https://www.fhwa.dot.gov/bridge/nbi/ascii.cfm), Michigan, 2014–2022. Field
  definitions follow the FHWA *Recording and Coding Guide for the Structure Inventory and Appraisal of the Nation's Bridges*.
- CDC/ATSDR [Social Vulnerability Index](https://www.atsdr.cdc.gov/place-health/php/svi/), county level, 2014–2022.

Both are public US government data. Related work: an equity-weighted bridge prioritization study of the same 83
counties (under peer review), and an interactive [Michigan bridge dashboard](https://njuek.github.io/michigan-bridge-dashboard/).

*Kelvin Njue*
