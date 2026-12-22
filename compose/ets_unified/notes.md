# Note tecniche — compose ets_unified

## Fonti

- `runts` clean (dataset locale, 2026): anagrafe e chiave geografica.
- `comuni_master` clean 2026 (esterno GCS): codici ISTAT e provincia/regione.
- Clean dei compose: `ets_5xmille`, `ets_anac`, `ets_fts`, `ets_mef`,
  `ets_pnrr`, `ets_rna` (fatti long).
- `ets_opencoesione` **non** entra nel fatto long (non è un importo): i quattro
  mart (`mart_ets.sql`, `mart_comuni.sql`, `mart_capacita.sql`,
  `mart_territorio.sql`) leggono direttamente `ets_opencoesione` mart
  `ets_coesione`.

## Clean

- Fatti long con colonne `cf, fonte, anno, importo`; filtro CF presenti in
  RUNTS. Grano non unico: più righe per `(cf, fonte, anno)` sono attese (più
  eventi/progetti/aiuti nello stesso anno). Per questo il clean non dichiara
  primary_key.
- **Unità e anno per `fonte`** (non sommare `importo` su fonti diverse):
  - `5x1000`: euro/anno (anno 2022-2025);
  - `anac_aggiudicazione`: euro della **procedura** con almeno un ETS
    vincitore, upper bound (perimetro 2017-2026; aggiudicazioni pre-2017
    escluse dal compose);
  - `partecipazione`: **conteggio** `n_gare`, non euro; anno costante 2026
    (fonte `ets_anac` clean `anac_partecipazione`);
  - `subappalto`: importo 0 (solo conteggio righe nei mart); anno
    autorizzazione (fonte `ets_anac` clean `anac_subappalto`);
  - `grant_ue`: euro/anno (FTS 2020-2025);
  - `aiuto_stato`: euro/anno (RNA 2017-2026);
  - `pnrr`: euro, anno costante 2026 (snapshot);
  - `patrimonio`: canone annuo euro/anno (MEF snapshot 2023).

## Mart

| Mart | Grano | Note |
|---|---|---|
| `ets_unified` | `codice_fiscale` | profilo ETS con tutti gli indicatori; una riga per CF RUNTS |
| `ets_comuni` | `(comune, provincia)` | aggregato comunale dei profili (somma nazionale = somma comuni) |
| `ets_unified_capacita` | `capacita_progettuale` | composizione per classe: `ets_tot`, `quota_pct`, `con_5x1000` (almeno un anno), `con_grant_ue`, `con_aiuti_stato`, `con_pnrr`, `con_appalti`, `con_coesione` |
| `ets_unified_territorio` | `livello` × `regione` × `provincia` | livelli `regione` e `provincia` in righe separate: filtrare `livello`, non sommare i livelli; stesse misure di `ets_comuni` + `con_5x1000`; `quota_pct` calcolata dentro il livello |
- Nei due nuovi mart `con_*` indica la **presenza** di almeno una riga nella fonte (per il 5x1000: almeno un anno con righe), non importo > 0; `ets_unified` usa invece i flag `ha_*` descritti sotto.

- `capacita_progettuale` è un'**euristica dichiarata** (alta / medio-alta /
  media / base / sconosciuta), usata in `ets_unified`, `ets_comuni`,
  `ets_unified_capacita` e `ets_unified_territorio` con la **stessa regola**
  (da mantenere allineata).
  Le regole usano: grant UE, numero appalti, aiuti di Stato, PNRR, progetti di
  coesione, importo 5x1000 2025, anni 5x1000, sezione imprese sociali.
  Non è un giudizio di merito né una previsione di successo.
- `importo_aiuti_stato`/`importo_pnrr`/`importo_ue` ecc. sono somme dei fatti
  per CF della rispettiva fonte, con i caveat di fonte descritti nei compose.
  Attenzione ad ANAC: `importo_appalti` di un CF include l’intero valore della
  procedura (upper bound); sommarlo tra CF conta più volte le procedure con più
  ETS vincitori (per totali e composizioni usare `ets_anac_procedure` /
  `ets_anac_serie`).
- Join geografico su **comune + provincia** con nome normalizzato
  (`strip_accents` + rimozione apici) e sigla provincia: evita omonimie
  (SAMONE TO/TN, LIVO TN/CO, CASTRO BG/LE) che duplicavano 42 CF. Nel run
  2026-12-22 restano 715 ETS (148 comuni) senza `codice_istat`/`regione`, per
  nomi non identici a `comuni_master` (es. Reggio Calabria/Reggio di Calabria)
  o provincia assente; `provincia` è valorizzata per tutti.
- `ets_comuni` ha `ets_tot` = ETS del comune, `ets_matchabili` = classi
  alta/medio-alta/media, `ets_sconosciuti`; `importo_appalti_totale` somma gli
  importi procedura degli ETS con appalti. Nel run 2026-12-22 la quadratura
  con `ets_unified` è esatta: 155.979 ETS, 71.794 matchabili, 3.707 alta,
  70.208 sconosciuta; 1.012 ETS con progetti di coesione.
- Definizioni flag: `ha_5x1000` = importo 5x1000 **2025** > 0 (non “almeno un
  anno”: `anni_5x1000` conta gli anni); `ha_appalti_pubblici` = almeno una
  procedura nel perimetro (`numero_appalti > 0`), anche se `importo_appalti`
  può essere 0/NULL per importo sospetto; `ha_finanziamenti_ue`/`ha_aiuti_stato`/
  `ha_progetti_pnrr` = importo della fonte > 0 (possono differire dal conteggio
  righe per importi zero: 7 ETS UE, 90 ETS RNA, 17.970 ETS con 5x1000 in anni
  precedenti al 2025).
