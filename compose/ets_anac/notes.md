# Note tecniche — compose ets_anac

## Fonti e perimetro

- `runts` clean (dataset locale, 2026): anagrafe ETS e CF normalizzati.
- `anac_bandi_gara` clean **2017-2026** (10 partizioni, per anno di
  pubblicazione): attributi bando, `numero_gara`, `importo_complessivo_gara`,
  `n_lotti_componenti`, flag importo sospetto.
- `anac_aggiudicatari` clean 2026 (snapshot cumulativo ANAC): vincitori per
  `(cig, id_aggiudicazione)`.
- `anac_aggiudicazioni` **mart di riuso**
  `appalti-pubblici/anac_aggiudicazioni/mart_dettaglio` (2026, 15 colonne,
  stesso grano della clean): importo e data di aggiudicazione.
- `anac_partecipanti` clean 2026 (snapshot): gare a cui hanno partecipato le
  imprese/ETS.
- `anac_subappalti` clean 2026 (snapshot): subappalti autorizzati.

Il perimetro del compose è **2017-2026**: le aggiudicazioni ETS precedenti al
2017 sono escluse in `ets_eventi` (snapshot `anac_aggiudicatari` cumulativo ma
non coperto dai bandi); così conteggi e importi sono coerenti. `anac_partecipazione`
e `anac_subappalto` restano gli snapshot ANAC correnti (dichiarati sotto).

## Clean — metodo

- **Grano**:
  - `anac_aggiudicazione`: una riga per `(codice_fiscale, procedura_id)`
    (`procedura_id = numero_gara` oppure `cig:<cig>` se il numero manca).
    Un CIG può avere più vincitori; `n_cig_vinti` = CIG distinti vinti dalla
    procedura; `n_part` = vincitori distinti dell'evento (alias compatibilità,
    **tutti** i CF vincitori, non solo ETS); `appalto_multiplo` = `n_part > 1`.
  - `anac_partecipazione`: una riga per CF con `n_gare` = CIG distinti
    partecipati (esclusi `tipo_soggetto` stazione appaltante).
  - `anac_subappalto`: una riga per autorizzazione (anno da
    `data_autorizzazione`, importo 0); lo snapshot non espone un id subappalto
    nel clean compose, quindi possono esserci più righe per CF/anno.
- **Importo**: `importo` = `importo_complessivo_gara` della procedura, contato
  una volta per procedura ed escluso se `flag_importo_sospetto` dei bandi.
  È un **upper bound** del valore delle procedure con almeno un ETS vincitore
  (per le procedure multi-lotto `multi_lotto = true`), **non** l'importo vinto
  dall'ETS. `importo_aggiudicazione` resta come colonna di audit (mai sommata,
  scartato se ≥ 1 mld €).
- **Chiave ufficiale ANAC** `(cig, id_aggiudicazione)` nel join
  aggiudicatari↔aggiudicazioni; il solo `id_aggiudicazione` non è univoco
  (sentinel -1).
- CF normalizzato (maiuscolo, senza punteggiatura, lettere conservate).
- Lettura unica dei support con CTE `MATERIALIZED` (`bandi` e
  `aggiudicatari`), attributi bando deterministici (`cig` minimo per
  procedura).
- Clean senza primary_key unica globale: il grano cambia per `fonte`
  (vedi sopra); è un fatto multi-fonte, non una tabella a chiave unica.

## Mart

| Mart | Grano | Colonne |
|---|---|---|
| `ets_anac_aggiudicazioni` | `codice_fiscale` | `n_appalti` (procedure), `importo_totale` (somma importi procedura), `ha_appalti_riservati`, `ha_appalti_pnrr`, `appalti_multiparti` |
| `ets_anac_partecipazioni` | `codice_fiscale` | `gare_partecipate` = somma `n_gare` |
| `ets_anac_subappalti` | `codice_fiscale` | `n_subappalti` = righe di autorizzazione |
| `ets_anac_procedure` | `procedura_id` | una riga per procedura: `anno`, `importo_procedura_eur`, `stazione_appaltante`, `ha_appalto_riservato`, `flag_pnrr`, `n_ets`, `n_part_max`, `appalto_multiplo`, `multi_lotto` |
| `ets_anac_serie` | `anno` | `n_procedure`, `n_ets`, `importo_procedure_eur` (procedure distinte), `importo_medio_procedura_eur`, `n_procedure_senza_importo`, `n_procedure_pnrr`, `n_procedure_riservate`, `n_procedure_multi_lotto`, `n_procedure_multi_ets` |
| `ets_anac_stazioni` | `stazione_appaltante` | `n_ets`, `n_procedure`, `importo_procedure_eur` (dedup per procedura), `quota_importo_pct` |

Per serie, stazioni e composizioni usare `ets_anac_serie`/`ets_anac_stazioni`/`ets_anac_procedure`: il mart per CF
(`ets_anac_aggiudicazioni`) somma la procedura su ogni ETS vincitore e non va sommato tra CF.

Snapshot locale 2026-12-22 (RUNTS 155.979): 189.146 righe clean (172.943
aggiudicazioni-procedura 2017-2026, 15.749 partecipazioni, 454 subappalti);
mart 31.808 righe (15.914 CF aggiudicazioni, 15.749 partecipazioni, 145
subappalti). I conteggi variano con gli snapshot ANAC/RUNTS.

## Caveat

- Non usare `importo_totale` come “importi vinti dagli ETS”: è il valore delle
  procedure con almeno un ETS vincitore (upper bound). **Non sommare
  `importo_totale` tra più CF**: una procedura con più ETS vincitori è ripetuta
  su ogni CF (9.298 procedure multi-ETS nel run 2026-12-22). La somma per CF è
  200,1 mld €, quella delle procedure distinte è **75,4 mld €** (145.282
  procedure): per totali e composizioni serve un mart a grano `procedura_id`.
- Le aggiudicazioni pre-2017 sono fuori perimetro (escluse); il valore somma
  solo procedure 2017-2026 (3.886 righe hanno `importo` NULL per bando assente
  o importo sospetto).
- `importo_aggiudicazione` può essere NULL se fuori range (>0 e <1 mld).
- Il mart `ets_anac_aggiudicazioni` conta procedure (`n_appalti`) e somma
  importi di procedura; non somma nuovamente per CIG.
