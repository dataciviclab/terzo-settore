"""Regressione: importi e grano di ets_anac.

Tre casi reali, presi dal clean ANAC:

- ``9917529BD3``: `importo_aggiudicazione` 23,02 mld contro `importo_lotto`
  23,11 mln (separatore appiattito). Deve valere il valore della **procedura**,
  non l'importo di aggiudicazione corrotto.
- due CIG della **stessa** `numero_gara`: l'importo della gara va contato una
  volta, non due.
- un CIG del 2026, prima fuori dal vecchio perimetro (2017-2025): con il
  support 2017-2026 il bando si trova.

Il test usa la chiave ufficiale ``(cig, id_aggiudicazione)`` (regressione del
sentinel -1) e verifica che il flag degli importi non riscriva il valore della
fonte.
"""

from pathlib import Path

import duckdb
import pytest

pytestmark = pytest.mark.regression

SQL_PATH = Path(__file__).resolve().parents[1] / "compose" / "ets_anac" / "sql" / "clean.sql"


def _render_sql() -> str:
    sql = SQL_PATH.read_text(encoding="utf-8")
    replacements = {
        "read_parquet('{support.runts.clean}')": "runts",
        "read_parquet({support.anac_bandi_gara.clean}, union_by_name=true)": "bandi_gara",
        "read_parquet('{support.anac_aggiudicatari.path}')": "aggiudicatari",
        "read_parquet('{support.anac_aggiudicazioni.mart.mart_dettaglio}')": "aggiudicazioni",
        "'{support.anac_partecipanti.path}'": "partecipanti",
        "'{support.anac_subappalti.path}'": "subappalti",
    }
    for old, new in replacements.items():
        assert old in sql, f"placeholder cambiato: {old}"
        sql = sql.replace(old, new)
    return sql


@pytest.fixture()
def con() -> duckdb.DuckDBPyConnection:
    con = duckdb.connect(":memory:")
    con.execute("CREATE TABLE runts(codice_fiscale VARCHAR)")
    con.execute(
        "CREATE TABLE bandi_gara(cig VARCHAR, numero_gara VARCHAR, n_lotti_componenti INTEGER, "
        "importo_complessivo_gara DOUBLE, importo_lotto DOUBLE, flag_importo_sospetto BOOLEAN, "
        "oggetto_lotto VARCHAR, denominazione_amministrazione_appaltante VARCHAR, "
        "TIPO_APPALTO_RISERVATO VARCHAR, flag_pnrr BOOLEAN, descrizione_cpv VARCHAR, settore VARCHAR)"
    )
    con.execute(
        "CREATE TABLE aggiudicatari(cig VARCHAR, id_aggiudicazione BIGINT, codice_fiscale VARCHAR, "
        "ruolo VARCHAR, denominazione VARCHAR, tipo_soggetto VARCHAR)"
    )
    con.execute(
        "CREATE TABLE aggiudicazioni(cig VARCHAR, id_aggiudicazione BIGINT, "
        "importo_aggiudicazione DOUBLE, data_aggiudicazione_definitiva DATE)"
    )
    con.execute("CREATE TABLE partecipanti(cig VARCHAR, codice_fiscale VARCHAR, tipo_soggetto VARCHAR)")
    con.execute("CREATE TABLE subappalti(cf_subappaltante VARCHAR, data_autorizzazione DATE)")

    con.execute("INSERT INTO runts VALUES ('11111111111')")

    # 9917529BD3: bando coerente (23,11 mln), aggiudicazione corrotta (23,02 mld)
    con.execute(
        "INSERT INTO bandi_gara VALUES "
        "('9917529BD3', 'GARA1', 1, 23112010.0, 23112010.0, FALSE, 'Lavori', 'Comune X', "
        "'', FALSE, 'CPV', 'Lavori')"
    )
    # una gara con due CIG: stesso numero_gara e stesso importo di gara
    con.execute(
        "INSERT INTO bandi_gara VALUES "
        "('CIG_A', 'GARA2', 2, 1000000.0, 500000.0, FALSE, 'Lavori A', 'Comune Y', "
        "'', FALSE, 'CPV', 'Lavori'), "
        "('CIG_B', 'GARA2', 2, 1000000.0, 500000.0, FALSE, 'Lavori B', 'Comune Y', "
        "'', FALSE, 'CPV', 'Lavori')"
    )
    # bando 2026, prima fuori dal vecchio perimetro (2017-2025)
    con.execute(
        "INSERT INTO bandi_gara VALUES "
        "('CIG_2026', 'GARA3', 1, 1106400.0, 1106400.0, FALSE, 'Lavori 2026', 'Comune Z', "
        "'', FALSE, 'CPV', 'Lavori')"
    )
    # bando 2016: fuori dal perimetro 2017-2026, deve essere escluso
    con.execute(
        "INSERT INTO bandi_gara VALUES "
        "('CIG_2016', 'GARA4', 1, 2200000.0, 2200000.0, FALSE, 'Lavori 2016', 'Comune W', "
        "'', FALSE, 'CPV', 'Lavori')"
    )

    con.execute(
        "INSERT INTO aggiudicatari VALUES "
        "('9917529BD3', 1, '11111111111', 'Aggiudicatario', 'ETS', 'IMPRESA'), "
        "('CIG_A', 2, '11111111111', 'Aggiudicatario', 'ETS', 'IMPRESA'), "
        "('CIG_B', 3, '11111111111', 'Aggiudicatario', 'ETS', 'IMPRESA'), "
        "('CIG_A', 2, '22222222222', 'Aggiudicatario', 'Altro', 'IMPRESA'), "
        "('CIG_2026', 4, '11111111111', 'Aggiudicatario', 'ETS', 'IMPRESA'), "
        "('CIG_2016', 5, '11111111111', 'Aggiudicatario', 'ETS', 'IMPRESA')"
    )
    con.execute(
        "INSERT INTO aggiudicazioni VALUES "
        "('9917529BD3', 1, 23021700000.0, DATE '2023-05-10'), "
        "('CIG_A', 2, 500000.0, DATE '2024-03-01'), "
        "('CIG_B', 3, 500000.0, DATE '2024-03-01'), "
        "('CIG_2026', 4, 1106403.0, DATE '2026-04-01'), "
        "('CIG_2016', 5, 2200000.0, DATE '2016-04-01')"
    )
    yield con
    con.close()


