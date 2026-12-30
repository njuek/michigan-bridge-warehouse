{#- Helpers for decoding FHWA NBI field formats. Shared by both NBI staging models so the
    fixed-width and delimited years are converted identically. -#}

{#- Strip padding and the single quotes the delimited files wrap text in; blank -> null. -#}
{% macro nbi_clean(col) -%}
    nullif(trim({{ col }}, ' ''' || chr(13)), '')
{%- endmacro %}

{#- Condition ratings (Items 58-62) are 0-9; 'N' (not applicable) and anything else -> null. -#}
{% macro nbi_rating(col) -%}
    case when {{ col }} similar to '[0-9]' then cast({{ col }} as tinyint) end
{%- endmacro %}

{#- Items 16/17 are stored as degrees-minutes-seconds with hundredths: latitude DDMMSSss,
    longitude DDDMMSSss (west of Greenwich, so negative). Zero or blank -> null. -#}
{% macro nbi_dms_to_decimal(col, degree_digits) -%}
    {%- set padded = "lpad(" ~ col ~ ", " ~ (degree_digits + 6) ~ ", '0')" -%}
    case when try_cast({{ col }} as bigint) > 0 then
        {{ '-1 *' if degree_digits == 3 else '' }} round(
            cast(substr({{ padded }}, 1, {{ degree_digits }}) as double)
            + cast(substr({{ padded }}, {{ degree_digits + 1 }}, 2) as double) / 60
            + cast(substr({{ padded }}, {{ degree_digits + 3 }}, 4) as double) / 100 / 3600,
        6)
    end
{%- endmacro %}

{#- Item 90 is MMYY (the delimited files drop the leading zero, e.g. '618'). Two-digit years
    are pivoted on the NBI submission year: '0692' in the 2014 file is June 1992, not 2092. -#}
{% macro nbi_mmyy_to_date(col, reference_year) -%}
    {%- set padded = "lpad(" ~ col ~ ", 4, '0')" -%}
    case when try_cast({{ col }} as integer) > 0 then
        try_cast(make_date(
            case when 2000 + cast(substr({{ padded }}, 3, 2) as integer) > {{ reference_year }}
                 then 1900 else 2000 end + cast(substr({{ padded }}, 3, 2) as integer),
            cast(substr({{ padded }}, 1, 2) as integer),
            1) as date)
    end
{%- endmacro %}
