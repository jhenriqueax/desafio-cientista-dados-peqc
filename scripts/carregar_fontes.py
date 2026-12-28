"""Baixa os cinco Parquets do desafio e carrega as fontes no BigQuery."""

import argparse
import os
from pathlib import Path
from tempfile import NamedTemporaryFile

import pyarrow.parquet as pq
import requests
from google.api_core.exceptions import NotFound
from google.cloud import bigquery

FONTES = ("aluno", "escola", "turma", "frequencia", "avaliacao")
BUCKET = "https://storage.googleapis.com/case_vagas/rmi"
DADOS = Path(__file__).resolve().parents[1] / "data"


def baixar(nome):
    destino = DADOS / f"{nome}.parquet"
    if destino.exists():
        return destino

    with NamedTemporaryFile(dir=DADOS, delete=False) as parcial:
        temporario = Path(parcial.name)
        try:
            with requests.get(f"{BUCKET}/{nome}", stream=True, timeout=120) as resposta:
                resposta.raise_for_status()
                for bloco in resposta.iter_content(1024 * 1024):
                    parcial.write(bloco)
            parcial.flush()
            pq.read_metadata(temporario)
            temporario.replace(destino)
        finally:
            temporario.unlink(missing_ok=True)
    return destino


def carregar(cliente, nome, arquivo):
    tabela = f"{cliente.project}.rmi_raw.{nome}"
    esperado = pq.read_metadata(arquivo).num_rows
    try:
        existente = cliente.get_table(tabela)
    except NotFound:
        config = bigquery.LoadJobConfig(source_format="PARQUET", write_disposition="WRITE_EMPTY")
        with arquivo.open("rb") as dados:
            cliente.load_table_from_file(dados, tabela, job_config=config, location="US").result()
        existente = cliente.get_table(tabela)
    if existente.num_rows != esperado:
        raise ValueError(f"{tabela} tem {existente.num_rows} linhas. O arquivo tem {esperado}.")
    print(f"{tabela} — {esperado:,} linhas")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--somente-baixar", action="store_true")
    args = parser.parse_args()
    DADOS.mkdir(exist_ok=True)
    arquivos = {nome: baixar(nome) for nome in FONTES}
    if args.somente_baixar:
        return

    cliente = bigquery.Client(project=os.environ["BQ_PROJECT"])
    for nome in ("rmi_raw", "rmi_analytics"):
        dataset = bigquery.Dataset(f"{cliente.project}.{nome}")
        dataset.location = "US"
        if cliente.create_dataset(dataset, exists_ok=True).location != "US":
            raise ValueError(f"O dataset {nome} precisa estar em US.")
    for nome, arquivo in arquivos.items():
        carregar(cliente, nome, arquivo)


if __name__ == "__main__":
    main()
