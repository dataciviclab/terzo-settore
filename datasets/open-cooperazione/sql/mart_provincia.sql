-- mart_provincia.sql — Open Cooperazione: per anno e provincia
-- Grano: (anno_dati, provincia). Provincia NULL → ND.
-- Importi esclusi outlier bilancio.
WITH base AS (
    SELECT COALESCE(codice_fiscale, 'NOME:' || nome_organizzazione) AS ente_key,
           anno_dati,
           COALESCE(provincia, 'ND') AS provincia,
           bilancio_entrate,
           is_bilancio_outlier
    FROM clean_input
)
SELECT
    anno_dati AS anno,
    provincia,
    COUNT(DISTINCT ente_key) AS n_org,
    ROUND(SUM(bilancio_entrate) FILTER (WHERE NOT COALESCE(is_bilancio_outlier, FALSE)), 0) AS entrate_tot_eur,
    COUNT(*) FILTER (WHERE COALESCE(is_bilancio_outlier, FALSE)) AS n_org_outlier
FROM base
GROUP BY anno_dati, provincia
ORDER BY anno, entrate_tot_eur DESC NULLS LAST
