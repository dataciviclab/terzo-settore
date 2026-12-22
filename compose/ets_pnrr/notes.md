# Note tecniche — compose ets_pnrr

## Fonti

- `runts` clean (dataset locale, 2026).
- `pnrr_progetti` clean 2026 (esterno GCS): progetti finanziati e soggetto
  attuatore.

## Clean

- CF da `cf_soggetto_attuatore` (trim), righe NULL/vuote scartate; join inner
  con RUNTS su CF.
- Output `fonte='pnrr'`, `anno=2026` (anno di snapshot), `importo = fin_totale`,
  `programma`, `missione`, `descrizione_missione`.
- Grano: singolo progetto/riga PNRR; senza id progetto nel clean possono
  esistere righe identiche (snapshot 2026-12-02: 9.557 righe, 9.471 combinazioni
  distinte su CF/programma/missione/importo), quindi nessuna primary_key unica
  nel clean.

## Mart

| Mart | Grano | Colonne |
|---|---|---|
| `ets_pnrr` | `codice_fiscale` | `denominazione`, `sezione`, `provincia`, `n_progetti` (conteggio righe), `importo_totale` |
| `ets_pnrr_missione` | `anno` × `missione` × `programma` | `descrizione_missione`, `n_progetti`, `n_ets`, `importo_totale_eur`, `quota_pct` |

Caveat: `anno` è costante 2026 (anno di snapshot, non anno di progetto);
`n_progetti` conta righe del clean e può includere duplicati identici della
fonte. Non esiste una serie storica PNRR. Per i totali usare
`ets_pnrr_missione`, non sommare `importo_totale` tra CF.
