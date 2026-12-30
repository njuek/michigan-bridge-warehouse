{#- Grain: one row per bridge per NBI year. The core fact table for condition analysis. -#}

select
    structure_number || '-' || nbi_year               as bridge_inspection_id,
    structure_number,
    county_fips,
    nbi_year,
    inspection_date,
    inspection_frequency_months,
    deck_rating,
    superstructure_rating,
    substructure_rating,
    culvert_rating,
    channel_rating,
    lowest_rating,
    condition_class,
    condition_class = 'Poor'                          as is_poor,
    prev_nbi_year,
    prev_lowest_rating,
    lowest_rating - prev_lowest_rating                as rating_change,
    -- Newly poor: rated Fair/Good last cycle, Poor this cycle.
    coalesce(condition_class = 'Poor' and prev_lowest_rating >= 5, false)
                                                      as is_newly_poor,
    adt,
    adt_year,
    truck_pct,
    round(adt * truck_pct / 100.0)                    as truck_adt,
    deck_area_m2,
    age_years,
    is_scour_critical,
    source_format
from {{ ref('int_nbi__inspections_unioned') }}
