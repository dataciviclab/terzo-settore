-- mart_missione.sql — ETS + PNRR: progetti per missione/programma
-- Grano: (anno, missione, programma). Anno costante 2026 (snapshot).
WITH base AS (
    SELECT
        anno,
        missione,
        descrizione_missione,
        programma,
        COUNT(*) AS n_progetti,
        COUNT(DISTINCT codice_fiscale) AS n_ets,
        SUM(importo) AS importo
    FROM clean_input
    GROUP BY 1, 2, 3, 4
)
SELECT
    anno,
    missione,
    descrizione_missione,
    programma,
    n_progetti,
    n_ets,
    ROUND(importo, 0) AS importo_totale_eur,
    ROUND(importo * 100.0 / NULLIF(SUM(importo) OVER (PARTITION BY anno), 0), 2) AS quota_pct
FROM base
ORDER BY anno, importo DESC
