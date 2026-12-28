select
    to_hex(id_aluno) as id_aluno,
    id_turma,
    nullif(trim(faixa_etaria), '') as faixa_etaria,
    bairro as id_bairro
from {{ source('educacao', 'aluno') }}
