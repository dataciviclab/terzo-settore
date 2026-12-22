-- mart_serie.sql — ETS + RNA: serie annuale degli aiuti di Stato
-- Grano: anno. Il conteggio righe può includere duplicati identici di fonte.
SELECT
    anno,
    COUNT(*) AS n_concessioni,
    COUNT(DISTINCT codice_fiscale) AS n_ets,
    ROUND(SUM(importo), 0) AS importo_totale_eur,
    ROUND(AVG(importo), 0) AS importo_medio_eur,
    COUNT(*) FILTER (WHERE importo = 0) AS n_concessioni_zero
FROM clean_input
GROUP BY anno
ORDER BY anno
