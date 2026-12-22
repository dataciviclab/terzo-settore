# Note tecniche — ade-cinque-per-mille

## Raw

- Script: `scripts/download_5x1000.py`, `purpose: split_parts_join`.
- Scarica le parti CSV per anno (6 parti nel 2022-2023, 7 nel 2024-2025) e le
  concatena in `raw_input.csv` (gitignorato, non versionato).
- Gli URL seguono pattern diversi per anno (guest/Liferay per il 2025, URL
  misti per il 2022); dettagli in `scripts/download_5x1000.py`.
- `ignore_errors: true` per gestire righe di nota legale nei CSV originali.

## Clean

- Copertura effettiva: **2022-2025** (4 partizioni annuali).
- Conteggi ante-dedupe nello snapshot GCS 2026-12-02: 2022 71.521,
  2023 80.597, 2024 90.611, 2025 95.977 (totale 338.706).
- 19 colonne; flag categoria decodificati in booleani; importi italiani
  convertiti con `normalize_italian_number`; `read_mode: strict`.
- **Duplicati**: 2 gruppi di righe identiche in 2022 (stesso CF, stessi
  importi e flag, cambia solo `progressivo`: 55.080/55.081 e 27.540/27.541).
  `clean.sql` fa dedupe su tutte le colonne tranne `progressivo` e tiene il
  progressivo minore → righe attese 71.519 nel 2022, 338.704 in totale.
- **Importi nulli**: 60.510 righe (17,9%) hanno `importo_totale_erogabile`
  NULL (2022 9.603, 2023 13.751, 2024 17.816, 2025 19.340). La fonte lascia
  vuoto il campo: non è zero. I NULL restano nel clean e i `SUM`/`AVG` li
  ignorano (i conteggi righe li includono).
- **Regione**: 323 righe del 2024 hanno `regione` NULL (53 con importo NULL);
  altre 3 righe hanno etichette non geografiche (`CULTURA, MEMORIA,
  TERRITORIO` 1 riga nel 2022; `IN SIGLA: ARCOBALENO MULTISERVICE S.C.` 1 nel
  2022 e 1 nel 2025), normalizzate a NULL nel clean. Non viene inferita la
  regione da provincia/comune.
- **Nomi regione non stabili tra anni**: il Trentino è diviso in
  `TRENTINO ALTO ADIGE (BOLZANO)` / `TRENTINO ALTO ADIGE (TRENTO)` nel
  2022-2024 e unito in `TRENTINO-ALTO ADIGE/SUEDTIROL` nel 2025. Una serie o
  mappa per `regione` va normalizzata a valle (follow-up).
- Chiave clean dichiarata: `(anno, progressivo)`.

## Mart

| Mart | Grano | Note |
|---|---|---|
| `ade_cinque_per_mille` | anno × regione | include la riga con `regione` NULL; importi sommati ignorando i NULL |
| `five_per_mille_trend` | anno | serie con `var_enti_pct` / `var_importo_pct` (LAG, primo anno NULL); nome storico `trend`, non è un CAGR |
| `five_per_mille_per_provincia` | anno × regione × sigla_provincia × comune | nonostante il nome il grano reale è il comune |
| `five_per_mille_top_enti` | anno × codice_fiscale | top 100 per anno con `RANK()`; CF unici nell'anno dopo il dedupe |
| `five_per_mille_per_categoria` | anno × categoria | i flag non sono mutuamente esclusivi: la somma delle categorie non è il totale enti |

Caveat per i consumer:
- le mappe per regione devono escludere `regione IS NULL` o gestirla a parte;
- non usare `regione` come chiave stabile tra anni senza normalizzare il
  Trentino;
- gli importi NULL non vanno riempiti con 0 quando si calcolano medie o
  copertura.

## Da fare

- [x] Aggiungere anni 2022 e 2023
- [x] Verificare 2025
- [x] Dedupe duplicati 2022 e normalizzazione etichette regione anomale
- [ ] Normalizzare i nomi regione Trentino (se serve una serie/mappa continua)
- [ ] Mappare le righe con regione NULL quando la fonte espone provincia/comune
