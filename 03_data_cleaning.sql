/* ===========================================================================
   03_data_cleaning.sql  - data quality checks, cleaning, indexes
   =========================================================================== */

-- ===========================================================================
-- 1. DATA QUALITY REPORT on the raw data
-- ===========================================================================

-- 1a. NULL counts per column
SELECT COUNT(*)                                     AS total_rows,
       COUNT(*) FILTER (WHERE trade_date IS NULL)   AS null_date,
       COUNT(*) FILTER (WHERE open       IS NULL)   AS null_open,
       COUNT(*) FILTER (WHERE high       IS NULL)   AS null_high,
       COUNT(*) FILTER (WHERE low        IS NULL)   AS null_low,
       COUNT(*) FILTER (WHERE close      IS NULL)   AS null_close,
       COUNT(*) FILTER (WHERE adj_close  IS NULL)   AS null_adj_close,
       COUNT(*) FILTER (WHERE volume     IS NULL)   AS null_volume
FROM   stg_daily_prices;

-- 1b. Duplicate (ticker, trade_date) pairs
SELECT ticker, trade_date, COUNT(*) AS copies
FROM   stg_daily_prices
GROUP  BY ticker, trade_date
HAVING COUNT(*) > 1
ORDER  BY ticker, trade_date;

-- 1c. Impossible values: non-positive prices, high < low, negative volume
SELECT *
FROM   stg_daily_prices
WHERE  close <= 0 OR adj_close <= 0 OR high < low OR volume < 0;

-- 1d. Tickers in the price file that are not in the companies table
SELECT DISTINCT s.ticker
FROM   stg_daily_prices s
LEFT   JOIN companies c ON c.ticker = s.ticker
WHERE  c.ticker IS NULL;

-- 1e. Missing trading days: SPY is used as the master trading calendar.
WITH spy_days AS (
    SELECT DISTINCT trade_date FROM stg_daily_prices WHERE ticker = 'SPY'
),
expected AS (                                  -- every stock x every SPY day
    SELECT c.ticker, d.trade_date
    FROM   companies c CROSS JOIN spy_days d
)
SELECT e.ticker, e.trade_date AS missing_date
FROM   expected e
LEFT   JOIN stg_daily_prices s
       ON s.ticker = e.ticker AND s.trade_date = e.trade_date
WHERE  s.ticker IS NULL
ORDER  BY e.ticker, e.trade_date;

-- ===========================================================================
-- 2. CLEAN INSERT into daily_prices
-- ===========================================================================
TRUNCATE daily_prices CASCADE;

INSERT INTO daily_prices (ticker, trade_date, open, high, low, close, adj_close, volume)
SELECT DISTINCT ON (s.ticker, s.trade_date)
       s.ticker,
       s.trade_date,
       ROUND(s.open, 4),
       ROUND(GREATEST(s.high, s.low), 4),
       ROUND(LEAST(s.high, s.low), 4),
       ROUND(s.close, 4),
       ROUND(s.adj_close, 6),
       ROUND(s.volume)::BIGINT
FROM   stg_daily_prices s
JOIN   companies c ON c.ticker = s.ticker
WHERE  s.trade_date IS NOT NULL
  AND  s.adj_close  > 0
  AND  s.close      > 0
ORDER  BY s.ticker, s.trade_date, s.volume DESC NULLS LAST;

-- Rows removed by cleaning
SELECT (SELECT COUNT(*) FROM stg_daily_prices)                 AS raw_rows,
       (SELECT COUNT(*) FROM daily_prices)                     AS clean_rows,
       (SELECT COUNT(*) FROM stg_daily_prices)
     - (SELECT COUNT(*) FROM daily_prices)                     AS rows_removed;

-- ===========================================================================
-- 3. TRADING CALENDAR (CTAS) + INDEXES
-- ===========================================================================
DROP TABLE IF EXISTS trading_calendar;
CREATE TABLE trading_calendar AS
SELECT trade_date,
       EXTRACT(YEAR    FROM trade_date)::INT AS year,
       EXTRACT(QUARTER FROM trade_date)::INT AS quarter,
       EXTRACT(MONTH   FROM trade_date)::INT AS month,
       DATE_TRUNC('month', trade_date)::DATE AS month_start
FROM   daily_prices
WHERE  ticker = 'SPY';
ALTER TABLE trading_calendar ADD PRIMARY KEY (trade_date);


CREATE INDEX IF NOT EXISTS idx_daily_prices_trade_date ON daily_prices (trade_date);
CREATE INDEX IF NOT EXISTS idx_companies_sector        ON companies (sector);

ANALYZE daily_prices;
ANALYZE companies;

-- Coverage per ticker after cleaning (gap_days = SPY trading days not covered)
SELECT p.ticker, c.sector,
       COUNT(*)                                       AS trading_days,
       (SELECT COUNT(*) FROM trading_calendar) - COUNT(*) AS gap_days,
       MIN(p.trade_date) AS first_day, MAX(p.trade_date) AS last_day
FROM   daily_prices p
JOIN   companies c USING (ticker)
GROUP  BY p.ticker, c.sector
ORDER  BY c.sector, p.ticker;

SELECT
  (SELECT COUNT(*) FROM stg_daily_prices)                         AS raw_rows,
  (SELECT COUNT(*) FROM daily_prices)                             AS clean_rows,
  (SELECT COUNT(*) FROM stg_daily_prices)
    - (SELECT COUNT(*) FROM daily_prices)                         AS rows_removed,
  (SELECT COUNT(*) FROM (SELECT ticker, trade_date FROM stg_daily_prices
                         GROUP BY ticker, trade_date HAVING COUNT(*) > 1) d) AS duplicate_pairs,
  (SELECT COUNT(*) FROM stg_daily_prices WHERE adj_close IS NULL) AS missing_prices,
  (SELECT COUNT(*) FROM stg_daily_prices WHERE high < low)        AS high_below_low;
