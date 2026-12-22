-- clean.sql — ADE 5x1000: un anno per run
-- Normalizza tipi, deduplica le righe identiche della fonte (tenendo il
-- progressivo minore) e azzera le etichette regione non geografiche.
-- Chiave clean: (anno, progressivo), univoca su tutti gli anni pubblicati.

WITH regioni_province AS (
    SELECT DISTINCT upper(sigla_provincia) AS sigla, upper(regione) AS regione_master
    FROM read_parquet('{support.comuni_master.path}')
    WHERE sigla_provincia IS NOT NULL AND trim(sigla_provincia) != ''
      AND regione IS NOT NULL AND trim(regione) != ''
),
base AS (
    SELECT
        {year}::INTEGER AS anno,
        cast_int("Prog") AS progressivo,
        normalize_string("Codice fiscale") AS codice_fiscale,
        normalize_string("Denominazione") AS denominazione,
        COALESCE(
            CASE
                WHEN normalize_string("Regione") IN (
                    'CULTURA, MEMORIA, TERRITORIO',
                    'IN SIGLA: ARCOBALENO MULTISERVICE S.C.'
                ) THEN NULL
                ELSE normalize_string("Regione")
            END,
            rp.regione_master
        ) AS regione,
        normalize_string("PR") AS sigla_provincia,
        normalize_string("Comune") AS comune,
        decode_flag("ETS", 'X') AS flag_ets_onlus,
        decode_flag("ASD", 'X') AS flag_asd,
        decode_flag("Ricerca scientifica", 'X') AS flag_ricerca_scientifica,
        decode_flag("Ricerca sanitaria", 'X') AS flag_ricerca_sanitaria,
        decode_flag("Comuni", 'X') AS flag_comune,
        decode_flag("Beni culturali e paesaggistici", 'X') AS flag_beni_culturali,
        decode_flag("Enti Gestori aree protette", 'X') AS flag_area_protetta,
        normalize_italian_integer("Numero scelte") AS numero_scelte,
        normalize_italian_number("Importo delle scelte espresse") AS importo_scelte_espresse,
        normalize_italian_number("Importo proporzionale per le scelte generiche") AS importo_scelte_generiche,
        normalize_italian_number("Importo proporzionale per ripartizione importi inferiori a 100 euro") AS importo_ripartizione,
        normalize_italian_number("Importo totale erogabile") AS importo_totale_erogabile
    FROM raw_input r
    LEFT JOIN regioni_province rp
        ON upper(normalize_string(r."PR")) = rp.sigla
),
dedup AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY anno, codice_fiscale, denominazione, regione,
                         sigla_provincia, comune, flag_ets_onlus, flag_asd,
                         flag_ricerca_scientifica, flag_ricerca_sanitaria,
                         flag_comune, flag_beni_culturali, flag_area_protetta,
                         numero_scelte, importo_scelte_espresse,
                         importo_scelte_generiche, importo_ripartizione,
                         importo_totale_erogabile
            ORDER BY progressivo
        ) AS _rn
    FROM base
)
SELECT
    anno,
    progressivo,
    codice_fiscale,
    denominazione,
    regione,
    sigla_provincia,
    comune,
    flag_ets_onlus,
    flag_asd,
    flag_ricerca_scientifica,
    flag_ricerca_sanitaria,
    flag_comune,
    flag_beni_culturali,
    flag_area_protetta,
    numero_scelte,
    importo_scelte_espresse,
    importo_scelte_generiche,
    importo_ripartizione,
    importo_totale_erogabile
FROM dedup
WHERE _rn = 1
