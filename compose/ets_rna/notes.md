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
  righe identiche (snapshot GCS 2026-12-02: 290.475 righe, 279.247 combinazioni
  distinte su CF/anno/importo/concedente/procedimento), quindi nessuna
  primary_key unica nel clean.
- Lettura solo delle 5 colonne usate (le 10 partizioni clean pesano 675 MB
  totali, ma ≈176 MB compressi sulle colonne proiettate).

## Mart

| Mart | Grano | Colonne |
|---|---|---|
| `ets_rna` | `codice_fiscale` | `n_concessioni` (conteggio righe), `importo_totale` (somma `importo_nominale`) |

Caveat: `n_concessioni` conta righe del clean (possibili duplicati identici
della fonte); il dettaglio per anno/concedente/procedimento resta nel clean.
Il dataset RNA copre 2017-2026.
