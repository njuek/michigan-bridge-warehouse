-- A parsing error silently drops bridges rather than failing loudly: wrong fixed-width
-- positions once left ~1,700 of ~11,200 Michigan bridges in an earlier analysis.
-- Fails for any NBI year whose bridge count is outside the plausible statewide range.
select nbi_year, count(*) as n_bridges
from {{ ref('fct_bridge_inspection') }}
group by nbi_year
having count(*) not between {{ var('min_bridges_per_year') }} and {{ var('max_bridges_per_year') }}
