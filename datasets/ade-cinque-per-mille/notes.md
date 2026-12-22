# Note tecniche — ade-cinque-per-mille

## Raw

- Script: `scripts/download_5x1000.py`, `purpose: split_parts_join`.
- Scarica le parti CSV per anno (6 parti nel 2022-2023, 7 nel 2024-2025) e le
  concatena in `raw_input.csv` (gitignorato, non versionato).
- Gli URL seguono pattern diversi per anno (guest/Liferay per il 2025, URL
  misti per il 2022); dettagli in `scripts/download_5x1000.py`.
- Il downloader riscrive le righe con `csv.writer` (`_csv_line`): campi con
  `;`, virgolette o a-capo vengono quotati. Prima alcune denominazioni con
  `;` non quotato producevano righe con 19 colonne, scartate in lettura.
- Il raw è leggibile in modalità strict (nessun `ignore_errors` in config).

## Clean

- Copertura effettiva: **2022-2025** (4 partizioni annuali).
- Conteggi run locale 2026-12-22 dopo dedupe: 2022 71.520, 2023 80.601,
  2024 90.615, 2025 95.980 (totale **338.716**).
- 19 colonne; flag categoria decodificati in booleani; importi italiani
  convertiti con `normalize_italian_number`; `read_mode: strict`.
- **Duplicati**: 2 gruppi di righe identiche in 2022 (stesso CF, stessi
  importi e flag, cambia solo `progressivo`: 55.080/55.081 e 27.540/27.541).
  `clean.sql` fa dedupe su tutte le colonne tranne `progressivo` e tiene il
  progressivo minore: raw 71.522 → clean 71.520.
- **Importi nulli**: 60.510 righe (17,9%) hanno `importo_totale_erogabile`
  NULL (2022 9.603, 2023 13.751, 2024 17.816, 2025 19.340). La fonte lascia
  vuoto il campo: non è zero. I NULL restano nel clean e i `SUM`/`AVG` li
  ignorano (i conteggi righe li includono).
- **Regione**: 323 righe del 2024 avevano `regione` NULL nella fonte: sono
  tutte nelle province marche `AN, AP, FM, MC, PU`. Ora `clean.sql` colma la
  regione mancante (o etichetta anomala) tramite `comuni_master` usando la sigla
  provincia; `MARCHE` viene ripristinata (mart 2024: 2.395 enti, 15,15 M€) e
  non restano regioni NULL (0 su tutti gli anni). Le
  etichette anomale viste in un vecchio snapshot (`CULTURA, MEMORIA,
  TERRITORIO`, `IN SIGLA: ARCOBALENO MULTISERVICE S.C.`) erano righe con `;`
  nella denominazione mal parsate: con il downloader corretto non compaiono
  più; il `CASE` difensivo in `clean.sql` le mappa comunque a NULL (poi
  risolte da provincia).
- **Nomi regione non stabili tra anni**: il Trentino è diviso in
  `TRENTINO ALTO ADIGE (BOLZANO)` / `TRENTINO ALTO ADIGE (TRENTO)` nel
  2022-2024 e unito in `TRENTINO-ALTO ADIGE/SUEDTIROL` nel 2025. Una serie o
  mappa per `regione` va normalizzata a valle (follow-up).
- Chiave clean dichiarata: `(anno, progressivo)`.

## Mart

| Mart | Grano | Note |
|---|---|---|
| `ade_cinque_per_mille` | anno × regione | tutte le regioni valorizzate nel run corrente (0 NULL); importi sommati ignorando i NULL |
| `five_per_mille_trend` | anno | serie con `var_enti_pct` / `var_importo_pct` (LAG, primo anno NULL); nome storico `trend`, non è un CAGR |
| `five_per_mille_per_provincia` | anno × regione × sigla_provincia × comune | nonostante il nome il grano reale è il comune |
| `five_per_mille_top_enti` | anno × codice_fiscale | top 100 per anno con `RANK()`; CF unici nell'anno dopo il dedupe |
| `five_per_mille_per_categoria` | anno × categoria | i flag non sono mutuamente esclusivi: la somma delle categorie non è il totale enti |

Caveat per i consumer:
- eventuali nuove righe senza provincia non vengono mappate e restano `regione` NULL (nel run corrente 0);
- non usare `regione` come chiave stabile tra anni senza normalizzare il
  Trentino;
- gli importi NULL non vanno riempiti con 0 quando si calcolano medie o
  copertura.

## Da fare

- [x] Aggiungere anni 2022 e 2023
- [x] Verificare 2025
- [x] Dedupe duplicati 2022 e normalizzazione etichette regione anomale
- [ ] Normalizzare i nomi regione Trentino (se serve una serie/mappa continua)
- [x] Mappare le righe con regione NULL quando la fonte espone provincia/comune (fatto via `comuni_master`; run corrente 0 NULL)
