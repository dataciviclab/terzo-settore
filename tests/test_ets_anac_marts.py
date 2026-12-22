"""Regressione: i mart ANAC a grano procedura non duplicano il valore per ETS."""

from pathlib import Path

import duckdb
import pytest

pytestmark = pytest.mark.regression

REPO = Path(__file__).resolve().parents[1]
SQL_DIR = REPO / "compose" / "ets_anac" / "sql"


@pytest.fixture()
def con() -> duckdb.DuckDBPyConnection:
    con = duckdb.connect(":memory:")
    con.execute(
        "CREATE TABLE clean_input(codice_fiscale VARCHAR, fonte VARCHAR, anno INTEGER, "
        "importo DOUBLE, stazione_appaltante VARCHAR, appalto_riservato VARCHAR, "
        "flag_pnrr BOOLEAN, n_part BIGINT, appalto_multiplo BOOLEAN, multi_lotto BOOLEAN, "
        "procedura_id VARCHAR)"
    )
    con.execute(
        "INSERT INTO clean_input VALUES "
        "('CF1', 'anac_aggiudicazione', 2024, 1000.0, 'COMUNE X', '', FALSE, 2, TRUE, FALSE, 'G1'), "
        "('CF2', 'anac_aggiudicazione', 2024, 1000.0, 'COMUNE X', '', FALSE, 2, TRUE, FALSE, 'G1'), "
        "('CF1', 'anac_aggiudicazione', 2024, 500.0, 'COMUNE X', 'ART. 112', TRUE, 1, FALSE, FALSE, 'G2')"
    )
    yield con
    con.close()


def test_procedure_non_duplica_importo(con: duckdb.DuckDBPyConnection) -> None:
    sql = (SQL_DIR / "mart_procedure.sql").read_text(encoding="utf-8")
    rows = con.execute(f"SELECT procedura_id, importo_procedura_eur, n_ets FROM ({sql}) ORDER BY 2 DESC, 1").fetchall()
    assert len(rows) == 2
    proc_multi = [r for r in rows if r[2] == 2]
    assert len(proc_multi) == 1
    assert proc_multi[0][1] == 1000.0


def test_serie_e_stazioni_sommano_procedure_distinte(con: duckdb.DuckDBPyConnection) -> None:
    serie = con.execute(f"SELECT * FROM ({(SQL_DIR / 'mart_serie.sql').read_text(encoding='utf-8')})").fetchall()
    assert len(serie) == 1
    assert serie[0][1] == 2  # n_procedure
    assert serie[0][2] == 2  # n_ets
    assert serie[0][3] == 1500.0  # importo procedure, non 2500

    stazioni = con.execute(f"SELECT * FROM ({(SQL_DIR / 'mart_stazioni.sql').read_text(encoding='utf-8')})").fetchall()
    assert stazioni == [("COMUNE X", 2, 2, 1500.0, 100.0)]


def test_serie_usa_anno_procedura_per_procedure_multianno() -> None:
    con = duckdb.connect(":memory:")
    con.execute(
        "CREATE TABLE clean_input(codice_fiscale VARCHAR, fonte VARCHAR, anno INTEGER, "
        "importo DOUBLE, stazione_appaltante VARCHAR, appalto_riservato VARCHAR, "
        "flag_pnrr BOOLEAN, n_part BIGINT, appalto_multiplo BOOLEAN, multi_lotto BOOLEAN, "
        "procedura_id VARCHAR)"
    )
    con.execute(
        "INSERT INTO clean_input VALUES "
        "('CF1', 'anac_aggiudicazione', 2023, 1000.0, 'X', '', FALSE, 2, TRUE, FALSE, 'P1'), "
        "('CF2', 'anac_aggiudicazione', 2023, 1000.0, 'X', '', FALSE, 2, TRUE, FALSE, 'P1'), "
        "('CF2', 'anac_aggiudicazione', 2024, 1000.0, 'X', '', FALSE, 2, TRUE, FALSE, 'P1'), "
        "('CF3', 'anac_aggiudicazione', 2023, 500.0, 'X', '', FALSE, 1, FALSE, FALSE, 'P2')"
    )
    rows = con.execute(
        f"SELECT anno, n_procedure, n_ets FROM ({(SQL_DIR / 'mart_serie.sql').read_text(encoding='utf-8')}) "
        "ORDER BY anno"
    ).fetchall()
    # P1 è multi-anno e viene assegnata al 2024 (MAX anno): nel 2023 resta solo P2.
    assert rows == [(2023, 1, 1), (2024, 1, 2)]
    con.close()
