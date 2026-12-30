{#- Parse the 2014-2018 fixed-width NBI records by byte position.
    Positions follow the FHWA Recording and Coding Guide record layout and were verified
    against the 2020 delimited file (same bridges, same values) before use: a 20-byte
    offset error here once dropped ~85% of bridges in an earlier analysis. -#}

with source as (
    select nbi_year, record from {{ source('raw', 'nbi_fixed_width') }}
),

fields as (
    select
        nbi_year,
        {{ nbi_clean('substr(record, 4, 15)') }}   as structure_number,
        {{ nbi_clean('substr(record, 30, 3)') }}   as county_code,
        {{ nbi_clean('substr(record, 33, 5)') }}   as place_code,
        {{ nbi_clean('substr(record, 38, 24)') }}  as features_intersected,
        {{ nbi_clean('substr(record, 63, 18)') }}  as facility_carried,
        {{ nbi_clean('substr(record, 81, 25)') }}  as location_description,
        {{ nbi_clean('substr(record, 130, 8)') }}  as lat_dms,
        {{ nbi_clean('substr(record, 138, 9)') }}  as long_dms,
        {{ nbi_clean('substr(record, 151, 2)') }}  as maintenance_code,
        {{ nbi_clean('substr(record, 153, 2)') }}  as owner_code,
        {{ nbi_clean('substr(record, 155, 2)') }}  as functional_class_code,
        {{ nbi_clean('substr(record, 157, 4)') }}  as year_built,
        {{ nbi_clean('substr(record, 161, 2)') }}  as lanes_on,
        {{ nbi_clean('substr(record, 165, 6)') }}  as adt,
        {{ nbi_clean('substr(record, 171, 4)') }}  as adt_year,
        {{ nbi_clean('substr(record, 176, 4)') }}  as approach_width_dm,
        {{ nbi_clean('substr(record, 202, 1)') }}  as structure_material_code,
        {{ nbi_clean('substr(record, 203, 2)') }}  as structure_design_code,
        {{ nbi_clean('substr(record, 218, 5)') }}  as max_span_dm,
        {{ nbi_clean('substr(record, 223, 6)') }}  as structure_length_dm,
        {{ nbi_clean('substr(record, 239, 4)') }}  as deck_width_dm,
        {{ nbi_clean('substr(record, 259, 1)') }}  as deck_cond,
        {{ nbi_clean('substr(record, 260, 1)') }}  as superstructure_cond,
        {{ nbi_clean('substr(record, 261, 1)') }}  as substructure_cond,
        {{ nbi_clean('substr(record, 262, 1)') }}  as channel_cond,
        {{ nbi_clean('substr(record, 263, 1)') }}  as culvert_cond,
        {{ nbi_clean('substr(record, 287, 4)') }}  as inspection_mmyy,
        {{ nbi_clean('substr(record, 291, 2)') }}  as inspection_frequency_months,
        {{ nbi_clean('substr(record, 362, 4)') }}  as year_reconstructed,
        {{ nbi_clean('substr(record, 370, 2)') }}  as truck_pct,
        {{ nbi_clean('substr(record, 375, 1)') }}  as scour_critical_code
    from source
)

select
    structure_number,
    nbi_year,
    '26' || county_code                                         as county_fips,
    place_code,
    features_intersected,
    facility_carried,
    location_description,
    {{ nbi_dms_to_decimal('lat_dms', 2) }}                      as latitude,
    {{ nbi_dms_to_decimal('long_dms', 3) }}                     as longitude,
    maintenance_code,
    owner_code,
    functional_class_code,
    try_cast(year_built as smallint)                            as year_built,
    try_cast(lanes_on as smallint)                              as lanes_on,
    try_cast(adt as integer)                                    as adt,
    try_cast(adt_year as smallint)                              as adt_year,
    try_cast(approach_width_dm as double) / 10                  as approach_width_m,
    structure_material_code,
    structure_design_code,
    try_cast(max_span_dm as double) / 10                        as max_span_m,
    try_cast(structure_length_dm as double) / 10                as structure_length_m,
    try_cast(deck_width_dm as double) / 10                      as deck_width_m,
    {{ nbi_rating('deck_cond') }}                               as deck_rating,
    {{ nbi_rating('superstructure_cond') }}                     as superstructure_rating,
    {{ nbi_rating('substructure_cond') }}                       as substructure_rating,
    {{ nbi_rating('channel_cond') }}                            as channel_rating,
    {{ nbi_rating('culvert_cond') }}                            as culvert_rating,
    {{ nbi_mmyy_to_date('inspection_mmyy', 'nbi_year') }}                   as inspection_date,
    try_cast(inspection_frequency_months as smallint)           as inspection_frequency_months,
    nullif(try_cast(year_reconstructed as smallint), 0)         as year_reconstructed,
    try_cast(truck_pct as smallint)                             as truck_pct,
    scour_critical_code,
    'fixed_width'                                               as source_format
from fields
