with esperado as (
    select bimestre, count(distinct id_aluno) as alunos
    from {{ ref('stg_educacao__avaliacao') }}
    group by bimestre
),
resumo as (
    select
        bimestre,
        sum(alunos_avaliados) as total,
        sum(alunos_abaixo_75 + alunos_com_75_ou_mais + alunos_sem_frequencia + alunos_com_conflito) as classificados,
        count(*) as linhas,
        count(distinct faixa_etaria) as faixas
    from {{ ref('mart_educacao__baixa_frequencia') }}
    group by bimestre
)
select *
from esperado
full join resumo using (bimestre)
where alunos is distinct from total
   or total is distinct from classificados
   or linhas != faixas
