/* ===========================================================================
   05_views.sql  - analysis views 
   =========================================================================== */

DROP VIEW IF EXISTS v_event_sector_performance, v_sector_risk_return, v_stock_risk_return,
                    v_sector_max_drawdown, v_sector_drawdown, v_sector_volatility_yearly,
                    v_sector_volatility, v_sector_cumulative, v_monthly_sector_returns,
                    v_sector_daily_returns CASCADE;

-- ---------------------------------------------------------------------------
-- 1. Equal-weighted sector return per day
-- ---------------------------------------------------------------------------
CREATE VIEW v_sector_daily_returns AS
SELECT sector,
       trade_date,
       COUNT(*)            AS n_stocks,
       AVG(daily_return)   AS sector_return,
       AVG(excess_return)  AS sector_excess_return
FROM   daily_returns
GROUP  BY sector, trade_date;

-- ---------------------------------------------------------------------------
-- 2. Growth of $1 per sector (running product via running SUM of logs)
-- ---------------------------------------------------------------------------
CREATE VIEW v_sector_cumulative AS
SELECT sector,
       trade_date,
       sector_return,
       EXP(SUM(LN(1 + sector_return)) OVER (PARTITION BY sector ORDER BY trade_date
                                            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
          ) AS growth_of_1
FROM   v_sector_daily_returns;

-- ---------------------------------------------------------------------------
-- 3. Monthly sector returns (compounded from the daily sector returns)
-- ---------------------------------------------------------------------------
CREATE VIEW v_monthly_sector_returns AS
SELECT sector,
       DATE_TRUNC('month', trade_date)::DATE     AS month_start,
       COUNT(*)                                  AS trading_days,
       EXP(SUM(LN(1 + sector_return))) - 1       AS monthly_return
FROM   v_sector_daily_returns
GROUP  BY sector, DATE_TRUNC('month', trade_date);

-- ---------------------------------------------------------------------------
-- 4. Sector volatility - whole period and per calendar year
-- ---------------------------------------------------------------------------
CREATE VIEW v_sector_volatility AS
SELECT sector,
       COUNT(*)                                          AS n_days,
       STDDEV_SAMP(sector_return)                        AS daily_vol,
       STDDEV_SAMP(sector_return) * SQRT(252)            AS annual_vol,
       MIN(sector_return)                                AS worst_day,
       MAX(sector_return)                                AS best_day,
       COUNT(*) FILTER (WHERE ABS(sector_return) > 0.03) AS days_move_over_3pct
FROM   v_sector_daily_returns
GROUP  BY sector;

CREATE VIEW v_sector_volatility_yearly AS
SELECT sector,
       EXTRACT(YEAR FROM trade_date)::INT                AS year,
       EXP(SUM(LN(1 + sector_return))) - 1               AS annual_return,
       STDDEV_SAMP(sector_return) * SQRT(252)            AS annual_vol
FROM   v_sector_daily_returns
GROUP  BY sector, EXTRACT(YEAR FROM trade_date);

-- ---------------------------------------------------------------------------
-- 5. Drawdown series and maximum drawdown per sector
-- ---------------------------------------------------------------------------
CREATE VIEW v_sector_drawdown AS
SELECT sector,
       trade_date,
       growth_of_1,
       running_peak,
       growth_of_1 / running_peak - 1 AS drawdown
FROM (
    SELECT sector, trade_date, growth_of_1,
           -- the portfolio starts at $1, so the peak can never be below 1
           GREATEST(1, MAX(growth_of_1) OVER (PARTITION BY sector ORDER BY trade_date
                                              ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)) AS running_peak
    FROM   v_sector_cumulative
) x;

CREATE VIEW v_sector_max_drawdown AS
SELECT DISTINCT ON (sector)
       sector,
       drawdown    AS max_drawdown,
       trade_date  AS trough_date
FROM   v_sector_drawdown
ORDER  BY sector, drawdown ASC;

-- ---------------------------------------------------------------------------
-- 6. Risk / return per stock (for the risk-vs-return scatter)
-- ---------------------------------------------------------------------------
CREATE VIEW v_stock_risk_return AS
WITH dd AS (
    SELECT ticker, MIN(drawdown) AS max_drawdown
    FROM (
        SELECT ticker,
               (1 + cum_return)
               / GREATEST(1, MAX(1 + cum_return) OVER (PARTITION BY ticker ORDER BY trade_date
                                                       ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW))
               - 1 AS drawdown
        FROM   daily_returns
    ) x
    GROUP  BY ticker
),
stats AS (
    SELECT ticker,
           sector,
           EXP(AVG(log_return) * 252) - 1                         AS annual_return,
           STDDEV_SAMP(daily_return) * SQRT(252)                  AS annual_vol,
           AVG(excess_return) * 252
             / NULLIF(STDDEV_SAMP(daily_return) * SQRT(252), 0)   AS sharpe_ratio,
           EXP(SUM(log_return)) - 1                               AS total_return
    FROM   daily_returns
    GROUP  BY ticker, sector
)
SELECT s.ticker,
       c.company_name,
       s.sector,
       s.annual_return,
       s.annual_vol,
       s.sharpe_ratio,
       s.total_return,
       dd.max_drawdown
FROM   stats s
JOIN   companies c USING (ticker)
JOIN   dd USING (ticker);

-- ---------------------------------------------------------------------------
-- 7. Sector scorecard: return, risk, Sharpe, drawdown + ranks
-- ---------------------------------------------------------------------------
CREATE VIEW v_sector_risk_return AS
WITH s AS (
    SELECT sector,
           EXP(AVG(LN(1 + sector_return)) * 252) - 1                    AS annual_return,
           STDDEV_SAMP(sector_return) * SQRT(252)                       AS annual_vol,
           AVG(sector_excess_return) * 252
             / NULLIF(STDDEV_SAMP(sector_return) * SQRT(252), 0)        AS sharpe_ratio,
           EXP(SUM(LN(1 + sector_return))) - 1                          AS total_return
    FROM   v_sector_daily_returns
    GROUP  BY sector
)
SELECT s.sector,
       s.total_return,
       s.annual_return,
       s.annual_vol,
       s.sharpe_ratio,
       m.max_drawdown,
       m.trough_date,
       RANK() OVER (ORDER BY s.annual_return DESC) AS rank_return,
       RANK() OVER (ORDER BY s.annual_vol    DESC) AS rank_volatility,
       RANK() OVER (ORDER BY s.sharpe_ratio  DESC) AS rank_sharpe
FROM   s
JOIN   v_sector_max_drawdown m USING (sector);

-- Preview
SELECT sector,
       ROUND((total_return  * 100)::numeric, 1) AS total_ret_pct,
       ROUND((annual_return * 100)::numeric, 1) AS ann_ret_pct,
       ROUND((annual_vol    * 100)::numeric, 1) AS ann_vol_pct,
       ROUND((sharpe_ratio)::numeric, 2)        AS sharpe,
       ROUND((max_drawdown  * 100)::numeric, 1) AS max_dd_pct,
       rank_return, rank_volatility, rank_sharpe
FROM   v_sector_risk_return
ORDER  BY rank_sharpe;
