"""Regressione: la clean ISTAT esclude gli aggregati ITALIA e Trentino-Alto Adige.

Il raw contiene sia la riga nazionale ITALIA sia l'aggregato Trentino-Alto
Adige insieme alle due province autonome Bolzano/Bozen e Trento: senza filtro
le regioni sommano 380.103 istituzioni invece di 368.367.
"""

from pathlib import Path

import duckdb
import pytest

pytestmark = pytest.mark.regression

REPO = Path(__file__).resolve().parents[1]
DATASET = REPO / "datasets" / "istat_non_profit_2023"
SQL_PATH = DATASET / "sql" / "clean.sql"
CSV_PATH = DATASET / "data" / "istat_non_profit_2023.csv"


def test_clean_esclude_aggregati_e_quadra():
    con = duckdb.connect(":memory:")
    con.execute(
        f"CREATE TABLE raw_input AS SELECT * FROM read_csv_auto('{CSV_PATH.as_posix()}')"
    )
    sql = SQL_PATH.read_text(encoding="utf-8")
    con.execute(f"CREATE VIEW clean AS {sql}")

    n = con.execute("SELECT count(*) FROM clean").fetchone()[0]
    assert n == 485
    assert con.execute(
        "SELECT count(*) FROM clean WHERE regione IN ('ITALIA', 'Trentino-Alto Adige / Südtirol')"
    ).fetchone()[0] == 0
    for tipo in ("provincia", "forma_giuridica", "settore"):
        totale = con.execute(
            "SELECT sum(istituzioni) FROM clean WHERE "
            + ("livello = 'provincia'" if tipo == "provincia" else f"livello = 'regione' AND categoria_tipo = '{tipo}'")
        ).fetchone()[0]
        assert totale == 368_367
    con.close()
