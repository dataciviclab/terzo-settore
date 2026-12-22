-- mart_ets.sql — Profilo ETS unificato (pivottato)
-- Consuma clean_input (fatti_ets long: cf, fonte, anno, importo) + RUNTS + geografia.
-- Output: una riga per ETS con tutti gli indicatori di capacita.

WITH
anagrafe AS (
    SELECT codice_fiscale, denominazione, sezione, comune, provincia, data_iscrizione
    FROM '{support.runts.clean}'
),

fatti_pivot AS (
    SELECT cf,
        -- 5x1000
        COUNT(CASE WHEN fonte = '5x1000' THEN 1 END) as anni_5x1000,
        SUM(CASE WHEN fonte = '5x1000' THEN importo END) as importo_5x1000_totale,
        MAX(CASE WHEN fonte = '5x1000' AND anno = 2025 THEN importo END) as importo_5x1000_2025,

        -- Grant UE
        COUNT(CASE WHEN fonte = 'grant_ue' THEN 1 END) as progetti_ue,
        SUM(CASE WHEN fonte = 'grant_ue' THEN importo END) as importo_ue,

        -- Aiuti di Stato
        COUNT(CASE WHEN fonte = 'aiuto_stato' THEN 1 END) as progetti_aiuti_stato,
        SUM(CASE WHEN fonte = 'aiuto_stato' THEN importo END) as importo_aiuti_stato,

        -- PNRR
        COUNT(CASE WHEN fonte = 'pnrr' THEN 1 END) as progetti_pnrr,
        SUM(CASE WHEN fonte = 'pnrr' THEN importo END) as importo_pnrr,

        -- Appalti pubblici ANAC (aggregati)
        COUNT(CASE WHEN fonte = 'anac_aggiudicazione' THEN 1 END) as numero_appalti,
        SUM(CASE WHEN fonte = 'anac_aggiudicazione' THEN importo END) as importo_appalti,

        -- Partecipazioni a gare (fonte long: 'partecipazione')
        SUM(CASE WHEN fonte = 'partecipazione' THEN importo END) as gare_partecipate,

        -- Subappalti (fonte long: 'subappalto')
        COUNT(CASE WHEN fonte = 'subappalto' THEN 1 END) as subappalti,

        -- Patrimonio immobiliare pubblico
        COUNT(CASE WHEN fonte = 'patrimonio' THEN 1 END) as patrimonio_immobili,
        SUM(CASE WHEN fonte = 'patrimonio' THEN importo END) as canone_totale

    FROM clean_input
    GROUP BY cf
),

