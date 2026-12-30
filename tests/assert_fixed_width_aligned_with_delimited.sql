-- Guards the fixed-width byte positions. For bridges present in both the last fixed-width
-- year (2018) and the first delimited year (2020), fields that rarely change must agree.
-- A shifted position makes agreement collapse, so fail if it drops below 97%.
with pairs as (
    select
        (a.year_built = b.year_built)::int                   as same_year_built,
        (a.county_fips = b.county_fips)::int                 as same_county,
        (a.structure_design_code = b.structure_design_code)::int as same_design,
        (a.facility_carried = b.facility_carried)::int       as same_facility
    from {{ ref('stg_nbi__fixed_width') }} as a
    join {{ ref('stg_nbi__delimited') }} as b using (structure_number)
    where a.nbi_year = 2018 and b.nbi_year = 2020
)
select *
from (
    select avg(same_year_built) as year_built_agreement, avg(same_county) as county_agreement,
           avg(same_design) as design_agreement, avg(same_facility) as facility_agreement
    from pairs
)
where least(year_built_agreement, county_agreement, design_agreement, facility_agreement) < 0.97
