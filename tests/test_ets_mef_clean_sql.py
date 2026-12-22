"""Regressione: ets_mef non trasforma il canone mancante in zero.

La fonte MEF ha metà delle detenzioni con `canone_annuale` NULL; il clean deve
conservarle NULL (non 0) e il mart sommarle ignorandole.
"""

from pathlib import Path

import duckdb
import pytest

pytestmark = pytest.mark.regression

REPO = Path(__file__).resolve().parents[1]
SQL_PATH = REPO / "compose" / "ets_mef" / "sql" / "clean.sql"


def test_canone_null_preservato():
    sql = SQL_PATH.read_text(encoding="utf-8")
    sql = sql.replace("read_parquet('{support.runts.clean}')", "runts")
    sql = sql.replace("'{support.mef_patrimonio_detenzioni.path}'", "mef")

    con = duckdb.connect(":memory:")
    con.execute("CREATE TABLE runts(codice_fiscale VARCHAR)")
    con.execute("INSERT INTO runts VALUES ('CF1')")
    con.execute(
        "CREATE TABLE mef(soggetto_ricevente_cf VARCHAR, anno INTEGER, "
        "canone_annuale DOUBLE, tipologia_bene VARCHAR)"
    )
    con.execute(
        "INSERT INTO mef VALUES ('[CF1]', 2023, NULL, 'Abitazione'), "
        "('[CF1]', 2023, 0.0, 'Abitazione'), ('[CF1]', 2023, 1200.0, 'Ufficio')"
    )
    rows = con.execute(
        f"SELECT count(*), count(importo), count(*) FILTER (WHERE importo = 0), sum(importo) "
        f"FROM ({sql})"
    ).fetchone()
    assert rows == (3, 2, 1, 1200.0)
    con.close()
