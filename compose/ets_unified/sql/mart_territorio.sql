-- mart_territorio.sql — ETS per regione e provincia (con livello esplicito)
-- Grano: livello ('regione'|'provincia') × regione × provincia.
-- Per una mappa: filtrare `livello = 'regione'` o `'provincia'` (non sommare i due livelli).
-- La capacità usa la stessa regola euristica di ets_unified/mart_ets e ets_comuni.

WITH
anagrafe AS (
    SELECT codice_fiscale, sezione, upper(trim(provincia)) AS provincia
    FROM '{support.runts.clean}'
),
province_map AS (
    SELECT DISTINCT
        upper(sigla_provincia) AS provincia,
        provincia AS provincia_nome,
        regione
    FROM '{support.comuni_master.path}'
    WHERE sigla_provincia IS NOT NULL AND trim(sigla_provincia) <> ''
),
coesione AS (
    SELECT codice_fiscale,
           COALESCE(ha_progetti_coesione, FALSE) AS ha_progetti_coesione,
           COALESCE(n_progetti_coesione, 0) AS n_progetti_coesione
    FROM '{support.ets_opencoesione.mart.ets_coesione}'
),
fatti_pivot AS (
    SELECT cf,
        COUNT(CASE WHEN fonte = 'anac_aggiudicazione' THEN 1 END) AS numero_appalti,
        SUM(CASE WHEN fonte = 'grant_ue' THEN importo END) AS importo_ue,
        SUM(CASE WHEN fonte = 'aiuto_stato' THEN importo END) AS importo_aiuti_stato,
        SUM(CASE WHEN fonte = 'pnrr' THEN importo END) AS importo_pnrr,
        COUNT(CASE WHEN fonte = '5x1000' THEN 1 END) AS anni_5x1000,
        MAX(CASE WHEN fonte = '5x1000' AND anno = 2025 THEN importo END) AS importo_5x1000_2025,
        COUNT(CASE WHEN fonte = 'grant_ue' THEN 1 END) AS progetti_ue,
        COUNT(CASE WHEN fonte = 'aiuto_stato' THEN 1 END) AS progetti_aiuti_stato,
        COUNT(CASE WHEN fonte = 'pnrr' THEN 1 END) AS progetti_pnrr
    FROM clean_input
    GROUP BY cf
),
unificato AS (
    SELECT
        a.codice_fiscale,
        a.sezione,
        COALESCE(a.provincia, 'ND') AS provincia,
        COALESCE(pm.provincia_nome, a.provincia, 'Non assegnata') AS provincia_nome,
        COALESCE(pm.regione,
                 CASE WHEN a.provincia IN ('VS', 'OG', 'CI', 'OT') THEN 'Sardegna' END,
                 'Non assegnata') AS regione,
        COALESCE(f.numero_appalti, 0) AS numero_appalti,
        COALESCE(f.progetti_ue, 0) AS progetti_ue,
        COALESCE(f.progetti_aiuti_stato, 0) AS progetti_aiuti_stato,
        COALESCE(f.progetti_pnrr, 0) AS progetti_pnrr,
        COALESCE(f.importo_ue, 0) AS importo_ue,
        COALESCE(f.importo_aiuti_stato, 0) AS importo_aiuti_stato,
        COALESCE(f.importo_pnrr, 0) AS importo_pnrr,
        COALESCE(f.anni_5x1000, 0) AS anni_5x1000,
        COALESCE(f.importo_5x1000_2025, 0) AS importo_5x1000_2025,
        COALESCE(c.ha_progetti_coesione, FALSE) AS ha_progetti_coesione,
        COALESCE(c.n_progetti_coesione, 0) AS n_progetti_coesione,
        CASE
            WHEN COALESCE(f.importo_ue, 0) > 0 THEN 'alta'
            WHEN COALESCE(f.numero_appalti, 0) >= 10 THEN 'alta'
            WHEN COALESCE(f.importo_aiuti_stato, 0) > 0 THEN 'medio-alta'
            WHEN COALESCE(f.importo_pnrr, 0) > 0 THEN 'medio-alta'
            WHEN COALESCE(c.n_progetti_coesione, 0) >= 3 THEN 'medio-alta'
            WHEN COALESCE(f.numero_appalti, 0) >= 3 THEN 'medio-alta'
            WHEN COALESCE(f.importo_5x1000_2025, 0) > 10000 THEN 'media'
            WHEN COALESCE(f.anni_5x1000, 0) >= 3 AND COALESCE(f.importo_5x1000_2025, 0) > 0 THEN 'media'
            WHEN COALESCE(f.numero_appalti, 0) >= 1 THEN 'media'
            WHEN COALESCE(c.n_progetti_coesione, 0) >= 1 THEN 'media'
            WHEN COALESCE(f.importo_5x1000_2025, 0) > 0 THEN 'base'
            WHEN a.sezione = 'IMPRESE SOCIALI' THEN 'base'
            ELSE 'sconosciuta'
        END AS capacita_progettuale
    FROM anagrafe a
    LEFT JOIN province_map pm ON a.provincia = pm.provincia
    LEFT JOIN fatti_pivot f ON a.codice_fiscale = f.cf
    LEFT JOIN coesione c ON a.codice_fiscale = c.codice_fiscale
),
per_livello AS (
    SELECT
        'regione' AS livello,
        regione,
        CAST(NULL AS VARCHAR) AS provincia,
        CAST(NULL AS VARCHAR) AS provincia_nome,
        COUNT(*) AS ets_tot,
        COUNT(*) FILTER (WHERE capacita_progettuale IN ('alta', 'medio-alta', 'media')) AS ets_matchabili,
        COUNT(*) FILTER (WHERE capacita_progettuale = 'alta') AS capacita_alta,
        COUNT(*) FILTER (WHERE capacita_progettuale = 'sconosciuta') AS ets_sconosciuti,
        COUNT(*) FILTER (WHERE anni_5x1000 > 0) AS con_5x1000,
        COUNT(*) FILTER (WHERE progetti_ue > 0) AS con_grant_ue,
        COUNT(*) FILTER (WHERE progetti_aiuti_stato > 0) AS con_aiuti_stato,
        COUNT(*) FILTER (WHERE progetti_pnrr > 0) AS con_pnrr,
        COUNT(*) FILTER (WHERE numero_appalti > 0) AS con_appalti,
        COUNT(*) FILTER (WHERE ha_progetti_coesione) AS con_coesione
    FROM unificato
    GROUP BY regione
    UNION ALL
    SELECT
        'provincia' AS livello,
        regione,
        provincia,
        provincia_nome,
        COUNT(*) AS ets_tot,
        COUNT(*) FILTER (WHERE capacita_progettuale IN ('alta', 'medio-alta', 'media')) AS ets_matchabili,
        COUNT(*) FILTER (WHERE capacita_progettuale = 'alta') AS capacita_alta,
        COUNT(*) FILTER (WHERE capacita_progettuale = 'sconosciuta') AS ets_sconosciuti,
        COUNT(*) FILTER (WHERE anni_5x1000 > 0) AS con_5x1000,
        COUNT(*) FILTER (WHERE progetti_ue > 0) AS con_grant_ue,
        COUNT(*) FILTER (WHERE progetti_aiuti_stato > 0) AS con_aiuti_stato,
        COUNT(*) FILTER (WHERE progetti_pnrr > 0) AS con_pnrr,
        COUNT(*) FILTER (WHERE numero_appalti > 0) AS con_appalti,
        COUNT(*) FILTER (WHERE ha_progetti_coesione) AS con_coesione
    FROM unificato
    GROUP BY regione, provincia, provincia_nome
)
SELECT
    livello,
    regione,
    provincia,
    provincia_nome,
    ets_tot,
    ets_matchabili,
    capacita_alta,
    ets_sconosciuti,
    con_5x1000,
    con_grant_ue,
    con_aiuti_stato,
    con_pnrr,
    con_appalti,
    con_coesione,
    ROUND(ets_tot * 100.0 / NULLIF(SUM(ets_tot) OVER (PARTITION BY livello), 0), 2) AS quota_pct
FROM per_livello
ORDER BY livello, ets_tot DESC
