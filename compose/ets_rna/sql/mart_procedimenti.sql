-- mart_procedimenti.sql — ETS + RNA: aiuti per anno e procedimento
-- Grano: (anno, procedimento).
WITH base AS (
    SELECT
        anno,
        procedimento,
        COUNT(*) AS n_concessioni,
        COUNT(DISTINCT codice_fiscale) AS n_ets,
        SUM(importo) AS importo
    FROM clean_input
    GROUP BY anno, procedimento
)
SELECT
    anno,
    procedimento,
    n_concessioni,
    n_ets,
    ROUND(importo, 0) AS importo_totale_eur,
    ROUND(importo * 100.0 / NULLIF(SUM(importo) OVER (PARTITION BY anno), 0), 2) AS quota_pct
FROM base
ORDER BY anno, importo DESC
