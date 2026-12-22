-- mart.sql — ETS + MEF: profilo patrimonio per beneficiario
WITH anagrafe AS (
    SELECT codice_fiscale, denominazione, sezione, provincia
    FROM '{support.runts.clean}'
),
agg AS (
    SELECT
        codice_fiscale,
        COUNT(*) AS n_immobili,
        COALESCE(ROUND(SUM(importo), 0), 0) AS canone_totale
    FROM clean_input
    GROUP BY codice_fiscale
)
SELECT
    a.codice_fiscale,
    a.denominazione,
    a.sezione,
    a.provincia,
    g.n_immobili,
    g.canone_totale
FROM agg g
LEFT JOIN anagrafe a USING (codice_fiscale)
ORDER BY g.canone_totale DESC
