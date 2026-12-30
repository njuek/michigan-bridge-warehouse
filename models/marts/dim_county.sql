{#- One row per Michigan county. Descriptive attributes come from the most recent SVI release;
    year-by-year SVI scores live in fct_county_svi. -#}

select
    county_fips,
    county_name,
    area_sq_mi,
    total_population as latest_population,
    svi_year         as latest_svi_year
from {{ ref('stg_svi__county') }}
qualify row_number() over (partition by county_fips order by svi_year desc) = 1
