-- clean.sql — Compose RUNTS + ANAC (3 pezzi)
-- 1. Aggiudicazioni: CF + importo + stazione
-- 2. Partecipazioni: CF + conteggio gare
-- 3. Subappalti: CF + boolean
--
-- GRANO: una riga per (codice_fiscale, PROCEDURA).
--
-- `numero_gara` non è 1:1 col CIG: la stessa procedura può avere più CIG.
-- L'importo è `importo_complessivo_gara` (valore della procedura), esclusi gli
-- importi sospetti dei bandi. È un upper bound per le procedure multi-lotto
-- (`multi_lotto = true`), non "importo vinto dall'ETS".
-- `importo_aggiudicazione` resta come colonna di audit, mai sommata.
-- CF normalizzato (maiuscolo, senza punteggiatura, lettere conservate): la
-- stessa regola del join registry (`docs/join-registry.md`).

WITH
anagrafe AS (
    SELECT DISTINCT regexp_replace(upper(trim(codice_fiscale)), '[^0-9A-Z]', '', 'g') AS cf
    FROM read_parquet('{support.runts.clean}')
    WHERE codice_fiscale IS NOT NULL
      AND regexp_replace(upper(trim(codice_fiscale)), '[^0-9A-Z]', '', 'g') != ''
),

-- ── 1. Aggiudicazioni (CF + importo + dettagli) ─────────────────────
-- Colonne minime usate da mart/dashboard: `oggetto_lotto`, `descrizione_cpv`
-- e `settore` non sono letti da nessun consumer (a5d9612).
bandi AS (
    SELECT cig,
           numero_gara,
           n_lotti_componenti,
           importo_complessivo_gara,
           COALESCE(flag_importo_sospetto, FALSE) AS importo_sospetto,
           denominazione_amministrazione_appaltante,
           TIPO_APPALTO_RISERVATO,
           flag_pnrr
    FROM read_parquet({support.anac_bandi_gara.clean}, union_by_name=true)
),

-- Valore della procedura UNA volta. Gli importi sospetti dei bandi sono
-- esclusi (stessa regola dei mart ANAC): restano NULL, non zero.
procedura AS (
    SELECT COALESCE(NULLIF(TRIM(numero_gara), ''), 'cig:' || cig) AS procedura_id,
           max(importo_complessivo_gara) FILTER (WHERE NOT importo_sospetto) AS importo_procedura,
           max(n_lotti_componenti) AS n_lotti_max,
           count(*) AS n_cig_procedura
    FROM bandi
    GROUP BY 1
),

cig_procedura AS (
    SELECT DISTINCT cig,
           COALESCE(NULLIF(TRIM(numero_gara), ''), 'cig:' || cig) AS procedura_id
    FROM bandi
),

-- Tutti i vincitori dell'evento di aggiudicazione: il divisore non può contare
-- solo gli ETS.
vincitori AS (
    SELECT cig,
           id_aggiudicazione,
           count(DISTINCT codice_fiscale) AS n_vincitori
    FROM read_parquet('{support.anac_aggiudicatari.path}')
    WHERE codice_fiscale IS NOT NULL AND trim(codice_fiscale) <> ''
    GROUP BY 1, 2
),

-- Eventi di aggiudicazione con almeno un vincitore ETS, CF normalizzato.
ets_eventi AS (
    SELECT regexp_replace(upper(trim(a.codice_fiscale)), '[^0-9A-Z]', '', 'g') AS cf,
           a.cig,
           a.id_aggiudicazione,
           max(ag.data_aggiudicazione_definitiva) AS data_aggiudicazione,
           -- Importo di aggiudicazione: tenuto per audit, MAI sommato.
           max(ag.importo_aggiudicazione) FILTER (
               WHERE ag.importo_aggiudicazione > 0
                 AND ag.importo_aggiudicazione < 1000000000
           ) AS importo_aggiudicazione
    FROM read_parquet('{support.anac_aggiudicatari.path}') a
    JOIN read_parquet('{support.anac_aggiudicazioni.path}') ag
      -- Chiave ufficiale ANAC (Manuale §4): (cig, id_aggiudicazione).
      -- Il solo id non è univoco (sentinel -1 su centinaia di migliaia di righe).
      ON a.cig = ag.cig
     AND a.id_aggiudicazione = ag.id_aggiudicazione
    WHERE a.codice_fiscale IS NOT NULL AND trim(a.codice_fiscale) <> ''
      AND regexp_replace(upper(trim(a.codice_fiscale)), '[^0-9A-Z]', '', 'g')
          IN (SELECT cf FROM anagrafe)
      AND ag.importo_aggiudicazione > 0
      AND EXTRACT(YEAR FROM ag.data_aggiudicazione_definitiva) BETWEEN 2000 AND 2026
    GROUP BY 1, 2, 3
),

