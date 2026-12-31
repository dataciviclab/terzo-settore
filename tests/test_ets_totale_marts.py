"""Contratti dei mart all-time di RNA e FTS.

I conteggi beneficiari dei mart all-time sono DISTINCT sull'intero storico, non
la somma dei distinti per anno (che sovrastima chi compare in più anni).
"""

from __future__ import annotations

from pathlib import Path

import duckdb
import pytest

REPO = Path(__file__).resolve().parents[1]
RNA = REPO / "compose" / "ets_rna" / "sql"
FTS = REPO / "compose" / "ets_fts" / "sql"

pytestmark = pytest.mark.contract


def _run_sql(sql_path: Path, rows: list[tuple]) -> list[tuple]:
    con = duckdb.connect(":memory:")
    con.execute(
        "CREATE TABLE clean_input(codice_fiscale VARCHAR, fonte VARCHAR, anno INTEGER, "
        "importo DOUBLE, soggetto_concedente VARCHAR, procedimento VARCHAR, nome_programma VARCHAR)"
    )
    placeholders = ", ".join(["?"] * 7)
    con.executemany(f"INSERT INTO clean_input VALUES ({placeholders})", rows)
    out = con.execute(sql_path.read_text(encoding="utf-8")).fetchall()
    con.close()
    return out


def test_rna_concedenti_totale_distinct_su_tutti_gli_anni() -> None:
    rows = [
        ("CF1", "aiuto_stato", 2024, 100.0, "Ente A", "De Minimis", None),
        ("CF1", "aiuto_stato", 2025, 50.0, "Ente A", "De Minimis", None),
        ("CF2", "aiuto_stato", 2024, 20.0, "Ente A", "Notifica", None),
        ("CF3", "aiuto_stato", 2024, 999.0, None, "De Minimis", None),
        ("CF4", "aiuto_stato", 2024, 999.0, "", "De Minimis", None),
    ]
    out = _run_sql(RNA / "mart_concedenti_totale.sql", rows)
    assert out == [("Ente A", 2, 3, 170.0)]


def test_rna_procedimenti_totale_distinct_su_tutti_gli_anni() -> None:
    rows = [
        ("CF1", "aiuto_stato", 2024, 100.0, "Ente A", "De Minimis", None),
        ("CF1", "aiuto_stato", 2025, 50.0, "Ente A", "De Minimis", None),
        ("CF2", "aiuto_stato", 2024, 20.0, "Ente B", "De Minimis", None),
        ("CF1", "aiuto_stato", 2024, 5.0, "Ente C", None, None),
    ]
    out = _run_sql(RNA / "mart_procedimenti_totale.sql", rows)
    assert out == [
        ("De Minimis", 2, 3, 170.0),
        ("Non specificato", 1, 1, 5.0),
    ]


def test_fts_programma_totale_distinct_su_tutti_gli_anni() -> None:
    rows = [
        ("CF1", "grant_ue", 2024, 10.0, None, None, "Horizon"),
        ("CF2", "grant_ue", 2024, 5.0, None, None, "Horizon"),
        ("CF1", "grant_ue", 2025, 7.0, None, None, "Horizon"),
        ("CF3", "grant_ue", 2024, 99.0, None, None, None),
        ("CF4", "grant_ue", 2024, 99.0, None, None, ""),
    ]
    out = _run_sql(FTS / "mart_programma_totale.sql", rows)
    assert out == [("Horizon", 2, 3, 22.0)]
