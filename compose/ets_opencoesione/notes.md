# Note tecniche — compose ets_opencoesione

## Fonti

- `runts` clean (dataset locale, 2026): anagrafe completa ETS (driver dei CF).
- `opencoesione_progetti_esteso` clean 2026 (esterno GCS): progetti e
  finanziamenti.
- `opencoesione_soggetti` clean 2026 (esterno GCS): soggetti per progetto.

## Clean

- Join progetti↔soggetti su `COD_LOCALE_PROGETTO`; filtro
  `SOGG_DESCR_RUOLO LIKE '%Beneficiario%'` (solo beneficiari) e CF soggetto
  non vuoto/non NULL.
- Aggregazione per CF: `n_progetti` = `COD_LOCALE_PROGETTO` distinti,
  `n_temi` = `OC_TEMA_SINTETICO` distinti, `max_finanziamento_progetto` =
  max `FINANZ_TOTALE_PUBBLICO`, `temi_coesione` = `GROUP_CONCAT(DISTINCT tema)`.
- Output: una riga per ETS RUNTS + i campi coesione; `fonte='coesione'`,
  `anno=2026`, `importo=0` (segnaposto: il valore coesione non è un importo per
  CF; il conteggio progetti e temi sta nelle colonne dedicate).
- Primary key clean: `[codice_fiscale]` (RUNTS è driver unico).

## Mart

| Mart | Grano | Note |
|---|---|---|
| `ets_coesione` | `codice_fiscale` | stesse colonne clean + `fascia_coesione`: `alto` ≥10 progetti, `medio` 3-9, `basso` 1-2, `nessuno` 0 |
| `ets_coesione_territorio` | `livello` × `regione` × `provincia` | livelli `regione`/`provincia` separati (filtrare `livello`); `ets_tot`, `ets_con_progetti`, `n_progetti`, `n_temi`, fasce, `quota_progetti_pct` |
| `ets_coesione_sezione` | `sezione` | `ets_tot`, `ets_con_progetti`, `n_progetti`, `n_temi`, fasce, `quota_progetti_pct`; `sezione` NULL → `Non specificata` |

Run locale 2026-12-22 (RUNTS 155.979): 155.979 righe clean, 1.012 ETS con
almeno un progetto (`fascia`: 776 basso, 182 medio, 54 alto).
Il mart è consumato anche da `ets_unified` (`mart_ets`/`mart_comuni`):
`ets_opencoesione` non è nel fatto lungo di `ets_unified` proprio perché
`n_progetti`/`temi` non sono un importo.
