{#- One row per bridge per NBI year across both source formats, with the derived condition
    fields every downstream model needs. -#}

with unioned as (
    select * from {{ ref('stg_nbi__fixed_width') }}
    union all by name
    select * from {{ ref('stg_nbi__delimited') }}
),

derived as (
    select
        *,
        structure_design_code = '19' or culvert_rating is not null          as is_culvert,
        -- FHWA classifies a bridge by its lowest major-component rating; culverts by Item 62.
        case
            when culvert_rating is not null then culvert_rating
            else least(deck_rating, superstructure_rating, substructure_rating)
        end                                                                  as lowest_rating,
        -- Deck area per FHWA: structure length x deck width, or approach width when the
        -- deck width is coded 0 (e.g. culverts under fill).
        round(structure_length_m * coalesce(nullif(deck_width_m, 0), approach_width_m), 1)
                                                                             as deck_area_m2,
        case when year_built between 1800 and nbi_year then nbi_year - year_built end
                                                                             as age_years,
        scour_critical_code in ('0', '1', '2', '3')                          as is_scour_critical,
        -- Michigan's bounding box. Some records carry a dropped digit (e.g. latitude 4.5);
        -- dim_bridge falls back to the bridge's most recent valid coordinates.
        coalesce(latitude between 41.6 and 48.4 and longitude between -90.5 and -82.1, false)
                                                                             as has_valid_coordinates
    from unioned
)

select
    *,
    case
        when lowest_rating >= 7 then 'Good'
        when lowest_rating >= 5 then 'Fair'
        when lowest_rating >= 0 then 'Poor'
    end                                                                      as condition_class,
    -- Previous inspection cycle for the same bridge (NBI years are two apart here).
    lag(nbi_year)      over bridge_history                                   as prev_nbi_year,
    lag(lowest_rating) over bridge_history                                   as prev_lowest_rating
from derived
window bridge_history as (partition by structure_number order by nbi_year)
