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

O número de alunos avaliados muda bastante ao longo do ano. Na faixa de 0 a 5 anos, havia 3.483 alunos no 1º bimestre e apenas 45 no 4º. Por isso, vale olhar quantos alunos entraram na conta antes de comparar os percentuais. Os resultados descrevem a base anonimizada e aleatorizada do desafio.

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

Como o cadastro tem uma linha por aluno, basta o ID do aluno para buscar a faixa etária. Assim foi possível encontrar a faixa de todas as 221.687 avaliações. Se o join também exigisse que o aluno aparecesse com a mesma turma em `turma`, perderíamos 10.182 avaliações. A faixa etária vem do cadastro disponível. Se ela faltar, o mart mostra “Sem informação”. Escola, turma e frequência por disciplina também têm staging e testes próprios.

As views evitam armazenar cópias intermediárias. Como o mart é pequeno e os arquivos vêm de uma única extração, o dbt recalcula a tabela inteira a cada execução. Para acompanhar os mesmos alunos de um bimestre para outro, seria preciso consultar o histórico de matrículas e mudanças de turma. Com ele, seria mais fácil entender por que um aluno deixou de aparecer nas avaliações: pode ter mudado de turma, saído da rede ou ficado sem avaliação naquele período.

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

Os dois testes unitários usam dados fictícios. No primeiro, há quatro alunos. Um ficou abaixo do corte, outro teve exatamente 75%, o terceiro tem registros nos dois lados do corte e o último está sem frequência informada. A taxa esperada é 50% (1 de 2 classificáveis). No segundo, ninguém tem classificação definida e a taxa fica nula.

O dbt criou seis views e uma tabela. Os 30 testes de dados e os dois testes unitários passaram.

O [notebook](notebooks/frequencia.ipynb) mostra por que usamos a frequência da avaliação, como buscamos a faixa etária e como contamos os alunos que aparecem mais de uma vez no bimestre. No gráfico, cada percentual vem acompanhado da contagem que entrou no cálculo. Para executá-lo separadamente, rode `python scripts/carregar_fontes.py --somente-baixar` e abra o arquivo no Jupyter com o ambiente do projeto. O [enunciado original](ENUNCIADO.md) acompanha a solução.
