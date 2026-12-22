# Note tecniche — compose ets_unified

## Fonti

- `runts` clean (dataset locale, 2026): anagrafe e chiave geografica.
- `comuni_master` clean 2026 (esterno GCS): codici ISTAT e provincia/regione.
- Clean dei compose: `ets_5xmille`, `ets_anac`, `ets_fts`, `ets_mef`,
  `ets_pnrr`, `ets_rna` (fatti long).
- `ets_opencoesione` **non** entra nel fatto long (non è un importo): i due
  mart leggono direttamente `ets_opencoesione` mart `ets_coesione`.

## Clean

- Fatti long con colonne `cf, fonte, anno, importo`; filtro CF presenti in
  RUNTS. Grano non unico: più righe per `(cf, fonte, anno)` sono attese (più
  eventi/progetti/aiuti nello stesso anno). Per questo il clean non dichiara
  primary_key.
- **Unità e anno per `fonte`** (non sommare `importo` su fonti diverse):
  - `5x1000`: euro/anno (anno 2022-2025);
  - `anac_aggiudicazione`: euro della **procedura** con almeno un ETS
    vincitore, upper bound (perimetro bandi 2017-2026; pre-2017 NULL);
  - `anac_partecipazione`: **conteggio** `n_gare`, non euro; anno costante 2026;
  - `anac_subappalto`: importo 0 (solo conteggio righe nei mart); anno
    autorizzazione;
  - `grant_ue`: euro/anno (FTS 2020-2025);
  - `aiuto_stato`: euro/anno (RNA 2017-2026);
  - `pnrr`: euro, anno costante 2026 (snapshot);
  - `patrimonio`: canone annuo euro/anno (MEF snapshot 2023).

## Mart

| Mart | Grano | Note |
|---|---|---|
| `ets_unified` | `codice_fiscale` | profilo ETS con tutti gli indicatori; una riga per CF RUNTS |
| `ets_comuni` | `(comune, provincia)` | aggregato comunale dei profili (somma nazionale = somma comuni) |

- `capacita_progettuale` è un'**euristica dichiarata** (alta / medio-alta /
  media / base / sconosciuta), usata sia in `ets_unified` sia in
  `ets_comuni` con la **stessa regola** (da mantenere allineata).
  Le regole usano: grant UE, numero appalti, aiuti di Stato, PNRR, progetti di
  coesione, importo 5x1000 2025, anni 5x1000, sezione imprese sociali.
  Non è un giudizio di merito né una previsione di successo.
- `importo_aiuti_stato`/`importo_pnrr`/`importo_ue` ecc. sono somme dei fatti
  per CF della rispettiva fonte, con i caveat di fonte descritti nei compose.
- Join geografico su **comune + provincia** (`lower(comune)` + sigla
  provincia): evita omonimie (SAMONE TO/TN, LIVO TN/CO, CASTRO BG/LE) che
  duplicavano 42 CF. `codice_istat`/`regione` possono restare NULL per comuni
  non presenti in `comuni_master` (2.938 righe nello snapshot di riferimento),
  non per duplicati.
- `ets_comuni` ha `ets_tot` = ETS del comune, `ets_matchabili` = classi
  alta/medio-alta/media, `ets_sconosciuti`; `importo_appalti_totale` somma gli
  importi procedura degli ETS con appalti.
