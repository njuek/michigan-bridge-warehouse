{#- Clean the 2020+ delimited NBI files into the same columns and types as
    stg_nbi__fixed_width. Lengths here are already in metres. -#}

with source as (
    select * from {{ source('raw', 'nbi_delimited') }}
),

fields as (
    select
        nbi_year,
        {{ nbi_clean('STRUCTURE_NUMBER_008') }}     as structure_number,
        {{ nbi_clean('COUNTY_CODE_003') }}          as county_code,
        {{ nbi_clean('PLACE_CODE_004') }}           as place_code,
        {{ nbi_clean('FEATURES_DESC_006A') }}       as features_intersected,
        {{ nbi_clean('FACILITY_CARRIED_007') }}     as facility_carried,
        {{ nbi_clean('LOCATION_009') }}             as location_description,
        {{ nbi_clean('LAT_016') }}                  as lat_dms,
        {{ nbi_clean('LONG_017') }}                 as long_dms,
        {{ nbi_clean('MAINTENANCE_021') }}          as maintenance_code,
        {{ nbi_clean('OWNER_022') }}                as owner_code,
        {{ nbi_clean('FUNCTIONAL_CLASS_026') }}     as functional_class_code,
        {{ nbi_clean('YEAR_BUILT_027') }}           as year_built,
        {{ nbi_clean('TRAFFIC_LANES_ON_028A') }}    as lanes_on,
        {{ nbi_clean('ADT_029') }}                  as adt,
        {{ nbi_clean('YEAR_ADT_030') }}             as adt_year,
        {{ nbi_clean('APPR_WIDTH_MT_032') }}        as approach_width_m,
        {{ nbi_clean('STRUCTURE_KIND_043A') }}      as structure_material_code,
        {{ nbi_clean('STRUCTURE_TYPE_043B') }}      as structure_design_code,
        {{ nbi_clean('MAX_SPAN_LEN_MT_048') }}      as max_span_m,
        {{ nbi_clean('STRUCTURE_LEN_MT_049') }}     as structure_length_m,
        {{ nbi_clean('DECK_WIDTH_MT_052') }}        as deck_width_m,
        {{ nbi_clean('DECK_COND_058') }}            as deck_cond,
        {{ nbi_clean('SUPERSTRUCTURE_COND_059') }}  as superstructure_cond,
        {{ nbi_clean('SUBSTRUCTURE_COND_060') }}    as substructure_cond,
        {{ nbi_clean('CHANNEL_COND_061') }}         as channel_cond,
        {{ nbi_clean('CULVERT_COND_062') }}         as culvert_cond,
        {{ nbi_clean('DATE_OF_INSPECT_090') }}      as inspection_mmyy,
        {{ nbi_clean('INSPECT_FREQ_MONTHS_091') }}  as inspection_frequency_months,
        {{ nbi_clean('YEAR_RECONSTRUCTED_106') }}   as year_reconstructed,
        {{ nbi_clean('PERCENT_ADT_TRUCK_109') }}    as truck_pct,
        {{ nbi_clean('SCOUR_CRITICAL_113') }}       as scour_critical_code
    from source
)

select
    structure_number,
    nbi_year,
    '26' || lpad(county_code, 3, '0')                           as county_fips,
    lpad(place_code, 5, '0')                                    as place_code,
    features_intersected,
    facility_carried,
    location_description,
    {{ nbi_dms_to_decimal('lat_dms', 2) }}                      as latitude,
    {{ nbi_dms_to_decimal('long_dms', 3) }}                     as longitude,
    lpad(maintenance_code, 2, '0')                              as maintenance_code,
    lpad(owner_code, 2, '0')                                    as owner_code,
    lpad(functional_class_code, 2, '0')                         as functional_class_code,
    try_cast(year_built as smallint)                            as year_built,
    try_cast(lanes_on as smallint)                              as lanes_on,
    try_cast(adt as integer)                                    as adt,
    try_cast(adt_year as smallint)                              as adt_year,
    try_cast(approach_width_m as double)                        as approach_width_m,
    structure_material_code,
    lpad(structure_design_code, 2, '0')                         as structure_design_code,
    try_cast(max_span_m as double)                              as max_span_m,
    try_cast(structure_length_m as double)                      as structure_length_m,
    try_cast(deck_width_m as double)                            as deck_width_m,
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
    'delimited'                                                 as source_format
from fields
