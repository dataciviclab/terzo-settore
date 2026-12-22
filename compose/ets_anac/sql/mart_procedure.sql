-- mart_procedure.sql — ANAC: una riga per procedura con almeno un ETS vincitore
-- Grano: procedura_id (perimetro clean 2017-2026).
-- Il valore è quello della procedura (upper bound), non l'importo vinto dall'ETS.

SELECT
    procedura_id,
    MAX(anno) AS anno,
    MAX(importo) AS importo_procedura_eur,
    MAX(stazione_appaltante) AS stazione_appaltante,
    MAX(CASE
        WHEN appalto_riservato IS NOT NULL
         AND appalto_riservato <> ''
         AND appalto_riservato <> 'LA PARTECIPAZIONE NON È RISERVATA.'
        THEN TRUE ELSE FALSE END) AS ha_appalto_riservato,
    MAX(CASE WHEN COALESCE(flag_pnrr, FALSE) THEN TRUE ELSE FALSE END) AS flag_pnrr,
    COUNT(DISTINCT codice_fiscale) AS n_ets,
    MAX(n_part) AS n_part_max,
    MAX(CASE WHEN COALESCE(appalto_multiplo, FALSE) THEN TRUE ELSE FALSE END) AS appalto_multiplo,
    MAX(CASE WHEN COALESCE(multi_lotto, FALSE) THEN TRUE ELSE FALSE END) AS multi_lotto
FROM clean_input
WHERE fonte = 'anac_aggiudicazione'
GROUP BY procedura_id
