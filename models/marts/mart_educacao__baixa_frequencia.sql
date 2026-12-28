with aluno_bimestre as (
    select
        bimestre,
        coalesce(faixa_etaria, 'Sem informação') as faixa_etaria,
        id_aluno,
        min(percentual_frequencia) as menor_frequencia,
        max(percentual_frequencia) as maior_frequencia
    from {{ ref('int_educacao__frequencia_bimestral_por_aluno') }}
    group by bimestre, faixa_etaria, id_aluno
),
contagem as (
    select
        bimestre,
        faixa_etaria,
        count(*) as alunos_avaliados,
        countif(maior_frequencia < 75) as alunos_abaixo_75,
        countif(menor_frequencia >= 75) as alunos_com_75_ou_mais,
        countif(maior_frequencia is null) as alunos_sem_frequencia,
        countif(menor_frequencia < 75 and maior_frequencia >= 75) as alunos_com_conflito
    from aluno_bimestre
    group by bimestre, faixa_etaria
)
select
    *,
    100 * safe_divide(alunos_abaixo_75, alunos_abaixo_75 + alunos_com_75_ou_mais) as percentual_abaixo_75
from contagem
