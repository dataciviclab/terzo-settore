# ade-cinque-per-mille

Dataset del 5x1000 dell'Agenzia delle Entrate: elenco enti beneficiari con
importi erogabili, per anno.

## Dati

- **Fonte**: Agenzia delle Entrate — 6-7 file CSV per anno (partizioni)
- **Copertura**: 2022–2025 (4 anni)
- **Record (run 2026-12-22, dopo dedupe)**: 71.520 (2022), 80.601 (2023),
  90.615 (2024), 95.980 (2025) — 338.716 totali
- **Importo totale 2025**: ~602 M€ (somma `importo_totale_erogabile`)
- **Colonne clean**: 19 (anno, progressivo, codice fiscale, denominazione,
  regione, provincia, comune, 7 flag categoria, numero scelte, 4 importi)
- **Licenza**: CC-BY 4.0

Caveat su importi nulli, regioni anomale e nomi Trentino in `notes.md`.

## Join possibili

- `codice_fiscale` → RUNTS, anagrafe enti terzo settore
- `regione` → ISTAT demografia, ISTAT PIL territoriale (normalizzare i nomi)
- SIOPE entrate regionali