-- Attribuzione: una riga per (CF, procedura).
attribuzioni AS (
    SELECT e.cf AS codice_fiscale,
           COALESCE(p.procedura_id, 'cig:' || e.cig) AS procedura_id,
           count(DISTINCT e.cig) AS n_cig_vinti,
           max(e.data_aggiudicazione) AS data_max,
           max(e.importo_aggiudicazione) AS importo_aggiudicazione,
           max(v.n_vincitori) AS n_vincitori
    FROM ets_eventi e
    LEFT JOIN cig_procedura p USING (cig)
    LEFT JOIN vincitori v USING (cig, id_aggiudicazione)
    GROUP BY 1, 2
),

aggiudicazioni AS (
    SELECT a.codice_fiscale,
           EXTRACT(YEAR FROM a.data_max) AS anno,
           pr.importo_procedura AS importo,
           b.denominazione_amministrazione_appaltante AS stazione_appaltante,
           b.TIPO_APPALTO_RISERVATO AS appalto_riservato,
           b.flag_pnrr,
           -- Compatibilità: `n_part` resta ma vale i vincitori dell'evento.
           COALESCE(a.n_vincitori, 1) AS n_part,
           COALESCE(a.n_vincitori, 1) > 1 AS appalto_multiplo,
           a.procedura_id,
           a.n_cig_vinti,
           a.importo_aggiudicazione,
           COALESCE(pr.n_lotti_max, 1) > 1 OR COALESCE(pr.n_cig_procedura, 1) > 1 AS multi_lotto
    FROM attribuzioni a
    LEFT JOIN procedura pr USING (procedura_id)
    -- Attributi del bando: uno per procedura, scelto in modo deterministico.
    LEFT JOIN (
        SELECT DISTINCT ON (COALESCE(NULLIF(TRIM(numero_gara), ''), 'cig:' || cig))
               COALESCE(NULLIF(TRIM(numero_gara), ''), 'cig:' || cig) AS procedura_id,
               denominazione_amministrazione_appaltante,
               TIPO_APPALTO_RISERVATO,
               flag_pnrr
        FROM bandi
        ORDER BY COALESCE(NULLIF(TRIM(numero_gara), ''), 'cig:' || cig), cig
    ) b USING (procedura_id)
),

-- ── 2. Partecipazioni (CF + conteggio gare) ────────────────────────
partecipazioni AS (
    SELECT regexp_replace(upper(trim(codice_fiscale)), '[^0-9A-Z]', '', 'g') AS codice_fiscale,
           count(DISTINCT cig) AS n_gare
    FROM '{support.anac_partecipanti.path}'
    WHERE codice_fiscale IS NOT NULL AND trim(codice_fiscale) <> ''
      AND tipo_soggetto NOT ILIKE '%STAZIONE APPALTANTE%'
      AND regexp_replace(upper(trim(codice_fiscale)), '[^0-9A-Z]', '', 'g')
          IN (SELECT cf FROM anagrafe)
    GROUP BY 1
),

-- ── 3. Subappalti (CF + boolean) ───────────────────────────────────
subappalti AS (
    SELECT regexp_replace(upper(trim(cf_subappaltante)), '[^0-9A-Z]', '', 'g') AS codice_fiscale,
           EXTRACT(YEAR FROM data_autorizzazione) AS anno,
           0 AS importo
    FROM '{support.anac_subappalti.path}'
    WHERE cf_subappaltante IS NOT NULL AND trim(cf_subappaltante) <> ''
      AND EXTRACT(YEAR FROM data_autorizzazione) BETWEEN 2000 AND 2026
      AND regexp_replace(upper(trim(cf_subappaltante)), '[^0-9A-Z]', '', 'g')
          IN (SELECT cf FROM anagrafe)
)

-- Output: long format con fonte per distinguere i 3 pezzi
SELECT 'anac_aggiudicazione' AS fonte, codice_fiscale, anno, importo,
       stazione_appaltante, appalto_riservato, flag_pnrr,
       CAST(NULL AS BIGINT) AS n_gare, appalto_multiplo,
       n_part, procedura_id, n_cig_vinti, importo_aggiudicazione, multi_lotto
FROM aggiudicazioni
UNION ALL
SELECT 'anac_partecipazione', codice_fiscale, 2026, CAST(NULL AS DOUBLE), NULL, NULL, NULL,
       n_gare, FALSE, CAST(NULL AS BIGINT), CAST(NULL AS VARCHAR),
       CAST(NULL AS BIGINT), CAST(NULL AS DOUBLE), FALSE
FROM partecipazioni
UNION ALL
SELECT 'anac_subappalto', codice_fiscale, anno, importo, NULL, NULL, NULL,
       CAST(NULL AS BIGINT), FALSE, CAST(NULL AS BIGINT), CAST(NULL AS VARCHAR),
       CAST(NULL AS BIGINT), CAST(NULL AS DOUBLE), FALSE
FROM subappalti
