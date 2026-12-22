-- mart_sezione.sql — ETS + 5x1000: per anno e sezione RUNTS
-- Grano: (anno, sezione). `quota_pct` è la quota dell'importo dell'anno.
WITH base AS (
    SELECT
        anno,
        COALESCE(sezione, 'Non specificata') AS sezione,
        COUNT(*) AS n_ets,
        SUM(importo) AS importo
    FROM clean_input
    GROUP BY 1, 2
)
SELECT
    anno,
    sezione,
    n_ets,
    ROUND(importo, 0) AS importo_totale_eur,
    ROUND(importo * 100.0 / NULLIF(SUM(importo) OVER (PARTITION BY anno), 0), 2) AS quota_pct
FROM base
ORDER BY anno, importo DESC
