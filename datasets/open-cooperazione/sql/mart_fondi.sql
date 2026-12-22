-- mart_fondi.sql — Open Cooperazione: composizione fondi per anno
-- Grano: (anno_dati, fonte). Esclude le righe con outlier bilancio.
WITH base AS (
    SELECT
        anno_dati,
        fondi_istituzionali,
        fondi_privati,
        fondi_aziende,
        fondi_fondazioni,
        fondi_chiese,
        fondi_5x1000
    FROM clean_input
    WHERE NOT COALESCE(is_bilancio_outlier, FALSE)
),
unpivoted AS (
    SELECT anno_dati, 'fondi_istituzionali' AS fonte, fondi_istituzionali AS importo FROM base
    UNION ALL SELECT anno_dati, 'fondi_privati', fondi_privati FROM base
    UNION ALL SELECT anno_dati, 'fondi_aziende', fondi_aziende FROM base
    UNION ALL SELECT anno_dati, 'fondi_fondazioni', fondi_fondazioni FROM base
    UNION ALL SELECT anno_dati, 'fondi_chiese', fondi_chiese FROM base
    UNION ALL SELECT anno_dati, 'fondi_5x1000', fondi_5x1000 FROM base
),
agg AS (
    SELECT anno_dati, fonte, SUM(importo) AS importo
    FROM unpivoted
    GROUP BY anno_dati, fonte
)
SELECT
    anno_dati AS anno,
    fonte,
    ROUND(importo, 0) AS importo_totale_eur,
    ROUND(importo * 100.0 / NULLIF(SUM(importo) OVER (PARTITION BY anno_dati), 0), 2) AS quota_pct
FROM agg
ORDER BY anno, importo DESC NULLS LAST
