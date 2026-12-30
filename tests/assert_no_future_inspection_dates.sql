-- An inspection cannot be dated after the year its record was submitted.
select structure_number, nbi_year, inspection_date
from {{ ref('fct_bridge_inspection') }}
where inspection_date > make_date(nbi_year, 12, 31)
