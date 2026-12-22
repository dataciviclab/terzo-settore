-- mart_tipologia.sql — ETS + MEF: per anno e tipologia di bene
-- Grano: (anno, tipologia_bene). Canone NULL conservato e ignorato nelle somme.
WITH base AS (
    SELECT
        anno,
        COALESCE(tipologia_bene, 'Non specificata') AS tipologia_bene,
        COUNT(*) AS n_detenzioni,
        COUNT(DISTINCT codice_fiscale) AS n_ets,
        COUNT(*) FILTER (WHERE importo IS NULL) AS n_canone_null,
        COUNT(*) FILTER (WHERE importo IS NOT NULL) AS n_canone_valorizzato,
        SUM(importo) AS canone
    FROM clean_input
    GROUP BY 1, 2
)
SELECT
    anno,
    tipologia_bene,
    n_detenzioni,
    n_ets,
    n_canone_null,
    COALESCE(ROUND(canone, 0), 0) AS canone_totale_eur,
    ROUND(canone / NULLIF(n_canone_valorizzato, 0), 0) AS canone_medio_eur
FROM base
ORDER BY anno, n_detenzioni DESC
