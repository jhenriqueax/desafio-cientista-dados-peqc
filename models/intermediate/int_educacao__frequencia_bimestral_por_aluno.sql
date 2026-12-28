select
    avaliacao.id_aluno,
    avaliacao.id_turma,
    avaliacao.bimestre,
    avaliacao.percentual_frequencia,
    aluno.faixa_etaria
from {{ ref('stg_educacao__avaliacao') }} as avaliacao
left join {{ ref('stg_educacao__aluno') }} as aluno
    on avaliacao.id_aluno = aluno.id_aluno
