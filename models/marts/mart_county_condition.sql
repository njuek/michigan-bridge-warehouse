{#- Reporting mart for dashboards: one row per county per year, bridge condition joined to that
    year's social vulnerability. Poor share is reported both by count and by deck area, the
    measure FHWA uses for performance targets. -#}

with by_county_year as (
    select
        county_fips,
        nbi_year,
        count(*)                                                  as n_bridges,
        count(*) filter (where is_poor)                           as n_poor,
        count(*) filter (where is_newly_poor)                     as n_newly_poor,
        count(*) filter (where is_scour_critical)                 as n_scour_critical,
        sum(deck_area_m2)                                         as deck_area_m2,
        sum(deck_area_m2) filter (where is_poor)                  as poor_deck_area_m2,
        sum(adt) filter (where is_poor)                           as daily_crossings_on_poor,
        round(avg(age_years), 1)                                  as avg_age_years
    from {{ ref('fct_bridge_inspection') }}
    group by county_fips, nbi_year
)

select
    b.county_fips || '-' || b.nbi_year                            as county_year_id,
    b.county_fips,
    c.county_name,
    b.nbi_year,
    b.n_bridges,
    b.n_poor,
    round(b.n_poor / b.n_bridges, 4)                              as pct_poor_by_count,
    round(coalesce(b.poor_deck_area_m2, 0) / nullif(b.deck_area_m2, 0), 4)
                                                                  as pct_poor_by_deck_area,
    b.n_newly_poor,
    b.n_scour_critical,
    coalesce(b.daily_crossings_on_poor, 0)                        as daily_crossings_on_poor,
    b.avg_age_years,
    s.total_population,
    round(1000.0 * b.n_poor / nullif(s.total_population, 0), 3)   as poor_bridges_per_1k_residents,
    s.svi_overall_pctl,
    s.svi_quartile,
    -- Statewide rank on poor share (1 = worst) within the year.
    rank() over (partition by b.nbi_year order by b.n_poor / b.n_bridges desc)
                                                                  as poor_share_rank_in_year
from by_county_year as b
join {{ ref('dim_county') }} as c using (county_fips)
left join {{ ref('fct_county_svi') }} as s
    on b.county_fips = s.county_fips and b.nbi_year = s.svi_year
