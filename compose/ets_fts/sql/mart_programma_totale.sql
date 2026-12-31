-- mart_programma_totale.sql — ETS + FTS: grant per programma UE (tutti gli anni)
-- Grano: nome_programma. Beneficiari DISTINCT sull'intero storico.
SELECT
    nome_programma,
    COUNT(DISTINCT codice_fiscale) AS n_ets,
    COUNT(*) AS n_grant,
    ROUND(SUM(importo), 0) AS importo_totale_eur
FROM clean_input
WHERE nome_programma IS NOT NULL
  AND nome_programma != ''
GROUP BY nome_programma
ORDER BY importo_totale_eur DESC
