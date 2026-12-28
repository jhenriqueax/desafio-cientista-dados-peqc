select
    ano as ano_letivo,
    id_turma,
    to_hex(id_aluno) as id_aluno
from {{ source('educacao', 'turma') }}
