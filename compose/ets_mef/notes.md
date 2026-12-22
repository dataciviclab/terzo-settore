# Note tecniche — compose ets_mef

## Fonti

- `runts` clean (dataset locale, 2026).
- `mef_patrimonio_detenzioni` clean 2023 (esterno GCS, snapshot unico MEF).

## Clean

- CF dal campo `soggetto_ricevente_cf` con rimozione delle parentesi quadre
  (`[`/`]`), poi join inner con RUNTS.
- Filtro `anno BETWEEN 2000 AND 2026`; `importo = canone_annuale` (i NULL della
  fonte restano NULL: non sono zero); `fonte='patrimonio'`, `anno`,
  `tipologia_bene`.
- Fonte MEF 2023: 564.003 detenzioni, 284.535 con `canone_annuale` NULL (50,4%)
  e 10.077 con canone zero; il compose tiene i soli match RUNTS.
- Run 2026-12-22: 6.260 righe clean, di cui 3.685 con `importo` NULL (58,9%),
  156 con zero reale e 2.419 con importo positivo; somma canoni 34,8 M€.
- Grano: una riga per detenzione/immobile (senza id immobile nel clean); più
  righe possono condividere CF/anno/tipologia/importo, quindi il clean non
  dichiara primary_key. Il mart aggrega per CF.

## Mart

| Mart | Grano | Colonne |
|---|---|---|
| `ets_mef` | `codice_fiscale` | `denominazione`, `sezione`, `provincia`, `n_immobili` (conteggio righe di detenzione), `canone_totale` (somma canoni annuali) |
| `ets_mef_tipologia` | `anno` × `tipologia_bene` | `n_detenzioni`, `n_ets`, `n_canone_null`, `canone_totale_eur`, `canone_medio_eur` (solo detenzioni con canone valorizzato) |

Caveat: `canone_annuale` mancante resta NULL nel clean (non è zero reale); nel
mart `canone_totale` ignora i NULL e mette 0 solo se per un ETS tutti i canoni
sono NULL. Il dato è lo snapshot MEF 2023 (vintage diverso dall'anno di
pipeline 2026). I conteggi non rappresentano necessariamente immobili distinti
se la fonte ripete righe. Per i totali usare `ets_mef_tipologia` con anno
filtrato, non sommare `canone_totale` tra CF.
