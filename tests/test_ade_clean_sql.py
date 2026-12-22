"""Regressione: la clean ADE deduplica le righe identiche e normalizza le regioni anomale.

Il caso reale (snapshot 2022) ha due gruppi di righe identiche in tutte le
colonne tranne ``progressivo``; senza dedupe lo stesso ente/importo viene
contato due volte. Il test crea un raw minimale con due righe identiche e una
riga con etichetta regione non geografica e verifica:
- una sola riga per gruppo (resta il progressivo minore);
- la regione anomala diventa NULL;
- lo schema di output resta quello atteso.
"""

from pathlib import Path

import duckdb
import pytest

pytestmark = pytest.mark.regression

REPO = Path(__file__).resolve().parents[1]
SQL_PATH = REPO / "datasets" / "ade-cinque-per-mille" / "sql" / "clean.sql"

EXPECTED_COLUMNS = [
    "anno",
    "progressivo",
    "codice_fiscale",
    "denominazione",
    "regione",
    "sigla_provincia",
    "comune",
    "flag_ets_onlus",
    "flag_asd",
    "flag_ricerca_scientifica",
    "flag_ricerca_sanitaria",
    "flag_comune",
    "flag_beni_culturali",
    "flag_area_protetta",
    "numero_scelte",
    "importo_scelte_espresse",
    "importo_scelte_generiche",
    "importo_ripartizione",
    "importo_totale_erogabile",
]


def _load_macros(con: duckdb.DuckDBPyConnection) -> None:
    import toolkit

    macros = Path(toolkit.__file__).resolve().parent / "sql" / "macros.sql"
    con.execute(macros.read_text(encoding="utf-8"))


@pytest.fixture()
def rendered_sql() -> str:
    sql = SQL_PATH.read_text(encoding="utf-8").replace("{year}", "2022")
    return sql.replace("read_parquet('{support.comuni_master.path}')", "comuni_master")


def test_dedup_e_regione_anomala(rendered_sql: str) -> None:
    con = duckdb.connect(":memory:")
    _load_macros(con)
    con.execute(
        "CREATE TABLE comuni_master(sigla_provincia VARCHAR, regione VARCHAR)"
    )
    con.execute(
        "INSERT INTO comuni_master VALUES ('LI','Toscana'), ('RM','Lazio'), ('MI','Lombardia')"
    )
    con.execute(
        """
        CREATE TABLE raw_input(
            "Prog" VARCHAR, "Codice fiscale" VARCHAR, "Denominazione" VARCHAR,
            "Regione" VARCHAR, "PR" VARCHAR, "Comune" VARCHAR, "ETS" VARCHAR,
            "ASD" VARCHAR, "Ricerca scientifica" VARCHAR, "Ricerca sanitaria" VARCHAR,
            "Comuni" VARCHAR, "Beni culturali e paesaggistici" VARCHAR,
            "Enti Gestori aree protette" VARCHAR, "Numero scelte" VARCHAR,
            "Importo delle scelte espresse" VARCHAR,
            "Importo proporzionale per le scelte generiche" VARCHAR,
            "Importo proporzionale per ripartizione importi inferiori a 100 euro" VARCHAR,
            "Importo totale erogabile" VARCHAR
        )
        """
    )
    con.execute(
        """
        INSERT INTO raw_input VALUES
        ('1','92061950496','A','TOSCANA','LI','CECINA','X','','','','','','','11','209,14','16,79','0,23','226,16'),
        ('2','92061950496','A','TOSCANA','LI','CECINA','X','','','','','','','11','209,14','16,79','0,23','226,16'),
        ('3','111','B','IN SIGLA: ARCOBALENO MULTISERVICE S.C.','RM','ROMA','','','','','','','','0','','','', '')
        """
    )
    con.execute(
        """
        INSERT INTO raw_input VALUES
        ('4','222','C','LOMBARDIA','MI','MILANO','','','','','','','','1','10,00','','','10,00')
        """
    )
    rows = con.execute(
        f"SELECT progressivo, regione FROM ({rendered_sql}) ORDER BY progressivo"
    ).fetchall()
    assert rows == [(1, "TOSCANA"), (3, "LAZIO"), (4, "LOMBARDIA")]
    cols = [d[0] for d in con.execute(f"SELECT * FROM ({rendered_sql}) LIMIT 0").description]
    assert cols == EXPECTED_COLUMNS
    con.close()
