-- mart_territorio.sql — ETS + OpenCoesione: per regione e provincia
-- Grano: livello ('regione'|'provincia') × regione × provincia.
-- Per mappa/ranking filtrare il livello, non sommare i livelli tra loro.
-- La provincia viene da RUNTS; regione e nome provincia da comuni_master.
WITH master AS (
    SELECT DISTINCT
        upper(sigla_provincia) AS provincia,
        provincia AS provincia_nome,
        regione
    FROM read_parquet('{support.comuni_master.path}')
    WHERE sigla_provincia IS NOT NULL AND trim(sigla_provincia) <> ''
),
base AS (
    SELECT
        COALESCE(upper(c.provincia), 'ND') AS provincia,
        COALESCE(m.provincia_nome, c.provincia, 'Non assegnata') AS provincia_nome,
        COALESCE(m.regione,
                 CASE WHEN upper(c.provincia) IN ('VS', 'OG', 'CI', 'OT') THEN 'Sardegna' END,
                 'Non assegnata') AS regione,
        c.ha_progetti_coesione,
        c.n_progetti_coesione,
        c.n_temi_coesione,
        CASE
            WHEN c.n_progetti_coesione >= 10 THEN 'alto'
            WHEN c.n_progetti_coesione >= 3 THEN 'medio'
            WHEN c.n_progetti_coesione >= 1 THEN 'basso'
            ELSE 'nessuno'
        END AS fascia_coesione
    FROM clean_input c
    LEFT JOIN master m ON upper(COALESCE(c.provincia, 'ND')) = m.provincia
),
per_livello AS (
    SELECT
        'regione' AS livello,
        regione,
        CAST(NULL AS VARCHAR) AS provincia,
        CAST(NULL AS VARCHAR) AS provincia_nome,
        COUNT(*) AS ets_tot,
        COUNT(*) FILTER (WHERE ha_progetti_coesione) AS ets_con_progetti,
        SUM(n_progetti_coesione) AS n_progetti,
        SUM(n_temi_coesione) AS n_temi,
        COUNT(*) FILTER (WHERE fascia_coesione = 'alto') AS ets_fascia_alto,
        COUNT(*) FILTER (WHERE fascia_coesione = 'medio') AS ets_fascia_medio,
        COUNT(*) FILTER (WHERE fascia_coesione = 'basso') AS ets_fascia_basso
    FROM base
    GROUP BY regione
    UNION ALL
    SELECT
        'provincia' AS livello,
        regione,
        provincia,
        provincia_nome,
        COUNT(*) AS ets_tot,
        COUNT(*) FILTER (WHERE ha_progetti_coesione) AS ets_con_progetti,
        SUM(n_progetti_coesione) AS n_progetti,
        SUM(n_temi_coesione) AS n_temi,
        COUNT(*) FILTER (WHERE fascia_coesione = 'alto') AS ets_fascia_alto,
        COUNT(*) FILTER (WHERE fascia_coesione = 'medio') AS ets_fascia_medio,
        COUNT(*) FILTER (WHERE fascia_coesione = 'basso') AS ets_fascia_basso
    FROM base
    GROUP BY regione, provincia, provincia_nome
)
SELECT
    livello,
    regione,
    provincia,
    provincia_nome,
    ets_tot,
    ets_con_progetti,
    n_progetti,
    n_temi,
    ets_fascia_alto,
    ets_fascia_medio,
    ets_fascia_basso,
    ROUND(ets_con_progetti * 100.0 / NULLIF(SUM(ets_con_progetti) OVER (PARTITION BY livello), 0), 2)
        AS quota_progetti_pct
FROM per_livello
ORDER BY livello, n_progetti DESC
