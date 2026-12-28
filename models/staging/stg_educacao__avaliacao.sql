select
    to_hex(id_aluno) as id_aluno,
    id_turma,
    frequencia as percentual_frequencia,
    safe_cast(bimestre as int64) as bimestre,
    disciplina_1 as nota_disciplina_1,
    disciplina_2 as nota_disciplina_2,
    disciplina_3 as nota_disciplina_3,
    disciplina_4 as nota_disciplina_4
from {{ source('educacao', 'avaliacao') }}
