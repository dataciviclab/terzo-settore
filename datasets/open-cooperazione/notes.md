# Note tecniche — open-cooperazione

## Raw

- Script: `scripts/fetch_open_cooperazione.py` (`purpose: web_flow`).
- Download ASP.NET: GET `Scarica-Dati.aspx` → POST `__EVENTTARGET=_pulsante_scarica_dati$LK_DOWNLOAD`.
- CSV: latin-1, `;`, campi quotati multi-riga, ~110 colonne, ~1.7k righe.
- Cache raw: `data/raw_cache/dati-aggregati-open-cooperazione.csv` (gitignorata).
- CF mapping: `data/cf_mapping.csv` (seed da scrape schede, committato).

## Preprocessing

Il fetch produce `raw_input.csv` tidy (UTF-8, snake_case, CF joinato, numeri
normalizzati): il toolkit legge il raw primario con parametri CSV semplici,
mentre il CSV fonte ha header duplicati e parsing multi-riga non esprimibile
in `clean.read`.

## Clean / Mart

- `clean.sql`: CAST + `decode_flag` + `normalize_string`; droppa social/PDF
  free-text (restano nel raw). `is_bilancio_outlier` = `bilancio_entrate > 1 mld €`.
- `mart.sql`: panel clean con colonne esplicite (stesso schema del clean);
  chiave `(nome_organizzazione, anno_dati)` verificata unica.
- `mart_profilo.sql`: ultimi dati per ente (chiave `ente_key` = CF oppure
  `NOME:`+nome se CF mancante).
- Mart aggregati card-ready (esclusi gli outlier bilancio nelle somme):
  - `open_cooperazione_serie` (anno): numero organizzazioni, entrate/uscite,
    mediana entrate, dipendenti, volontari, progetti, beneficiari, n_outlier;
  - `open_cooperazione_provincia` (anno × provincia): n_org, entrate_tot_eur,
    n_org_outlier; provincia NULL → `ND`;
  - `open_cooperazione_forma` (anno × forma_giuridica): n_org, entrate, quota;
  - `open_cooperazione_fondi` (anno × fonte): fondi istituzionali, privati,
    aziende, fondazioni, chiese, 5x1000; quote sull'anno.
- Le somme dei mart aggregati escludono le righe `is_bilancio_outlier = true`.
- Snapshot GCS 2026-12-22: 1.722 righe, 216 CF distinti, 89 righe con
  `codice_fiscale` NULL (organizzazioni senza scheda scrapata), 250 enti nel
  profilo (`ente_key` univoci).

## Anni

`dataset.years: [2026]` = anno di pipeline (snapshot). Il clean contiene il
panel 2013-2025 dentro lo stesso parquet — stesso pattern RUNTS.

## Join RUNTS (esplorazione)

- CF scrape: 227/267 org; matchati RUNTS: 207 (92%)
- 5x1000 ADE: 203/207 presenti; ANAC 57; RNA 146; coesione 4; FTS 5; PNRR 2
- Caveat: autodichiarato; anomalie bilancio da validare in dashboard

## Qualità dati — outlier bilancio

- La guardia in pipeline è `is_bilancio_outlier = TRUE` se
  `bilancio_entrate > 1.000.000.000` €; il dato raw **non viene droppato** e
  resta nel clean per tracciabilità.
- **Snapshot GCS 2026-12-22**: 0 outlier; massimo entrate 180.360.407 €.
- **Caso storico S. Egidio ACAP APS**: nel 2025 la fonte riportava
  3.398.070.400 € (errore di inserimento); nello snapshot attuale la stessa
  riga vale 33.980.704 €, coerente con la serie 2019-2024 (15-32 mln €).
  Il test dashboard non presuppone più la presenza di un outlier: verifica la
  formula del flag e il filtro `_usable` (anche con caso sintetico).
- KPI/dashboard: gli aggregati che escludono outlier usano `_usable`.

## CI / pipeline — note operative

- `make check` = preflight toolkit (solo config, **no download**).
- `make test` = `make check` + `pytest tests/ dashboard/tests -q` (smoke
  compile pagine + contract test open cooperazione; i test che leggono parquet
  locali vengono skippati se `out/` non esiste).
- `pipeline.yml` riusa `make run` → lo script `type: script` **rive in rete**
  (ASP.NET Open Cooperazione). Rischio noto: rate-limit o rottura form.
  Mitigazione futura: cache raw in GCS o skip-fetch se artefatto recente.
- raw `raw_input.csv` e `data/raw_cache/` sono gitignorati: il fetch è obbligato
  a ogni run pulito.

## Prossimo passo (aperto)

Compose: dedicato `compose/ets_opencooperazione` vs arricchimento `ets_unified`.
Decisione corrente: **fuori compose** — campione piccolo (~250 org) per
giustificare un compose dedicato; usato come layer di arricchimento + pagina
dashboard.
