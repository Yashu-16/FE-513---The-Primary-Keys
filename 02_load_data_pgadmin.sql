/* ===========================================================================
   02_load_data_pgadmin.sql  -  loading the CSVs using pgAdmin
   =========================================================================== */

TRUNCATE companies, stg_daily_prices CASCADE;

/* ---------------------------------------------------------------------------
   STEP B. Importing the two CSV files with the pgAdmin dialog:
   --------------------------------------------------------------------------- */

SELECT 'companies' AS table_name, COUNT(*) AS row_count FROM companies
UNION ALL
SELECT 'stg_daily_prices', COUNT(*) FROM stg_daily_prices;

SELECT ticker, COUNT(*) AS n_rows, MIN(trade_date) AS first_day, MAX(trade_date) AS last_day
FROM   stg_daily_prices
GROUP  BY ticker
ORDER  BY ticker;