def _righe(con: duckdb.DuckDBPyConnection) -> list[tuple]:
    return con.execute(
        f"SELECT procedura_id, importo, n_cig_vinti, n_part, appalto_multiplo, multi_lotto "
        f"FROM ({_render_sql()}) WHERE fonte = 'anac_aggiudicazione' ORDER BY procedura_id"
    ).fetchall()


def test_importo_procedura_non_importo_aggiudicazione(con: duckdb.DuckDBPyConnection) -> None:
    righe = _righe(con)
    gara1 = next(r for r in righe if r[0] == "GARA1")

    assert gara1[1] == pytest.approx(23_112_010.0), (
        "deve valere la procedura (23,11 mln), non l'importo di aggiudicazione "
        "corrotto (23,02 mld)"
    )


def test_gara_multi_cig_contata_una_volta(con: duckdb.DuckDBPyConnection) -> None:
    righe = _righe(con)
    gara2 = [r for r in righe if r[0] == "GARA2"]

    assert len(gara2) == 1, "i due CIG della stessa gara sono una sola attribuzione"
    assert gara2[0][1] == pytest.approx(1_000_000.0), "l'importo di gara si conta una volta"
    assert gara2[0][2] == 2, "n_cig_vinti dice quanti CIG della procedura"
    assert gara2[0][5] is True, "procedura multi-lotto/multi-CIG: importo = upper bound"


def test_cig_2026_nel_perimetro(con: duckdb.DuckDBPyConnection) -> None:
    righe = _righe(con)
    gara3 = next(r for r in righe if r[0] == "GARA3")

    assert gara3[1] == pytest.approx(1_106_400.0)


def test_evento_pre_2017_escluso(con: duckdb.DuckDBPyConnection) -> None:
    assert all(r[0] != "GARA4" for r in _righe(con))


def test_divisore_conta_tutti_i_vincitori(con: duckdb.DuckDBPyConnection) -> None:
    righe = _righe(con)
    gara2 = next(r for r in righe if r[0] == "GARA2")

    # due vincitori reali sull'evento CIG_A: non solo l'ETS
    assert gara2[3] == 2
    assert gara2[4] is True


def test_importo_corrotto_escluso_ma_non_riscritto(con: duckdb.DuckDBPyConnection) -> None:
    valore = con.execute(
        f"SELECT importo_aggiudicazione FROM ({_render_sql()}) "
        "WHERE fonte = 'anac_aggiudicazione' AND procedura_id = 'GARA1'"
    ).fetchone()[0]

    assert valore is None, "l'importo ≥ 1 mld resta fuori dalle misure, ma il valore della fonte non si tocca"
