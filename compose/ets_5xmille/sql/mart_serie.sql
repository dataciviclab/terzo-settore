-- mart_serie.sql — ETS + 5x1000: serie annuale
-- Grano: anno. `n_ets` conta CF con almeno una riga (anche importo NULL);
-- `n_ets_con_importo` quelli con importo valorizzato.
SELECT
    anno,
    COUNT(*) AS n_ets,
    COUNT(*) FILTER (WHERE importo IS NOT NULL) AS n_ets_con_importo,
    ROUND(SUM(importo), 0) AS importo_totale_eur,
    ROUND(AVG(importo), 0) AS importo_medio_eur,
    ROUND(MEDIAN(importo), 0) AS importo_mediano_eur,
    COUNT(*) FILTER (WHERE importo IS NULL) AS n_importi_null
FROM clean_input
GROUP BY anno
ORDER BY anno
