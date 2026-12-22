-- mart_serie.sql — Open Cooperazione: serie annuale (esclusi outlier bilancio)
-- Grano: anno_dati. Gli importi sommano solo righe con is_bilancio_outlier = false.
WITH base AS (
    SELECT
        anno_dati,
        COALESCE(codice_fiscale, 'NOME:' || nome_organizzazione) AS ente_key,
        codice_fiscale,
        bilancio_entrate,
        bilancio_uscite,
        is_bilancio_outlier,
        COALESCE(dipendenti_italia, 0) + COALESCE(dipendenti_estero, 0) AS dipendenti,
        volontari_totali,
        progetti_diretti,
        progetti_indiretti,
        beneficiari
    FROM clean_input
)
SELECT
    anno_dati AS anno,
    COUNT(DISTINCT ente_key) AS n_org,
    COUNT(DISTINCT codice_fiscale) AS n_con_cf,
    COUNT(*) FILTER (WHERE COALESCE(is_bilancio_outlier, FALSE)) AS n_org_outlier,
    ROUND(SUM(bilancio_entrate) FILTER (WHERE NOT COALESCE(is_bilancio_outlier, FALSE)), 0) AS entrate_tot_eur,
    ROUND(SUM(bilancio_uscite) FILTER (WHERE NOT COALESCE(is_bilancio_outlier, FALSE)), 0) AS uscite_tot_eur,
    ROUND(MEDIAN(bilancio_entrate) FILTER (WHERE NOT COALESCE(is_bilancio_outlier, FALSE)), 0) AS entrate_mediane_eur,
    SUM(dipendenti) FILTER (WHERE NOT COALESCE(is_bilancio_outlier, FALSE)) AS dipendenti_tot,
    SUM(volontari_totali) FILTER (WHERE NOT COALESCE(is_bilancio_outlier, FALSE)) AS volontari_tot,
    SUM(progetti_diretti) FILTER (WHERE NOT COALESCE(is_bilancio_outlier, FALSE)) AS progetti_diretti_tot,
    SUM(progetti_indiretti) FILTER (WHERE NOT COALESCE(is_bilancio_outlier, FALSE)) AS progetti_indiretti_tot,
    SUM(beneficiari) FILTER (WHERE NOT COALESCE(is_bilancio_outlier, FALSE)) AS beneficiari_tot
FROM base
GROUP BY anno_dati
ORDER BY anno
