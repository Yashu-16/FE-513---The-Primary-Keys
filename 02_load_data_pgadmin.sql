-- 02_load_data_pgadmin.sql: load the CSV files
--
-- After the TRUNCATE, companies.csv and daily_prices.csv are imported into
-- companies and stg_daily_prices with pgAdmin's Import/Export tool (csv, header on).
-- The two queries below check what was loaded.

TRUNCATE companies, stg_daily_prices CASCADE;

SELECT 'companies' AS table_name, COUNT(*) AS row_count FROM companies
UNION ALL
SELECT 'stg_daily_prices', COUNT(*) FROM stg_daily_prices;

SELECT ticker, COUNT(*) AS n_rows, MIN(trade_date) AS first_day, MAX(trade_date) AS last_day
FROM   stg_daily_prices
GROUP  BY ticker
ORDER  BY ticker;
