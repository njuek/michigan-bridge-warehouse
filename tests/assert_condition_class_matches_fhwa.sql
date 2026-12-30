-- Reconciliation: the delimited files (2020+) carry FHWA's own Good/Fair/Poor classification.
-- Our derived condition_class must agree with it for every bridge.
select f.structure_number, f.nbi_year, f.condition_class, trim(r.BRIDGE_CONDITION, '''') as fhwa_condition
from {{ ref('fct_bridge_inspection') }} as f
join {{ source('raw', 'nbi_delimited') }} as r
  on f.structure_number = trim(r.STRUCTURE_NUMBER_008, ' ''')
 and f.nbi_year = r.nbi_year
where coalesce(left(f.condition_class, 1), '?') <> coalesce(nullif(trim(r.BRIDGE_CONDITION, ' '''), ''), '?')
