# Note tecniche — istat_non_profit_2023

## Fonte e raw

- Fonte: tavole ISTAT 2023 sulle istituzioni non profit (regioni per forma
  giuridica e settore, province), fogli 1, 2, 22 di
  `Tavole_nonprofit_2023.xlsx` pubblicato sul comunicato Istat
  «Struttura e profili del settore non profit – Anno 2023»:
  https://www.istat.it/wp-content/uploads/2025/10/Tavole_nonprofit_2023.xlsx
  (pagina: https://www.istat.it/comunicato-stampa/struttura-e-profili-del-settore-non-profit-anno-2023/).
- `data/istat_non_profit_2023.csv` è il CSV long versionato nel repo, prodotto
  da `scripts/parse_excel.py` a partire dall'Excel ISTAT (tabelle `1`, `2`, `22`).
- Il raw è già tipizzato in long: `anno, regione, livello, categoria_tipo,
  categoria, istituzioni, dipendenti, codice_provincia`.

## Clean

- Raw CSV: 521 righe; comprende anche la riga aggregata `ITALIA` e
  l'aggregato `Trentino-Alto Adige / Südtirol` (che duplica `Bolzano/Bozen` +
  `Trento`). Il clean le esclude, perché altrimenti il totale regionale
  risulterebbe 380.103 invece di 368.367 (doppio conteggio di 11.736).
- Clean: **485 righe** (107 province + 84 regione/forma_giuridica +
  294 regione/settore), tutte con `istituzioni > 0` e senza NULL su
  `anno, regione, livello, categoria_tipo, categoria, istituzioni`.
- Grano: `(livello, regione, categoria_tipo, categoria)` (chiave unica
  dichiarata in `clean.validate.primary_key`).
- Tre sottoviste nella stessa tabella:
  - `livello = 'provincia'`, `categoria_tipo = 'totale'` (107 province):
    `regione` contiene il **nome della provincia** e `codice_provincia` il
    codice ISTAT; è un quirk del raw, non un errore di join.
  - `livello = 'regione'`, `categoria_tipo = 'forma_giuridica'` (21 territori:
    19 regioni + `Bolzano / Bozen` + `Trento`).
  - `livello = 'regione'`, `categoria_tipo = 'settore'` (294 righe = 21 × 14).
- `categoria_tipo` e `categoria` non devono essere sommati tra loro; i mart
  usano solo `forma_giuridica` per i totali regionali.
- `codice_provincia` è NULL sulle righe regionali (atteso).

## Mart

| Mart | Grano | Note |
|---|---|---|
| `nonprofit_by_regione` | `regione` | solo `categoria_tipo = 'forma_giuridica'`; `istituzioni_totali` = somma delle 4 forme |
| `nonprofit_by_provincia` | `codice_provincia` | la colonna `provincia` è l'etichetta (ex `regione` nel clean) |
| `nonprofit_by_settore` | `(regione, settore)` | solo `categoria_tipo = 'settore'`; `settore` è l'alias di `categoria` |

- `media_dipendenti_per_istituzione = dipendenti / istituzioni` (1 decimale,
  NULL se istituzioni = 0).
- Dataset a un solo anno (2023): non contiene serie storiche né confronti tra
  anni; usare `anno` solo come filtro descrittivo.
- `validation.fail_on_error: true`: eventuali regressioni di schema o chiave
  bloccano la pipeline.

## Quadratura dopo il fix

- Istituzioni: `nonprofit_by_regione` (forma giuridica),
  `nonprofit_by_settore` e `nonprofit_by_provincia` sommano tutte **368.367**
  (era 380.103 nelle regioni per il doppio conteggio Trentino).
- Dipendenti: regione/forma e province = **949.200**; settore = **943.961**
  (−5.239). La differenza tra la tavola forme giuridiche e la tavola settori
  resta nella fonte ISTAT (le istituzioni quadrano, i dipendenti no): non
  usare i dipendenti per un totale misto tra i due mart.
- Il mart `nonprofit_by_regione` ha 21 righe: include `Bolzano / Bozen` e
  `Trento` separati (come nel raw); per una mappa a 20 regioni vanno uniti a
  `Trentino-Alto Adige` a valle o in un mart dedicato.
