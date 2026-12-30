-- Bridges that dropped into Poor condition in the latest cycle, busiest first:
-- a starting list for a review or maintenance-planning conversation.
select
    f.structure_number,
    c.county_name,
    b.facility_carried,
    b.features_intersected,
    f.prev_lowest_rating,
    f.lowest_rating,
    f.adt,
    f.age_years
from {{ ref('fct_bridge_inspection') }} as f
join {{ ref('dim_bridge') }}  as b using (structure_number)
join {{ ref('dim_county') }}  as c on f.county_fips = c.county_fips
where f.is_newly_poor
  and f.nbi_year = (select max(nbi_year) from {{ ref('fct_bridge_inspection') }})
order by f.adt desc
limit 25
