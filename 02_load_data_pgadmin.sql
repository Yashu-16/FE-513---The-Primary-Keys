-- 02_load_data_pgadmin.sql: load the CSV files


TRUNCATE companies, stg_daily_prices CASCADE;

SELECT 'companies' AS table_name, COUNT(*) AS row_count FROM companies
UNION ALL
SELECT 'stg_daily_prices', COUNT(*) FROM stg_daily_prices;

SELECT ticker, COUNT(*) AS n_rows, MIN(trade_date) AS first_day, MAX(trade_date) AS last_day
FROM   stg_daily_prices
GROUP  BY ticker
ORDER  BY ticker;
