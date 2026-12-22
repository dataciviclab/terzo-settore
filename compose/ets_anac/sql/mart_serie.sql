-- mart_serie.sql — ANAC: serie annuale delle procedure con almeno un ETS vincitore
-- Grano: anno. Una procedura è contata una sola volta anche con più ETS vincitori.
-- Importi: valore della procedura (upper bound), somma delle procedure distinte.

WITH procedure AS (
    SELECT
        procedura_id,
        MAX(anno) AS anno,
        MAX(importo) AS importo,
        MAX(CASE WHEN COALESCE(flag_pnrr, FALSE) THEN TRUE ELSE FALSE END) AS flag_pnrr,
        MAX(CASE
            WHEN appalto_riservato IS NOT NULL
             AND appalto_riservato <> ''
             AND appalto_riservato <> 'LA PARTECIPAZIONE NON È RISERVATA.'
            THEN TRUE ELSE FALSE END) AS ha_appalto_riservato,
        MAX(CASE WHEN COALESCE(multi_lotto, FALSE) THEN TRUE ELSE FALSE END) AS multi_lotto,
        COUNT(DISTINCT codice_fiscale) AS n_ets
    FROM clean_input
    WHERE fonte = 'anac_aggiudicazione'
    GROUP BY procedura_id
),
ets_anno AS (
    -- Stessa mappatura procedura -> anno di `procedure` (MAX anno): un ETS
    -- con righe in anni diversi di una procedura multi-anno è contato
    -- nell'anno assegnato alla procedura, non nell'anno grezzo della riga.
    SELECT p.anno, COUNT(DISTINCT c.codice_fiscale) AS n_ets
    FROM procedure p
    JOIN clean_input c ON c.procedura_id = p.procedura_id
    WHERE c.fonte = 'anac_aggiudicazione'
    GROUP BY p.anno
)
SELECT
    p.anno,
    COUNT(*) AS n_procedure,
    e.n_ets,
    ROUND(SUM(p.importo), 0) AS importo_procedure_eur,
    ROUND(AVG(p.importo), 0) AS importo_medio_procedura_eur,
    COUNT(*) FILTER (WHERE p.importo IS NULL) AS n_procedure_senza_importo,
    COUNT(*) FILTER (WHERE p.flag_pnrr) AS n_procedure_pnrr,
    COUNT(*) FILTER (WHERE p.ha_appalto_riservato) AS n_procedure_riservate,
    COUNT(*) FILTER (WHERE p.multi_lotto) AS n_procedure_multi_lotto,
    COUNT(*) FILTER (WHERE p.n_ets > 1) AS n_procedure_multi_ets
FROM procedure p
JOIN ets_anno e USING (anno)
GROUP BY p.anno, e.n_ets
ORDER BY p.anno
