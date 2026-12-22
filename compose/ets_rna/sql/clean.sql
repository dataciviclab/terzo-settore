-- clean.sql — Compose RUNTS + RNA
WITH
anagrafe AS (
    SELECT codice_fiscale
    FROM read_parquet('{support.runts.clean}')
    WHERE codice_fiscale IS NOT NULL
      AND trim(codice_fiscale) != ''
),
rna AS (
    -- `titolo_misura` non è letto da nessun consumer; concedente e
    -- procedimento servono alla dashboard (clean_input via query_clean).
    SELECT TRIM(REPLACE(codice_fiscale_beneficiario, chr(39), '')) as codice_fiscale,
           anno, importo_nominale as importo,
           soggetto_concedente, procedimento
    FROM read_parquet({support.rna_aiuti_stato.clean}, union_by_name=true)
)
SELECT
    a.codice_fiscale,
    'aiuto_stato' as fonte,
    r.anno,
    r.importo,
    r.soggetto_concedente,
    r.procedimento
FROM anagrafe a
JOIN rna r ON a.codice_fiscale = r.codice_fiscale
