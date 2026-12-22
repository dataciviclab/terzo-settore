-- mart_runts_province.sql — ETS iscritti per provincia (sigla)
-- Grano: provincia. Include nome provincia e regione da comuni_master.
-- I codici storici sardi (VS, OG, CI, OT) non sono più in comuni_master: li
-- attribuiamo a Sardegna.

WITH master AS (
    SELECT DISTINCT
        upper(sigla_provincia) AS provincia,
        provincia AS provincia_nome,
        regione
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
)
SELECT
    b.provincia,
    COALESCE(m.provincia_nome, b.provincia) AS provincia_nome,
    COALESCE(m.regione,
             CASE WHEN b.provincia IN ('VS', 'OG', 'CI', 'OT') THEN 'Sardegna' END,
             'Non assegnata') AS regione,
    b.enti,
    b.ets_5x1000,
    ROUND(b.enti * 100.0 / NULLIF(SUM(b.enti) OVER (), 0), 2) AS quota_pct
FROM base b
LEFT JOIN master m USING (provincia)
ORDER BY b.enti DESC
