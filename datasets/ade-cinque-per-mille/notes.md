# Note tecniche — ade-cinque-per-mille

## Raw
- Script: `scripts/download_5x1000.py`
- Scarica 7 parti CSV per anno e le concatena
- Le parti sono divise per iniziale/categoria dell'ente
- Usa URL guest di Liferay (pattern: .../documents/d/guest/5x1000-af{year}...)
- `ignore_errors: true` per gestire righe di nota legale nei CSV originali

## Clean
- 19 colonne, 90.611 righe (2024)
- I flag categoria (ETS, ASD, ricerca, ecc.) sono booleani
- Gli importi usano formato italiano (. migliaia, , decimali) convertiti via REPLACE
- `read_mode: strict` per evitare sniffing automatico di DuckDB

## Mart

| Mart | Grano | Note |
|---|---|---|
| `ade_cinque_per_mille` | anno × regione | mappa per regione; 20-21 righe/anno (Trentino diviso in 2022-2024, unito nel 2025) |
| `five_per_mille_trend` | anno | 1 riga per partizione anno; è una **serie** (nome storico `trend` non rinominato) |
| `five_per_mille_per_provincia` | anno × regione × sigla_provincia × comune | nonostante il nome, il `GROUP BY` include `comune`: il grano reale è il comune |
| `five_per_mille_top_enti` | anno × codice_fiscale | top 100 enti per anno |
| `five_per_mille_per_categoria` | anno × categoria | flag non mutuamente esclusivi: la somma delle categorie non è il totale enti |

Caveat noti per i consumer (da verificare prima di usare la mappa):
- la fonte contiene righe anomale (`regione` = `IN SIGLA: ...` o
  `CULTURA, MEMORIA, TERRITORIO`, importo nullo) che entrano nel mart con
  `importo_totale_erogabile` NULL;
- i nomi delle regioni non sono stabili tra anni (Trentino diviso in
  `TRENTINO ALTO ADIGE (BOLZANO)/(TRENTO)` e unito in
  `TRENTINO-ALTO ADIGE/SUEDTIROL`): una serie o mappa per `regione` va
  normalizzata a valle o il dato va corretto in SQL (follow-up).

## Da fare
- [ ] Aggiungere anni 2022 e 2023 (URL guest da trovare)
- [ ] Verificare se il 2025 esiste in CSV
- [ ] Normalizzare `regione` (nomi Trentino, righe anomale) nel clean/mart
