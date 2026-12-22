-- mart_capacita.sql — ETS per classe di capacità progettuale (euristica dichiarata)
-- Grano: capacita_progettuale. Stessa regola di ets_unified/mart_ets e ets_comuni.

WITH
anagrafe AS (
    SELECT codice_fiscale, sezione
    FROM '{support.runts.clean}'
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
        SUM(CASE WHEN fonte = 'anac_aggiudicazione' THEN importo END) AS importo_appalti,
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
    LEFT JOIN fatti_pivot f ON a.codice_fiscale = f.cf
    LEFT JOIN coesione c ON a.codice_fiscale = c.codice_fiscale
)
SELECT
    capacita_progettuale,
    COUNT(*) AS ets_tot,
    ROUND(COUNT(*) * 100.0 / NULLIF(SUM(COUNT(*)) OVER (), 0), 2) AS quota_pct,
    COUNT(*) FILTER (WHERE anni_5x1000 > 0) AS con_5x1000,
    COUNT(*) FILTER (WHERE progetti_ue > 0) AS con_grant_ue,
    COUNT(*) FILTER (WHERE progetti_aiuti_stato > 0) AS con_aiuti_stato,
    COUNT(*) FILTER (WHERE progetti_pnrr > 0) AS con_pnrr,
    COUNT(*) FILTER (WHERE numero_appalti > 0) AS con_appalti,
    COUNT(*) FILTER (WHERE ha_progetti_coesione) AS con_coesione
FROM unificato
GROUP BY capacita_progettuale
ORDER BY ets_tot DESC
