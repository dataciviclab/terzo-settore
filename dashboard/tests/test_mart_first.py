"""Policy MART-first della dashboard.

Il clean resta solo per le schede record-level (Scheda ETS) e per la pagina SQL
condivisa; i loader aggregate devono leggere dai MART.
"""

from __future__ import annotations

import ast
from pathlib import Path

import pytest

DASHBOARD = Path(__file__).resolve().parent.parent

RECORD_LEVEL = {
    "scheda_ente_rna",
    "scheda_ente_pnrr",
    "scheda_ente_fts",
    "scheda_ente_mef",
}


@pytest.mark.policy
def test_query_clean_solo_nelle_schede_record_level() -> None:
    tree = ast.parse((DASHBOARD / "sources.py").read_text(encoding="utf-8"))
    funzioni_clean = set()
    for node in tree.body:
        if not isinstance(node, ast.FunctionDef):
            continue
        for sub in ast.walk(node):
            if (
                isinstance(sub, ast.Call)
                and isinstance(sub.func, ast.Name)
                and sub.func.id == "query"
            ):
                funzioni_clean.add(node.name)
    assert funzioni_clean == RECORD_LEVEL


@pytest.mark.policy
def test_pagine_senza_query_diretta() -> None:
    for page in sorted((DASHBOARD / "pages").glob("*.py")):
        if page.name == "11_SQL.py":
            continue
        text = page.read_text(encoding="utf-8")
        assert "render_sql_query" not in text, page.name
