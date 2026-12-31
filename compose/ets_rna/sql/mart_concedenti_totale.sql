-- mart_concedenti_totale.sql — ETS + RNA: aiuti per soggetto concedente (tutti gli anni)
-- Grano: soggetto_concedente. Distinto dai mart per anno: il conteggio
-- beneficiari è DISTINCT sull'intero storico, non la somma dei distinti annui.
SELECT
    soggetto_concedente,
    COUNT(DISTINCT codice_fiscale) AS n_beneficiari,
    COUNT(*) AS n_concessioni,
    ROUND(SUM(importo), 0) AS importo_totale
FROM clean_input
WHERE soggetto_concedente IS NOT NULL
  AND soggetto_concedente != ''
GROUP BY soggetto_concedente
ORDER BY importo_totale DESC
