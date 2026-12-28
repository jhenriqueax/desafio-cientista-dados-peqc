-- O período pode começar e terminar no mesmo dia.
select id_aluno, id_turma, data_inicio, data_fim
from {{ ref('stg_educacao__frequencia') }}
where data_inicio > data_fim
