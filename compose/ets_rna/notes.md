# Note tecniche — compose ets_rna

## Fonti

- `runts` clean (dataset locale, 2026).
- `rna_aiuti_stato` clean **2017-2026** (esterno GCS, 10 partizioni annuali):
  aiuti di stato per beneficiario.

## Clean

- CF da `codice_fiscale_beneficiario` (trim e rimozione apici), poi join inner
  con RUNTS.
- Colonne output: `codice_fiscale`, `fonte='aiuto_stato'`, `anno`, `importo`
  (`importo_nominale`), `soggetto_concedente`, `procedimento`.
  `titolo_misura` non è letto da nessun consumer del compose/dashboard ed è
  stato rimosso dalla proiezione.
- Grano: singolo elemento di aiuto; senza id evento nel clean possono esistere
  righe identiche (clean attuale: 290.708 righe, 279.385 combinazioni distinte
  su CF/anno/importo/concedente/procedimento), quindi nessuna
  primary_key unica nel clean.
- Lettura solo delle 5 colonne usate (le 10 partizioni clean pesano 675 MB
  totali, ma ≈176 MB compressi sulle colonne proiettate).

## Mart

| Mart | Grano | Colonne |
|---|---|---|
| `ets_rna` | `codice_fiscale` | `denominazione`, `sezione`, `provincia`, `n_concessioni` (conteggio righe), `importo_totale` (somma `importo_nominale`) |
| `ets_rna_serie` | `anno` | `n_concessioni`, `n_ets`, `importo_totale_eur`, `importo_medio_eur`, `n_concessioni_zero` |
| `ets_rna_concedenti` | `anno` × `soggetto_concedente` | `n_concessioni`, `n_ets`, `importo_totale_eur`, `quota_pct` (quota importo dell'anno) |
| `ets_rna_concedenti_totale` | `soggetto_concedente` | `n_beneficiari` (CF distinti su tutto lo storico), `n_concessioni`, `importo_totale` |
| `ets_rna_procedimenti` | `anno` × `procedimento` | `n_concessioni`, `n_ets`, `importo_totale_eur`, `quota_pct` (quota importo dell'anno) |
| `ets_rna_procedimenti_totale` | `procedimento` | `n_beneficiari` (CF distinti su tutto lo storico), `n_concessioni`, `importo_totale` |

Caveat: `n_concessioni` conta righe del clean (possibili duplicati identici
della fonte: 11.323 righe extra su 290.708 nel run 2026-12-22); 4.190 righe
hanno importo 0 reale. Il dataset RNA copre 2017-2026. Per i totali per anno
usare `ets_rna_serie` (non sommare i mart concedenti/procedimenti tra anni o
sommare `importo_totale` tra CF). Per le classifiche all-time usare i mart
`*_totale`, che calcolano i beneficiari distinti sull'intero storico e non la
somma dei distinti annui.
