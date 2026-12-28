-- Cada combinação deve aparecer com a mesma multiplicidade antes e depois do join.
with registros as (
    select id_aluno, id_turma, bimestre, percentual_frequencia, 1 as saldo
    from {{ ref('stg_educacao__avaliacao') }}

    union all

    select id_aluno, id_turma, bimestre, percentual_frequencia, -1 as saldo
    from {{ ref('int_educacao__frequencia_bimestral_por_aluno') }}
)
select id_aluno, id_turma, bimestre, percentual_frequencia
from registros
group by id_aluno, id_turma, bimestre, percentual_frequencia
having sum(saldo) != 0
