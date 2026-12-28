select
    id_escola,
    bairro as id_bairro
from {{ source('educacao', 'escola') }}
