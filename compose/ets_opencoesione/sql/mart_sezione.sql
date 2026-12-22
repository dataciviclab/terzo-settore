-- mart_sezione.sql — ETS + OpenCoesione: per sezione RUNTS
-- Grano: sezione (NULL → Non specificata).
WITH base AS (
    SELECT
        COALESCE(sezione, 'Non specificata') AS sezione,
        COUNT(*) AS ets_tot,
        COUNT(*) FILTER (WHERE ha_progetti_coesione) AS ets_con_progetti,
        SUM(n_progetti_coesione) AS n_progetti,
        SUM(n_temi_coesione) AS n_temi,
        COUNT(*) FILTER (WHERE n_progetti_coesione >= 10) AS ets_fascia_alto,
        COUNT(*) FILTER (WHERE n_progetti_coesione >= 3 AND n_progetti_coesione < 10) AS ets_fascia_medio,
        COUNT(*) FILTER (WHERE n_progetti_coesione >= 1 AND n_progetti_coesione < 3) AS ets_fascia_basso
    FROM clean_input
    GROUP BY 1
)
SELECT
    sezione,
    ets_tot,
    ets_con_progetti,
    n_progetti,
    n_temi,
    ets_fascia_alto,
    ets_fascia_medio,
    ets_fascia_basso,
    ROUND(ets_con_progetti * 100.0 / NULLIF(SUM(ets_con_progetti) OVER (), 0), 2)
        AS quota_progetti_pct
FROM base
ORDER BY n_progetti DESC, ets_con_progetti DESC
