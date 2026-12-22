# Note tecniche — compose ets_mef

## Fonti

- `runts` clean (dataset locale, 2026).
- `mef_patrimonio_detenzioni` clean 2023 (esterno GCS, snapshot unico MEF).

## Clean

- CF dal campo `soggetto_ricevente_cf` con rimozione delle parentesi quadre
  (`[`/`]`), poi join inner con RUNTS.
- Filtro `anno BETWEEN 2000 AND 2026`; `importo = COALESCE(canone_annuale, 0)`;
  `fonte='patrimonio'`, `anno`, `tipologia_bene`.
- Grano: una riga per detenzione/immobile (senza id immobile nel clean); più
  righe possono condividere CF/anno/tipologia/importo, quindi il clean non
  dichiara primary_key. Il mart aggrega per CF.

## Mart

| Mart | Grano | Colonne |
|---|---|---|
| `ets_mef` | `codice_fiscale` | `n_immobili` (conteggio righe di detenzione), `canone_totale` (somma canoni annuali) |

Caveat: `canone_annuale` mancante diventa 0 (non distinguibile da canone
realmente zero); il dato è lo snapshot MEF 2023 (vintage diverso dall'anno di
pipeline 2026). I conteggi non rappresentano necessariamente immobili distinti
se la fonte ripete righe.
