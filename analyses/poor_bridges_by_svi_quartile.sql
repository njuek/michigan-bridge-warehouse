-- Do the most socially vulnerable counties carry more poor bridges?
-- Compile with `dbt compile --select poor_bridges_by_svi_quartile`, run against the warehouse.
select
    nbi_year,
    svi_quartile,
    count(*)                                              as n_counties,
    sum(n_bridges)                                        as n_bridges,
    round(sum(n_poor) / sum(n_bridges), 3)                as pct_poor_by_count,
    round(sum(n_poor) * 1000.0 / sum(total_population), 2) as poor_bridges_per_1k_residents
from {{ ref('mart_county_condition') }}
group by all
order by nbi_year, svi_quartile
