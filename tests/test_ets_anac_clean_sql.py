"""Regressione: la clean di ets_anac usa la chiave ufficiale (cig, id_aggiudicazione).

Il solo ``id_aggiudicazione`` non e' univoco: il sentinel ``-1`` ricorre su
centinaia di migliaia di righe e trasforma il join in un prodotto cartesiano,
attribuendo importi al CIG sbagliato. Il test costruisce due aggiudicazioni
con lo stesso ``id_aggiudicazione = -1`` ma CIG diversi e verifica che l'importo
dell'ETS resti quello del suo CIG.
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
    con.execute(
        "INSERT INTO aggiudicatari VALUES "
        "('CIG_MIO', -1, '11111111111', 'Aggiudicatario', 'ETS di prova', 'IMPRESA')"
    )
    con.execute(
        "INSERT INTO aggiudicazioni VALUES "
        "('CIG_MIO', -1, 10.0, DATE '2024-01-01'), "
        "('CIG_ALTRO', -1, 999.0, DATE '2024-01-01')"
    )
    yield con
    con.close()


def test_importo_non_attribuito_a_cig_diverso(con: duckdb.DuckDBPyConnection) -> None:
    # Con il grano per procedura l'importo aggregato viene dal bando (`importo`),
    # che qui manca: la verifica della chiave si fa sulla colonna di audit, che
    # conserva l'importo dell'evento.
    rows = con.execute(
        f"SELECT importo_aggiudicazione FROM ({_render_sql()}) WHERE fonte = 'anac_aggiudicazione'"
    ).fetchall()

    assert rows == [(10.0,)], (
        "il join deve usare (cig, id_aggiudicazione): con il solo id il sentinel -1 "
        f"accoppia CIG_ALTRO e l'importo diventa 999 (righe: {rows})"
    )
