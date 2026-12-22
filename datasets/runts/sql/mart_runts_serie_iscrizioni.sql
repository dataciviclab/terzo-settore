-- mart_runts_serie_iscrizioni.sql — Iscrizioni per anno (snapshot corrente)
-- Grano: anno di data_iscrizione. Dal 2022 (avvio RUNTS); 2026 è parziale.
-- Attenzione: è la fotografia degli iscritti attuali, non un saldo ingressi/uscite.

SELECT
    EXTRACT(YEAR FROM data_iscrizione)::INTEGER AS anno,
    COUNT(*) AS enti,
    ROUND(COUNT(*) * 100.0 / NULLIF(SUM(COUNT(*)) OVER (), 0), 2) AS quota_pct
FROM clean_input
WHERE data_iscrizione IS NOT NULL
  AND EXTRACT(YEAR FROM data_iscrizione) >= 2022
GROUP BY 1
ORDER BY anno
