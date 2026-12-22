-- clean.sql — ISTAT Non Profit 2023: Excel parse
-- Input: raw_input (long format: anno, regione, livello, categoria_tipo, categoria, istituzioni, dipendenti)
-- Output: clean con totale per regione

SELECT
    anno,
    regione,
    livello,
    categoria_tipo,
    categoria,
    istituzioni,
    dipendenti,
    codice_provincia
FROM raw_input
WHERE istituzioni > 0
  -- Il raw contiene anche la riga nazionale ITALIA e l'aggregato Trentino-Alto
  -- Adige (che duplica Bolzano/Bozen + Trento): escluderli evita doppi conteggi.
  AND NOT (
      livello = 'regione'
      AND regione IN ('ITALIA', 'Trentino-Alto Adige / Südtirol')
  )
