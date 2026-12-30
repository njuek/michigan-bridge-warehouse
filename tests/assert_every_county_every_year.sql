-- Every one of Michigan's 83 counties should have bridges in every NBI year.
select nbi_year, count(distinct county_fips) as n_counties
from {{ ref('fct_bridge_inspection') }}
group by nbi_year
having count(distinct county_fips) <> 83
