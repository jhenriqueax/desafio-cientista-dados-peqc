with registros as (
    select 'avaliacao' as origem, id_aluno, percentual_frequencia
    from {{ ref('stg_educacao__avaliacao') }}
    union all
    select 'frequencia' as origem, id_aluno, percentual_frequencia
    from {{ ref('stg_educacao__frequencia') }}
)
select *
from registros
where percentual_frequencia is not null
  and (is_nan(percentual_frequencia) or percentual_frequencia not between 0 and 100)
