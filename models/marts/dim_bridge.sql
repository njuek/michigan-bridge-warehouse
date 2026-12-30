{#- One row per bridge (Type 1: attributes reflect the most recent inspection year).
    A Type 2 history of attribute changes is planned as a dbt snapshot. -#}

with history as (
    select
        structure_number,
        min(nbi_year)                                 as first_nbi_year,
        max(nbi_year)                                 as last_nbi_year,
        count(*)                                      as n_inspection_years
    from {{ ref('int_nbi__inspections_unioned') }}
    group by structure_number
),

latest as (
    select *
    from {{ ref('int_nbi__inspections_unioned') }}
    qualify row_number() over (partition by structure_number order by nbi_year desc) = 1
),

last_valid_location as (
    select structure_number, latitude, longitude
    from {{ ref('int_nbi__inspections_unioned') }}
    where has_valid_coordinates
    qualify row_number() over (partition by structure_number order by nbi_year desc) = 1
),

latest_year as (
    select max(nbi_year) as max_year from {{ ref('int_nbi__inspections_unioned') }}
)

select
    l.structure_number,
    l.county_fips,
    l.facility_carried,
    l.features_intersected,
    l.location_description,
    g.latitude,
    g.longitude,
    g.structure_number is not null                    as has_valid_coordinates,
    l.owner_code,
    o.owner_name,
    coalesce(o.owner_group, 'Unknown')                as owner_group,
    l.structure_material_code,
    m.material_name,
    m.material_family,
    l.structure_design_code,
    d.design_name,
    l.is_culvert,
    l.year_built,
    l.year_reconstructed,
    l.lanes_on,
    l.max_span_m,
    l.structure_length_m,
    l.deck_area_m2,
    h.first_nbi_year,
    h.last_nbi_year,
    h.n_inspection_years,
    h.last_nbi_year = y.max_year                      as is_in_latest_inventory
from latest as l
join history as h using (structure_number)
left join last_valid_location as g using (structure_number)
cross join latest_year as y
left join {{ ref('nbi_owner_codes') }}              as o on l.owner_code = o.owner_code
left join {{ ref('nbi_structure_material_codes') }} as m on l.structure_material_code = m.material_code
left join {{ ref('nbi_structure_design_codes') }}   as d on l.structure_design_code = d.design_code
