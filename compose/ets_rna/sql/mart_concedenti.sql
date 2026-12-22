-- mart_concedenti.sql — ETS + RNA: aiuti per anno e soggetto concedente
-- Grano: (anno, soggetto_concedente).
WITH base AS (
    SELECT
        anno,
        soggetto_concedente,
        COUNT(*) AS n_concessioni,
        COUNT(DISTINCT codice_fiscale) AS n_ets,
        SUM(importo) AS importo
    FROM clean_input
    GROUP BY anno, soggetto_concedente
)
SELECT
    anno,
    soggetto_concedente,
    n_concessioni,
    n_ets,
    ROUND(importo, 0) AS importo_totale_eur,
    ROUND(importo * 100.0 / NULLIF(SUM(importo) OVER (PARTITION BY anno), 0), 2) AS quota_pct
FROM base
ORDER BY anno, importo DESC
