-- mart_forma.sql — Open Cooperazione: per anno e forma giuridica
-- Grano: (anno_dati, forma_giuridica). Importi esclusi outlier bilancio.
WITH base AS (
    SELECT
        anno_dati,
        forma_giuridica,
        COALESCE(codice_fiscale, 'NOME:' || nome_organizzazione) AS ente_key,
        bilancio_entrate,
        is_bilancio_outlier
    FROM clean_input
),
agg AS (
    SELECT
        anno_dati,
        forma_giuridica,
        COUNT(DISTINCT ente_key) AS n_org,
        SUM(bilancio_entrate) FILTER (WHERE NOT COALESCE(is_bilancio_outlier, FALSE)) AS entrate
    FROM base
    GROUP BY anno_dati, forma_giuridica
)
SELECT
    anno_dati AS anno,
    forma_giuridica,
    n_org,
    ROUND(entrate, 0) AS entrate_tot_eur,
    ROUND(entrate * 100.0 / NULLIF(SUM(entrate) OVER (PARTITION BY anno_dati), 0), 2) AS quota_pct
FROM agg
ORDER BY anno, entrate DESC NULLS LAST
