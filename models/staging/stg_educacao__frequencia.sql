select
    id_escola,
    to_hex(id_aluno) as id_aluno,
    id_turma,
    safe_cast(data_inicio as date) as data_inicio,
    safe_cast(data_fim as date) as data_fim,
    nullif(trim(disciplina), '') as disciplina,
    registro.frequencia as percentual_frequencia
from {{ source('educacao', 'frequencia') }} as registro
