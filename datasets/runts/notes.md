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

## Clean

- Snapshot (dataset 2026): una riga per ente, `codice_fiscale` è la chiave
  unica verificata (`clean.validate.primary_key`), non NULL.
- Trasformazioni in `sql/clean.sql`:
  - `codice_fiscale` normalizzato;
  - `repertorio` cast a BIGINT;
  - `denominazione`: rimozione apici iniziali/finali, normalizzazione apici
    tipografici;
  - `sezione = '-'` (reti associative senza sezione standard) → NULL;
  - `provincia` NULL per comuni della città metropolitana di Napoli non mappati
    nel XLSX → mappatura hardcoded a `NA` (lista in `sql/clean.sql`);
  - `data_iscrizione` da `dd/mm/yyyy` a TIMESTAMP.
- Valori mancanti legittimi documentati: in GCS snapshot 2026-12-02
  c'erano 14 `sezione` NULL e 321 `provincia` NULL; lo snapshot varia a ogni
  aggiornamento della fonte, quindi non usare i conteggi come costanti.
- Copertura registrata per data iscrizione: dal 2014-12-06 allo snapshot
  corrente (data massima variabile).

## Mart

| Mart | Grano | Note |
|---|---|---|
| `runts_sezione` | `sezione` | conteggi enti e province distinte, min/max data iscrizione; include la riga `sezione` NULL |

- I conteggi per sezione sono descrittivi dello snapshot, non serie storica.
- Usi tipici: anagrafe di join per CF con le altre fonti (ANAC, 5x1000, RNA,
  ecc.) e controllo dei totali su `codice_fiscale`.
- `validation.fail_on_error: true`.
