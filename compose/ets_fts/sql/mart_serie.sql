-- mart_serie.sql — ETS + FTS: serie annuale dei grant UE
-- Grano: anno.
SELECT
    anno,
    COUNT(*) AS n_grant,
    COUNT(DISTINCT codice_fiscale) AS n_ets,
    ROUND(SUM(importo), 0) AS importo_totale_eur,
    COUNT(*) FILTER (WHERE importo = 0) AS n_grant_zero
FROM clean_input
GROUP BY anno
ORDER BY anno
