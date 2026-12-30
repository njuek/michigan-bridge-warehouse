{#- CDC/ATSDR Social Vulnerability Index for Michigan counties, one row per county per release.
    RPL_* are national percentile ranks (0 = least vulnerable, 1 = most); -999 means missing. -#}

with source as (
    select * from {{ source('raw', 'svi_county') }}
)

select
    lpad(FIPS, 5, '0')                                              as county_fips,
    svi_year,
    COUNTY                                                          as county_name,
    try_cast(AREA_SQMI as double)                                   as area_sq_mi,
    try_cast(try_cast(E_TOTPOP as double) as integer)               as total_population,
    nullif(try_cast(RPL_THEMES as double), -999)                    as svi_overall_pctl,
    nullif(try_cast(RPL_THEME1 as double), -999)                    as svi_socioeconomic_pctl,
    nullif(try_cast(RPL_THEME2 as double), -999)                    as svi_household_pctl,
    nullif(try_cast(RPL_THEME3 as double), -999)                    as svi_minority_language_pctl,
    nullif(try_cast(RPL_THEME4 as double), -999)                    as svi_housing_transport_pctl
from source