geo AS (
    -- Normalizza accenti/apici: RUNTS può avere FORLI' / CITTA' DI CASTELLO
    -- mentre comuni_master ha Forlì / Città di Castello.
    SELECT lower(replace(strip_accents(denominazione), '''', '')) as comune_norm,
           codice_istat, sigla_provincia, provincia as nome_provincia, regione
    FROM '{support.comuni_master.path}'
),

-- Coesione non entra nel fatto lungo (il suo dato non è un importo:
-- `importo` sarebbe 0 e si perderebbero progetti e temi). Si legge il profilo
-- gia' aggregato, 1 riga per CF, e si join-a direttamente sull'anagrafe.
coesione AS (
    SELECT codice_fiscale,
           COALESCE(ha_progetti_coesione, FALSE) as ha_progetti_coesione,
           COALESCE(n_progetti_coesione, 0) as n_progetti_coesione,
           COALESCE(n_temi_coesione, 0) as n_temi_coesione,
           COALESCE(max_progetto_coesione, 0) as max_progetto_coesione,
           COALESCE(temi_coesione, '') as temi_coesione,
           COALESCE(fascia_coesione, 'nessuno') as fascia_coesione
    FROM '{support.ets_opencoesione.mart.ets_coesione}'
)

SELECT
    a.codice_fiscale,
    a.denominazione,
    a.sezione,
    a.comune,
    cm.codice_istat,
    COALESCE(cm.sigla_provincia, a.provincia) as provincia,
    cm.regione,
    a.data_iscrizione,

    CASE WHEN COALESCE(importo_5x1000_2025, 0) > 0 THEN TRUE ELSE FALSE END as ha_5x1000,
    importo_5x1000_2025,
    COALESCE(importo_5x1000_totale, 0) as importo_5x1000_totale,
    COALESCE(anni_5x1000, 0) as anni_5x1000,
    regexp_matches(lower(a.denominazione), '(asd|associazione sportiva|società sportiva|sportiva dilettantistica|polisportiva)') as ha_sport_in_denominazione,

    CASE WHEN COALESCE(importo_ue, 0) > 0 THEN TRUE ELSE FALSE END as ha_finanziamenti_ue,
    COALESCE(progetti_ue, 0) as progetti_ue,
    COALESCE(importo_ue, 0) as importo_ue,

    CASE WHEN COALESCE(importo_aiuti_stato, 0) > 0 THEN TRUE ELSE FALSE END as ha_aiuti_stato,
    COALESCE(progetti_aiuti_stato, 0) as progetti_aiuti_stato,
    COALESCE(importo_aiuti_stato, 0) as importo_aiuti_stato,

    CASE WHEN COALESCE(importo_pnrr, 0) > 0 THEN TRUE ELSE FALSE END as ha_progetti_pnrr,
    COALESCE(progetti_pnrr, 0) as progetti_pnrr,
    COALESCE(importo_pnrr, 0) as importo_pnrr,

    CASE WHEN COALESCE(importo_appalti, 0) > 0 THEN TRUE ELSE FALSE END as ha_appalti_pubblici,
    COALESCE(numero_appalti, 0) as numero_appalti,
    COALESCE(importo_appalti, 0) as importo_appalti,
    COALESCE(subappalti, 0) as subappalti,
    COALESCE(patrimonio_immobili, 0) as patrimonio_immobili,
    COALESCE(canone_totale, 0) as canone_totale,

    CASE WHEN COALESCE(gare_partecipate, 0) > 0 THEN TRUE ELSE FALSE END as ha_partecipato_gare,
    COALESCE(gare_partecipate, 0) as gare_partecipate,

    COALESCE(co.ha_progetti_coesione, FALSE) as ha_progetti_coesione,
    COALESCE(co.n_progetti_coesione, 0) as n_progetti_coesione,
    COALESCE(co.n_temi_coesione, 0) as n_temi_coesione,
    COALESCE(co.max_progetto_coesione, 0) as max_progetto_coesione,
    COALESCE(co.temi_coesione, '') as temi_coesione,
    COALESCE(co.fascia_coesione, 'nessuno') as fascia_coesione,

    CASE
        WHEN COALESCE(importo_ue, 0) > 0 THEN 'alta'
        WHEN COALESCE(numero_appalti, 0) >= 10 THEN 'alta'
        WHEN COALESCE(importo_aiuti_stato, 0) > 0 THEN 'medio-alta'
        WHEN COALESCE(importo_pnrr, 0) > 0 THEN 'medio-alta'
        WHEN COALESCE(co.n_progetti_coesione, 0) >= 3 THEN 'medio-alta'
        WHEN COALESCE(numero_appalti, 0) >= 3 THEN 'medio-alta'
        WHEN COALESCE(importo_5x1000_2025, 0) > 10000 THEN 'media'
        WHEN COALESCE(anni_5x1000, 0) >= 3 AND COALESCE(importo_5x1000_2025, 0) > 0 THEN 'media'
        WHEN COALESCE(numero_appalti, 0) >= 1 THEN 'media'
        WHEN COALESCE(co.n_progetti_coesione, 0) >= 1 THEN 'media'
        WHEN COALESCE(importo_5x1000_2025, 0) > 0 THEN 'base'
        WHEN a.sezione = 'IMPRESE SOCIALI' THEN 'base'
        ELSE 'sconosciuta'
    END as capacita_progettuale

FROM anagrafe a
LEFT JOIN fatti_pivot f ON a.codice_fiscale = f.cf
LEFT JOIN coesione co ON a.codice_fiscale = co.codice_fiscale
-- Il nome del comune non è una chiave: SAMONE esiste in TO e TN, LIVO in TN
-- e CO, CASTRO in BG e LE. Senza la provincia lo stesso ETS finisce su due
-- comuni e la grana (un ETS = una riga) si rompe (42 casi nel 2026).
LEFT JOIN geo cm
    ON lower(replace(strip_accents(a.comune), '''', '')) = cm.comune_norm
   AND upper(trim(a.provincia)) = upper(cm.sigla_provincia)
ORDER BY cm.nome_provincia, a.comune, a.denominazione
