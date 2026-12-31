# Note tecniche — compose ets_fts

## Fonti

- `runts` clean (dataset locale, 2026).
- `fts_eu_grants` clean 2020-2025 (esterno GCS, 6 partizioni annuali): grant
  europei ai beneficiari.

## Clean

- CF dal campo `beneficiario_partita_iva`: rimosso il prefisso `IT`, trim;
  righe con `-` (partita IVA assente) scartate.
- Join inner con RUNTS su CF; output `fonte='grant_ue'`, `anno`, `importo`
  (`importo_contrattato`), `nome_programma`.
- Grano: singolo grant per beneficiario/anno/programma; non c'è un id grant
  nel clean e possono esistere righe identiche ripetute (clean attuale: 887
  righe, 885 combinazioni distinte su CF/anno/programma/importo). Per
  questo il clean non dichiara una primary_key unica.
- Le due colonne flag (`flag_no_profit`, `flag_ong`) presenti in vecchi
  snapshot non sono più selezionate: nessun consumer le usa.

## Mart

| Mart | Grano | Colonne |
|---|---|---|
| `ets_fts` | `codice_fiscale` | `denominazione`, `sezione`, `provincia`, `n_grant` (conteggio righe), `importo_totale` |
| `ets_fts_serie` | `anno` | `n_grant`, `n_ets`, `importo_totale_eur`, `n_grant_zero` |
| `ets_fts_programma` | `anno` × `nome_programma` | `n_grant`, `n_ets`, `importo_totale_eur`, `quota_pct` |
| `ets_fts_programma_totale` | `nome_programma` | `n_ets` (CF distinti su tutto lo storico), `n_grant`, `importo_totale_eur` |

Caveat: un grant può essere ripetuto nella fonte; `n_grant` conta le righe del
clean, non necessariamente progetti distinti. 16 grant hanno importo 0 reale
nella fonte (47.393 righe FTS totali ne hanno 4.427). Per i totali usare
`ets_fts_serie`, non sommare `importo_totale` tra CF. Per le classifiche
all-time usare `ets_fts_programma_totale`, che calcola gli ETS distinti
sull'intero storico e non la somma dei distinti annui.
