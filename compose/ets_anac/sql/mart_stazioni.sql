-- mart_stazioni.sql — ANAC: ranking stazioni appaltanti per procedure con ETS
-- Grano: stazione_appaltante. Importo deduplicato per procedura_id.
-- n_ets = CF ETS distinti coinvolti in almeno una procedura della stazione.

WITH procedure AS (
    SELECT
        procedura_id,
        MAX(stazione_appaltante) AS stazione_appaltante,
        COALESCE(ROUND(MAX(importo), 0), 0) AS importo
    FROM clean_input
    WHERE fonte = 'anac_aggiudicazione'
      AND stazione_appaltante IS NOT NULL
      AND stazione_appaltante <> ''
    GROUP BY procedura_id
),
ets AS (
    SELECT DISTINCT procedura_id, codice_fiscale
    FROM clean_input
    WHERE fonte = 'anac_aggiudicazione'
),
station_ets AS (
    SELECT p.stazione_appaltante, COUNT(DISTINCT e.codice_fiscale) AS n_ets
    FROM procedure p
    JOIN ets e USING (procedura_id)
    GROUP BY 1
),
station_agg AS (
    SELECT
        stazione_appaltante,
        COUNT(*) AS n_procedure,
        SUM(importo) AS importo_procedure_eur
    FROM procedure
    GROUP BY 1
)
SELECT
    a.stazione_appaltante,
    e.n_ets,
    a.n_procedure,
    a.importo_procedure_eur,
    ROUND(
        a.importo_procedure_eur * 100.0
        / NULLIF(SUM(a.importo_procedure_eur) OVER (), 0), 2
    ) AS quota_importo_pct
FROM station_agg a
JOIN station_ets e USING (stazione_appaltante)
ORDER BY a.importo_procedure_eur DESC
