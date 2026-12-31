-- mart_procedimenti_totale.sql — ETS + RNA: aiuti per procedimento (tutti gli anni)
-- Grano: procedimento. Beneficiari DISTINCT sull'intero storico.
SELECT
    COALESCE(procedimento, 'Non specificato') AS procedimento,
    COUNT(DISTINCT codice_fiscale) AS n_beneficiari,
    COUNT(*) AS n_concessioni,
    ROUND(SUM(importo), 0) AS importo_totale
FROM clean_input
GROUP BY 1
ORDER BY importo_totale DESC
