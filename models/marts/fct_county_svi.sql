{#- Grain: one row per county per SVI release (released every two years, aligned with NBI years). -#}

select
    county_fips || '-' || svi_year                    as county_svi_id,
    county_fips,
    svi_year,
    total_population,
    svi_overall_pctl,
    svi_socioeconomic_pctl,
    svi_household_pctl,
    svi_minority_language_pctl,
    svi_housing_transport_pctl,
    -- Quartile of national vulnerability rank; Q4 = most vulnerable 25% of US counties.
    case
        when svi_overall_pctl >= 0.75 then 'Q4 (most vulnerable)'
        when svi_overall_pctl >= 0.50 then 'Q3'
        when svi_overall_pctl >= 0.25 then 'Q2'
        when svi_overall_pctl >= 0    then 'Q1 (least vulnerable)'
    end                                               as svi_quartile
from {{ ref('stg_svi__county') }}
