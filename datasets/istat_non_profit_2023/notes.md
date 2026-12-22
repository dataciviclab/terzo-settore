# Note tecniche — istat_non_profit_2023

## Fonte e raw

- Fonte: tavole ISTAT 2023 sulle istituzioni non profit (regioni per forma
  giuridica e settore, province).
- `data/istat_non_profit_2023.csv` è il CSV long versionato nel repo, prodotto
  da `scripts/parse_excel.py` a partire dall'Excel ISTAT (tabelle `1`, `2`, `22`).
- Il raw è già tipizzato in long: `anno, regione, livello, categoria_tipo,
  categoria, istituzioni, dipendenti, codice_provincia`.

## Clean

- 521 righe (snapshot 2023), tutte con `istituzioni > 0` e senza NULL su
  `anno, regione, livello, categoria_tipo, categoria, istituzioni`.
- Grano: `(livello, regione, categoria_tipo, categoria)` (chiave unica
  dichiarata in `clean.validate.primary_key`).
- Tre sottoviste nella stessa tabella:
  - `livello = 'provincia'`, `categoria_tipo = 'totale'` (107 province):
    `regione` contiene il **nome della provincia** e `codice_provincia` il
    codice ISTAT; è un quirk del raw, non un errore di join.
  - `livello = 'regione'`, `categoria_tipo = 'forma_giuridica'` (92 righe).
  - `livello = 'regione'`, `categoria_tipo = 'settore'` (322 righe).
- Nel 2023 non c'è una riga nazionale `ITALIA`: i mart regionali comunque la
  escludono per difesa.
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

## Caveat di quadratura (fonte)

Nello snapshot 2023 le tre tabelle non quadrano tra loro:
- `nonprofit_by_regione` (forma giuridica) e `nonprofit_by_settore` sommano
  entrambe **380.103** istituzioni;
- `nonprofit_by_provincia` somma **368.367** istituzioni (−11.736, −3,1%);
- dipendenti: 975.255 (regione/forma) vs 949.200 (province) vs 969.640
  (settore).

La causa non è ancora verificata (tavola 22 originale vs parser): prima di
usare `nonprofit_by_provincia` in una scheda o in un totale nazionale va
controllata la tavola 22 alla fonte. Non sommare province e regioni insieme.
