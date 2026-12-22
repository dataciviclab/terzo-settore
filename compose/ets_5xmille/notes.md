# Note tecniche — compose ets_5xmille

## Fonti

- `runts` clean (dataset locale, anno 2026): denominazione, sezione, comune,
  provincia degli enti iscritti.
- `ade_cinque_per_mille` clean 2022-2025 (dataset locale, 4 partizioni):
  elenchi beneficiari 5x1000.

## Clean

- Filtro ADE `flag_ets_onlus = true`; il CF ADE viene normalizzato
  (`TRIM(REPLACE(codice_fiscale, '''', ''))`) per allinearlo al CF RUNTS.
- Join inner su `codice_fiscale` con RUNTS: restano solo gli ETS iscritti
  presenti in entrambe le fonti.
- Grano: `(codice_fiscale, anno)` — chiave dichiarata in
  `clean.validate.primary_key`.
- Colonne: anagrafica RUNTS + `fonte='5x1000'` + `anno`, `importo` e i 6 flag
  tematici ADE (ASD, ricerca scientifica/sanitaria, comuni, beni culturali,
  aree protette). `importo` può essere NULL (ADE ha importi NULL in ≈17,9%
  delle righe): non va riempito con 0 nei conteggi di copertura; `SUM` lo
  ignora.

## Mart

| Mart | Grano | Note |
|---|---|---|
| `ets_5xmille` | `codice_fiscale` | `anni` = numero di anni con almeno una riga; `importo_totale` = somma importi (NULL ignorati) |
| | | `importo_2025` = importo dell'anno 2025 (NULL se non presente); flag = `MAX` booleano sugli anni (TRUE se almeno un anno) |
| `ets_5xmille_serie` | `anno` | `n_ets`, `n_ets_con_importo`, `importo_totale_eur`, `importo_medio_eur`, `importo_mediano_eur`, `n_importi_null` |
| `ets_5xmille_sezione` | `anno` × `sezione` | `n_ets`, `importo_totale_eur`, `quota_pct` (quota importo dell'anno); `sezione` NULL → `Non specificata` |

Run locale 2026-12-22: 227.571 righe clean, 71.522 ETS nel mart (i conteggi
cambiano con lo snapshot RUNTS/ADE). Il mart per CF è ordinato per
`importo_totale`; per serie e composizioni usare `ets_5xmille_serie` e
`ets_5xmille_sezione`.
