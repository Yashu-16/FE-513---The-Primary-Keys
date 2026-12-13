/* ===========================================================================
   04_returns.sql  - daily & monthly returns (window functions + CTAS)
   =========================================================================== */

DROP TABLE IF EXISTS monthly_returns;
DROP TABLE IF EXISTS daily_returns CASCADE;

-- ---------------------------------------------------------------------------
-- daily_returns (CTAS)
-- ---------------------------------------------------------------------------
CREATE TABLE daily_returns AS
WITH lagged AS (
    SELECT p.ticker,
           c.sector,
           p.trade_date,
           p.adj_close,
           LAG(p.adj_close) OVER (PARTITION BY p.ticker ORDER BY p.trade_date) AS prev_adj_close
    FROM   daily_prices p
    JOIN   companies    c USING (ticker)
),
rets AS (
    SELECT l.ticker,
           l.sector,
           l.trade_date,
           l.adj_close,
           l.adj_close / l.prev_adj_close - 1                  AS daily_return,
           LN(l.adj_close / l.prev_adj_close)                  AS log_return,
           l.adj_close / l.prev_adj_close - 1
             - rf.annual_rate / 252.0                          AS excess_return
    FROM   lagged l
    JOIN   risk_free_rates rf ON rf.year = EXTRACT(YEAR FROM l.trade_date)
    WHERE  l.prev_adj_close IS NOT NULL                 -- first day has no return
)
SELECT ticker,
       sector,
       trade_date,
       adj_close,
       daily_return::NUMERIC(12,8)  AS daily_return,
       log_return::NUMERIC(12,8)    AS log_return,
       excess_return::NUMERIC(12,8) AS excess_return,
       (EXP(SUM(log_return) OVER (PARTITION BY ticker ORDER BY trade_date
                                  ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)) - 1
       )::NUMERIC(14,8)             AS cum_return
FROM   rets;

ALTER TABLE daily_returns ADD PRIMARY KEY (ticker, trade_date);
ALTER TABLE daily_returns ADD FOREIGN KEY (ticker) REFERENCES companies(ticker);
CREATE INDEX idx_daily_returns_sector_date ON daily_returns (sector, trade_date);

-- ---------------------------------------------------------------------------
-- monthly_returns (CTAS) - compound daily returns within each month
-- monthly return = exp(sum of daily log returns) - 1
-- ---------------------------------------------------------------------------
CREATE TABLE monthly_returns AS
SELECT ticker,
       sector,
       DATE_TRUNC('month', trade_date)::DATE           AS month_start,
       COUNT(*)                                        AS trading_days,
       (EXP(SUM(log_return)) - 1)::NUMERIC(12,8)       AS monthly_return
FROM   daily_returns
GROUP  BY ticker, sector, DATE_TRUNC('month', trade_date);

ALTER TABLE monthly_returns ADD PRIMARY KEY (ticker, month_start);

-- ---------------------------------------------------------------------------
-- Sanity checks
-- ---------------------------------------------------------------------------
SELECT ticker, trade_date, ROUND(daily_return * 100, 2) AS pct_move
FROM   daily_returns
ORDER  BY ABS(daily_return) DESC
LIMIT  10;

-- Total return per stock over the whole period
SELECT DISTINCT ON (ticker)
       ticker, sector, trade_date AS last_day, ROUND(cum_return * 100, 1) AS total_return_pct
FROM   daily_returns
ORDER  BY ticker, trade_date DESC;
