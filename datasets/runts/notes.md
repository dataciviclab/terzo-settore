# Note tecniche — runts

## Fonte e raw

- Fonte: Ministero del Lavoro e delle Politiche Sociali — elenco enti iscritti
  al RUNTS (`https://servizi.lavoro.gov.it/runts/it-it/Lista-enti`), licenza
  CC BY 4.0.
- `fetch_runts.py` scarica l'XLSX "Enti iscritti (formato Excel)" con flusso
  ASP.NET WebForms in 3 step (GET per cookies/VIEWSTATE, POST con
  `__EVENTTARGET`); `purpose: web_flow`.
- Il file XLSX locale (`datasets/runts/runts_iscritti.xlsx`) è una cache
  gitignorata; lo snapshot è aggiornato a ogni run.
- Support `comuni_master` (esterno GCS 2026) per il fallback provincia sui
  comuni senza provincia nel XLSX.

## Clean

- Snapshot (dataset 2026): una riga per ente, `codice_fiscale` è la chiave
  unica verificata (`clean.validate.primary_key`), non NULL.
- Trasformazioni in `sql/clean.sql`:
  - `codice_fiscale` normalizzato;
  - `repertorio` cast a BIGINT;
  - `denominazione`: rimozione apici iniziali/finali, normalizzazione apici
    tipografici;
  - `sezione = '-'` (reti associative senza sezione standard) → NULL;
  - `provincia` NULL (comuni senza provincia nel XLSX, es. città metropolitana
    di Napoli) → lookup su `comuni_master` per nome normalizzato (accenti e
    apici rimossi), solo se il nome mappa a una provincia univoca; nel run
    2026-12-22 tutte le 326 righe senza provincia sono state risolte (0 NULL);
  - `data_iscrizione` da `dd/mm/yyyy` a TIMESTAMP.
- Valori mancanti legittimi documentati: in GCS snapshot 2026-12-02 c'erano
  14 `sezione` NULL e 321 `provincia` NULL; dopo il fix del lookup nel run
  2026-12-22 restano solo 14 `sezione` NULL. Lo snapshot varia a ogni
  aggiornamento della fonte, quindi non usare i conteggi come costanti.
- Copertura registrata per data iscrizione: dal 2014-12-06 allo snapshot
  corrente (data massima variabile).

## Mart

| Mart | Grano | Note |
|---|---|---|
| `runts_sezione` | `sezione` | conteggi enti e province distinte, min/max data iscrizione; include la riga `sezione` NULL |
| `runts_province` | `provincia` (sigla) | `provincia_nome`, `regione` (da `comuni_master`), `enti`, `ets_5x1000`, `quota_pct`; i codici storici sardi VS/OG/CI/OT sono attribuiti a Sardegna |
| `runts_regioni` | `regione` | `province` distinte, `enti`, `ets_5x1000`, `quota_pct` |
| `runts_serie_iscrizioni` | `anno` iscrizione (≥2022) | `enti`, `quota_pct`; 2026 è parziale; è lo snapshot attuale, non un saldo |

- I conteggi per sezione sono descrittivi dello snapshot, non serie storica.
- Usi tipici: anagrafe di join per CF con le altre fonti (ANAC, 5x1000, RNA,
  ecc.) e controllo dei totali su `codice_fiscale`.
- `validation.fail_on_error: true`.
