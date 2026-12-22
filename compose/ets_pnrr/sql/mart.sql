-- mart.sql — ETS + PNRR: profilo per soggetto attuatore
WITH anagrafe AS (
    SELECT codice_fiscale, denominazione, sezione, provincia
    FROM '{support.runts.clean}'
),
agg AS (
    SELECT
        codice_fiscale,
        COUNT(*) AS n_progetti,
        ROUND(SUM(importo), 0) AS importo_totale
    FROM clean_input
    GROUP BY codice_fiscale
)
SELECT
    a.codice_fiscale,
    a.denominazione,
    a.sezione,
    a.provincia,
    g.n_progetti,
    g.importo_totale
FROM agg g
LEFT JOIN anagrafe a USING (codice_fiscale)
ORDER BY g.importo_totale DESC
