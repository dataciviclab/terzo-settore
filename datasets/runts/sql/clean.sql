-- clean.sql — RUNTS (Registro Unico Nazionale del Terzo Settore)
-- Snapshot XLSX bilingue IT/DE dal Ministero del Lavoro.
-- Colonne raw rinominate in lettura via clean.read.columns (ordine XLSX).
-- Output: schema allineato a runts_iscritti.parquet (driver-first TSI).
--
-- Fix noti:
--   - Provincia NULL: comuni senza provincia nel XLSX (es. città metropolitana
--     di Napoli) → lookup su comuni_master per nome normalizzato (accenti/apici
--     rimossi), solo quando il nome mappa a una provincia univoca.
--   - Sezione "-": reti associative senza sezione standard → trasformata in NULL
--   - Denominazione: strip apici singoli/doppii allinizio/fine, normalizza tipografici

WITH raw AS (
    SELECT
        normalize_string(codice_fiscale) AS codice_fiscale,
        cast_bigint(normalize_string(repertorio)) AS repertorio,
        normalize_string(sezione) AS sezione,
        normalize_string(rappresentante) AS rappresentante,
        normalize_string(rete) AS rete,
        normalize_string(comune) AS comune,
        normalize_string(provincia) AS provincia,
        normalize_string(flag_5x1000) AS flag_5x1000,
        TRY_STRPTIME(normalize_string(data_iscrizione), '%d/%m/%Y') AS data_iscrizione,
        REPLACE(REPLACE(denominazione, chr(8216), chr(39)), chr(8217), chr(39)) AS _denom_raw
    FROM raw_input
    WHERE codice_fiscale IS NOT NULL AND TRIM(codice_fiscale) != ''
),
province_univoche AS (
    SELECT
        lower(replace(strip_accents(denominazione), '''', '')) AS comune_norm,
        min(upper(sigla_provincia)) AS provincia
    FROM read_parquet('{support.comuni_master.path}')
    WHERE sigla_provincia IS NOT NULL AND trim(sigla_provincia) != ''
    GROUP BY 1
    HAVING count(DISTINCT upper(sigla_provincia)) = 1
)
SELECT
    r.codice_fiscale,
    r.repertorio,
    TRIM(BOTH '"' FROM TRIM(BOTH chr(39) FROM r._denom_raw)) AS denominazione,
    CASE WHEN r.sezione = '-' THEN NULL ELSE r.sezione END AS sezione,
    r.rappresentante,
    r.rete,
    r.comune,
    CASE
        WHEN r.provincia IS NOT NULL THEN r.provincia
        ELSE p.provincia
    END AS provincia,
    r.flag_5x1000,
    r.data_iscrizione
FROM raw r
LEFT JOIN province_univoche p
    ON r.provincia IS NULL
   AND lower(replace(strip_accents(r.comune), '''', '')) = p.comune_norm
