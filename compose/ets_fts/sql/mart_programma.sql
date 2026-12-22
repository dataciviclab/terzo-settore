-- mart_programma.sql — ETS + FTS: grant per anno e programma UE
-- Grano: (anno, nome_programma).
WITH base AS (
    SELECT
        anno,
        COALESCE(nome_programma, 'Non specificato') AS nome_programma,
        COUNT(*) AS n_grant,
        COUNT(DISTINCT codice_fiscale) AS n_ets,
        SUM(importo) AS importo
    FROM clean_input
    GROUP BY 1, 2
)
SELECT
    anno,
    nome_programma,
    n_grant,
    n_ets,
    ROUND(importo, 0) AS importo_totale_eur,
    ROUND(importo * 100.0 / NULLIF(SUM(importo) OVER (PARTITION BY anno), 0), 2) AS quota_pct
FROM base
ORDER BY anno, importo DESC
