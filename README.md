# Frequência escolar por faixa etária

Qual parcela dos alunos avaliados teve frequência abaixo de 75% em cada bimestre? A tabela `rmi_analytics.mart_educacao__baixa_frequencia` responde por faixa etária. São 20 linhas: cinco faixas em quatro bimestres.

## Resultado

| Bimestre | Alunos avaliados | Sem frequência | Com conflito | Com classificação | Abaixo de 75% | Percentual |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1º | 66.944 | 762 | 13 | 66.169 | 6.389 | 9,66% |
| 2º | 58.571 | 315 | 88 | 58.168 | 6.954 | 11,96% |
| 3º | 50.886 | 409 | 15 | 50.462 | 4.377 | 8,67% |
| 4º | 44.705 | 136 | 0 | 44.569 | 1.523 | 3,42% |

No 2º bimestre, 1.130 dos 2.226 alunos de 0 a 5 anos ficaram abaixo do corte (50,76%). Entre os de 15 a 17 anos, foram 3.507 de 45.198 (7,76%). A primeira faixa teve a maior proporção naquele bimestre. A segunda concentrou o maior número de alunos abaixo do corte.

A cobertura muda bastante ao longo do ano. A faixa de 0 a 5 anos passa de 3.483 avaliados no 1º bimestre para 45 no 4º. Comparar os percentuais exige levar essa mudança de composição em conta. Os resultados descrevem a base anonimizada e aleatorizada do desafio.

## Como contar um aluno

A fonte é `avaliacao.frequencia`, o percentual geral do aluno no bimestre. A tabela `frequencia` traz outra medida, por disciplina e intervalo de datas. Nos Parquets fornecidos, seu menor valor é 97,33%.

Um aluno pode aparecer em mais de uma avaliação no mesmo bimestre. Para contá-lo uma vez, o modelo examina as frequências preenchidas. Se todas forem menores que 75%, ele entra no numerador. Se todas forem de 75% para cima, ele entra apenas no denominador. Valores nos dois lados do corte contam como conflito. Um aluno cujos registros estão todos nulos conta como sem frequência. Esses dois últimos grupos ficam visíveis na tabela e fora do cálculo do percentual. Com denominador zero, o percentual fica nulo.

Essa regra evita tirar uma média sem conhecer o número de dias letivos por registro. Para combinar faixas etárias, some os alunos abaixo do corte e divida pela soma dos alunos com classificação. Cada aluno pode entrar uma vez em cada bimestre.

## Dos Parquets ao mart

| Camada | O que acontece |
| --- | --- |
| `rmi_raw` | Carga dos cinco arquivos. Os nomes e tipos vêm do Parquet. |
| `stg_educacao__*` | Uma view por fonte. O ID do aluno passa de bytes para hexadecimal em todas as tabelas. As datas viram `DATE` e o bimestre, `INT64`. Espaços nas pontas e textos vazios são tratados em disciplina e faixa etária. |
| `int_educacao__frequencia_bimestral_por_aluno` | Parte da avaliação e busca a faixa etária com um `LEFT JOIN` em `aluno.id_aluno`. Mantém a turma da avaliação e todas as linhas de origem. |
| `mart_educacao__baixa_frequencia` | Consolida por aluno e bimestre, depois por bimestre e faixa etária. O resultado fica materializado como tabela para consulta. |

O cadastro tem uma linha por aluno. Todas as 221.687 avaliações encontraram faixa etária por essa chave, enquanto 10.182 ficariam de fora se a existência do par aluno–turma em `turma` fosse obrigatória. A faixa usada é a do cadastro disponível. Uma eventual ausência aparece como “Sem informação” no mart. Escola, turma e frequência por disciplina também têm staging e testes próprios.

As views evitam armazenar cópias intermediárias. O mart é pequeno e a fonte é uma extração fechada, então a tabela é recalculada por inteiro. Para acompanhar uma mesma coorte no tempo, o próximo dado a buscar seria o histórico de matrícula e movimentação de turma. Ele ajudaria a distinguir mudança de turma, saída da rede e ausência de avaliação.

## Reprodução

Use Python 3.12, Google Cloud CLI e um projeto com BigQuery habilitado. A conta precisa poder executar consultas, criar os datasets e gravar tabelas. A carga e os modelos usam a localização `US`. Na raiz do repositório, substitua o valor de `BQ_PROJECT` pelo ID do projeto escolhido.

```sh
export BQ_PROJECT="seu-projeto-gcp"
python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
gcloud auth application-default login --project="$BQ_PROJECT"

python scripts/carregar_fontes.py
dbt debug --profiles-dir .
dbt build --profiles-dir .
```

O script baixa os Parquets do bucket público `gs://case_vagas/rmi` em `data/`, cria `rmi_raw` e `rmi_analytics` e carrega as fontes ausentes. Se a tabela já existir, ele confere a contagem de linhas com o arquivo local. Essa conferência serve para repetir o exercício com a mesma extração. Ela não detecta alterações de conteúdo que mantenham a contagem.

Para consultar o resultado no BigQuery, selecione o projeto onde rodou a carga e execute:

```sql
select
    bimestre,
    faixa_etaria,
    alunos_avaliados,
    alunos_abaixo_75,
    alunos_sem_frequencia,
    alunos_com_conflito,
    round(percentual_abaixo_75, 2) as percentual_abaixo_75
from `rmi_analytics.mart_educacao__baixa_frequencia`
order by bimestre, safe_cast(regexp_extract(faixa_etaria, r'^\d+') as int64)
```

## O que os testes cobrem

- **Cadastros e vínculos.** Unicidade e preenchimento das chaves de aluno e escola protegem os joins. Os testes de relacionamento encontram IDs sem cadastro. Os domínios de bimestre e disciplina detectam códigos inesperados.
- **Período de frequência.** As duas datas precisam estar preenchidas após a conversão. O teste de regra de negócio falha quando o fim antecede o início.
- **Escala do percentual.** Todo valor informado em avaliação ou frequência deve estar entre 0 e 100, inclusive. Zero é uma frequência válida. Um campo vazio indica informação ausente.
- **Contagem do indicador.** Um teste compara os registros antes e depois do join, inclusive suas repetições. Outro reconcilia o mart com a quantidade de alunos distintos da avaliação, confere as categorias e verifica a unicidade de bimestre e faixa.

Dois testes unitários exercitam o mart com dados fictícios. No primeiro, quatro alunos produzem um caso abaixo do corte, um com exatamente 75%, um conflito e um sem frequência. A taxa esperada é 50% (1 de 2 classificáveis). No segundo, ninguém tem classificação definida e a taxa fica nula.

O build de referência passou com seis views, uma tabela, 30 testes de dados e dois testes unitários. O [notebook](notebooks/frequencia.ipynb) documenta as escolhas de medida, chave e denominador e mostra, para cada faixa etária e bimestre, o percentual e a fração de alunos que o originou. Para executá-lo separadamente, rode `python scripts/carregar_fontes.py --somente-baixar` e abra o arquivo no Jupyter com o ambiente do projeto. O [enunciado original](ENUNCIADO.md) acompanha a solução.
