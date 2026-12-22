"""Regressione: mart di ets_unified usano i nomi fonte giusti e normalizzano il geo.

Bug protetti:
- il fatto long usa ``fonte='partecipazione'`` e ``fonte='subappalto'``; i mart
  cercavano ``anac_partecipazione``/``anac_subappalto`` e restituivano sempre 0;
- il join geo deve trovare ``Forli'`` (RUNTS) contro ``Forlì`` (comuni_master).
"""

from pathlib import Path

import duckdb
import pytest

pytestmark = pytest.mark.regression

REPO = Path(__file__).resolve().parents[1]
MART_ETS = REPO / "compose" / "ets_unified" / "sql" / "mart_ets.sql"
MART_COMUNI = REPO / "compose" / "ets_unified" / "sql" / "mart_comuni.sql"
MART_CAPACITA = REPO / "compose" / "ets_unified" / "sql" / "mart_capacita.sql"
MART_TERRITORIO = REPO / "compose" / "ets_unified" / "sql" / "mart_territorio.sql"


def _render(path: Path) -> str:
    sql = path.read_text(encoding="utf-8")
    replacements = {
        "'{support.runts.clean}'": "runts",
        "'{support.comuni_master.path}'": "comuni_master",
        "'{support.ets_opencoesione.mart.ets_coesione}'": "coesione",
    }
    for old, new in replacements.items():
        sql = sql.replace(old, new)
    assert "{support." not in sql, "placeholder support non sostituito nel test"
    return sql


@pytest.fixture()
def con() -> duckdb.DuckDBPyConnection:
    con = duckdb.connect(":memory:")
    con.execute(
        "CREATE TABLE runts(codice_fiscale VARCHAR, denominazione VARCHAR, sezione VARCHAR, "
        "comune VARCHAR, provincia VARCHAR, data_iscrizione TIMESTAMP)"
    )
    con.execute(
        "CREATE TABLE comuni_master(codice_istat VARCHAR, denominazione VARCHAR, "
        "sigla_provincia VARCHAR, provincia VARCHAR, regione VARCHAR)"
    )
    con.execute(
        "CREATE TABLE coesione(codice_fiscale VARCHAR, ha_progetti_coesione BOOLEAN, "
        "n_progetti_coesione BIGINT, n_temi_coesione BIGINT, max_progetto_coesione DOUBLE, "
        "temi_coesione VARCHAR, fascia_coesione VARCHAR)"
    )
    con.execute("CREATE TABLE clean_input(cf VARCHAR, fonte VARCHAR, anno INTEGER, importo DOUBLE)")
    con.execute(
        "INSERT INTO runts VALUES "
        "('CF1', 'Ente Uno', 'ASSOCIAZIONI DI PROMOZIONE SOCIALE', 'Forli''', 'FC', "
        "TIMESTAMP '2022-01-01 00:00:00')"
    )
    con.execute(
        "INSERT INTO comuni_master VALUES "
        "('040012', 'Forlì', 'FC', 'Forlì-Cesena', 'Emilia-Romagna')"
    )
    con.execute(
        "INSERT INTO coesione VALUES ('CF1', TRUE, 1, 1, 1000.0, 'Tema', 'basso')"
    )
    con.execute(
        "INSERT INTO clean_input VALUES "
        "('CF1', 'partecipazione', 2026, 5.0), "
        "('CF1', 'subappalto', 2024, 0.0), "
        "('CF1', '5x1000', 2025, 100.0)"
    )
    yield con
    con.close()


def test_mart_ets_partecipazione_subappalto_e_geo(con: duckdb.DuckDBPyConnection) -> None:
    row = con.execute(
        f"SELECT codice_istat, provincia, regione, ha_partecipato_gare, gare_partecipate, "
        f"subappalti, ha_5x1000, importo_5x1000_2025, capacita_progettuale "
        f"FROM ({_render(MART_ETS)})"
    ).fetchone()
    assert row == (
        "040012",
        "FC",
        "Emilia-Romagna",
        True,
        5.0,
        1,
        True,
        100.0,
        "media",
    )


def test_mart_comuni_capacita_coerente(con: duckdb.DuckDBPyConnection) -> None:
    row = con.execute(
        f"SELECT ets_tot, ets_matchabili, capacita_alta, con_coesione, ets_sconosciuti "
        f"FROM ({_render(MART_COMUNI)})"
    ).fetchone()
    assert row == (1, 1, 0, 1, 0)


def test_mart_capacita_e_territorio(con: duckdb.DuckDBPyConnection) -> None:
    cap = con.execute(
        f"SELECT capacita_progettuale, ets_tot, con_5x1000, con_coesione "
        f"FROM ({_render(MART_CAPACITA)})"
    ).fetchone()
    assert cap == ("media", 1, 1, 1)

    terr = con.execute(
        f"SELECT livello, regione, provincia, ets_tot, con_5x1000, con_coesione "
        f"FROM ({_render(MART_TERRITORIO)}) ORDER BY livello"
    ).fetchall()
    assert terr == [
        ("provincia", "Emilia-Romagna", "FC", 1, 1, 1),
        ("regione", "Emilia-Romagna", None, 1, 1, 1),
    ]


def test_mart_ets_non_duplica_comuni_omonimi() -> None:
    con = duckdb.connect(":memory:")
    con.execute(
        "CREATE TABLE runts(codice_fiscale VARCHAR, denominazione VARCHAR, sezione VARCHAR, "
        "comune VARCHAR, provincia VARCHAR, data_iscrizione TIMESTAMP)"
    )
    con.execute(
        "CREATE TABLE comuni_master(codice_istat VARCHAR, denominazione VARCHAR, "
        "sigla_provincia VARCHAR, provincia VARCHAR, regione VARCHAR)"
    )
    con.execute(
        "CREATE TABLE coesione(codice_fiscale VARCHAR, ha_progetti_coesione BOOLEAN, "
        "n_progetti_coesione BIGINT, n_temi_coesione BIGINT, max_progetto_coesione DOUBLE, "
        "temi_coesione VARCHAR, fascia_coesione VARCHAR)"
    )
    con.execute("CREATE TABLE clean_input(cf VARCHAR, fonte VARCHAR, anno INTEGER, importo DOUBLE)")
    con.execute(
        "INSERT INTO runts VALUES "
        "('CF_TO', 'Ente TO', 'ASSOCIAZIONI DI PROMOZIONE SOCIALE', 'SAMONE', 'TO', TIMESTAMP '2022-01-01 00:00:00'), "
        "('CF_TN', 'Ente TN', 'ASSOCIAZIONI DI PROMOZIONE SOCIALE', 'SAMONE', 'TN', TIMESTAMP '2022-01-01 00:00:00')"
    )
    con.execute(
        "INSERT INTO comuni_master VALUES "
        "('001', 'Samone', 'TO', 'Torino', 'Piemonte'), "
        "('002', 'Samone', 'TN', 'Trento', 'Trentino-Alto Adige/Südtirol')"
    )
    rows = con.execute(
        f"SELECT codice_fiscale, provincia, regione, codice_istat "
        f"FROM ({_render(MART_ETS)}) ORDER BY codice_fiscale"
    ).fetchall()
    assert rows == [
        ("CF_TN", "TN", "Trentino-Alto Adige/Südtirol", "002"),
        ("CF_TO", "TO", "Piemonte", "001"),
    ]
    con.close()
