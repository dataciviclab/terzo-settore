-- mart_runts_regioni.sql — ETS iscritti per regione
-- Grano: regione. Deriva da provincia -> regione di comuni_master.
-- I codici storici sardi (VS, OG, CI, OT) sono attribuiti a Sardegna.

WITH master AS (
    SELECT DISTINCT upper(sigla_provincia) AS provincia, regione
    FROM read_parquet('{support.comuni_master.path}')
    WHERE sigla_provincia IS NOT NULL AND trim(sigla_provincia) <> ''
),
base AS (
    SELECT
        upper(provincia) AS provincia,
        COUNT(*) AS enti,
        COUNT(*) FILTER (WHERE upper(COALESCE(flag_5x1000, '')) = 'SI') AS ets_5x1000
    FROM clean_input
    WHERE provincia IS NOT NULL AND trim(provincia) <> ''
    GROUP BY 1
),
joined AS (
    SELECT
        COALESCE(m.regione,
                 CASE WHEN b.provincia IN ('VS', 'OG', 'CI', 'OT') THEN 'Sardegna' END,
                 'Non assegnata') AS regione,
        COUNT(*) AS province,
        SUM(b.enti) AS enti,
        SUM(b.ets_5x1000) AS ets_5x1000
    FROM base b
    LEFT JOIN master m USING (provincia)
    GROUP BY 1
)
SELECT
    regione,
    province,
    enti,
    ets_5x1000,
    ROUND(enti * 100.0 / NULLIF(SUM(enti) OVER (), 0), 2) AS quota_pct
FROM joined
ORDER BY enti DESC
