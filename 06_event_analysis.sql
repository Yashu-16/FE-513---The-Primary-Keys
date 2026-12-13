/* ===========================================================================
   06_event_analysis.sql  -  sector behaviour in key market events
   =========================================================================== */

DROP VIEW IF EXISTS v_event_sector_performance;

CREATE VIEW v_event_sector_performance AS
WITH in_window AS (                  
    SELECT e.event_id, e.event_name, e.start_date, e.end_date,
           r.sector, r.trade_date, r.sector_return
    FROM   market_events e
    JOIN   v_sector_daily_returns r
           ON r.trade_date >  e.start_date     
          AND r.trade_date <= e.end_date
),
path AS (                              
    SELECT *,
           EXP(SUM(LN(1 + sector_return)) OVER w) AS growth
    FROM   in_window
    WINDOW w AS (PARTITION BY event_id, sector ORDER BY trade_date
                 ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
),
dd AS (
    SELECT *,
           growth / GREATEST(1, MAX(growth) OVER w) - 1 AS drawdown
    FROM   path
    WINDOW w AS (PARTITION BY event_id, sector ORDER BY trade_date
                 ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
),
agg AS (
    SELECT event_id, event_name, start_date, end_date, sector,
           COUNT(*)                                   AS n_days,
           EXP(SUM(LN(1 + sector_return))) - 1        AS period_return,
           STDDEV_SAMP(sector_return) * SQRT(252)     AS annual_vol,
           MIN(drawdown)                              AS max_drawdown
    FROM   dd
    GROUP  BY event_id, event_name, start_date, end_date, sector
)
SELECT a.event_id,
       a.event_name,
       a.start_date,
       a.end_date,
       a.sector,
       a.n_days,
       a.period_return,
       a.period_return - spy.period_return                           AS vs_spy,
       a.annual_vol,
       a.max_drawdown,
       RANK() OVER (PARTITION BY a.event_id ORDER BY a.period_return DESC) AS rank_in_event
FROM   agg a
JOIN   agg spy
       ON spy.event_id = a.event_id AND spy.sector = 'Benchmark';

-- ---------------------------------------------------------------------------
-- Q3a. How did each sector do in the COVID-19 crash?
-- ---------------------------------------------------------------------------
SELECT sector,
       ROUND((period_return * 100)::numeric, 1) AS return_pct,
       ROUND((vs_spy        * 100)::numeric, 1) AS vs_spy_pct,
       ROUND((max_drawdown  * 100)::numeric, 1) AS max_dd_pct,
       rank_in_event
FROM   v_event_sector_performance
WHERE  event_name = 'COVID-19 crash'
ORDER  BY rank_in_event;

-- ---------------------------------------------------------------------------
-- Q3b. ... and in the 2022 rate-hike bear market?
-- ---------------------------------------------------------------------------
SELECT sector,
       ROUND((period_return * 100)::numeric, 1) AS return_pct,
       ROUND((vs_spy        * 100)::numeric, 1) AS vs_spy_pct,
       ROUND((max_drawdown  * 100)::numeric, 1) AS max_dd_pct,
       rank_in_event
FROM   v_event_sector_performance
WHERE  event_name = '2022 rate-hike bear market'
ORDER  BY rank_in_event;

-- ---------------------------------------------------------------------------
-- Event x sector matrix (one column per event)
-- ---------------------------------------------------------------------------
SELECT sector,
       ROUND((100 * MAX(period_return) FILTER (WHERE event_name = 'COVID-19 crash'))::numeric, 1)             AS covid_crash,
       ROUND((100 * MAX(period_return) FILTER (WHERE event_name = 'COVID-19 recovery'))::numeric, 1)          AS covid_recovery,
       ROUND((100 * MAX(period_return) FILTER (WHERE event_name = '2022 rate-hike bear market'))::numeric, 1) AS rate_hikes_2022,
       ROUND((100 * MAX(period_return) FILTER (WHERE event_name = 'AI-driven rally'))::numeric, 1)            AS ai_rally
FROM   v_event_sector_performance
GROUP  BY sector
ORDER  BY sector;

-- ---------------------------------------------------------------------------
-- Which individual stocks fell most in the COVID crash? (stock-level detail)
-- ---------------------------------------------------------------------------
SELECT r.ticker, r.sector,
       ROUND((100 * (EXP(SUM(r.log_return)) - 1))::numeric, 1) AS crash_return_pct
FROM   daily_returns r
JOIN   market_events e
       ON e.event_name = 'COVID-19 crash'
      AND r.trade_date >  e.start_date
      AND r.trade_date <= e.end_date
GROUP  BY r.ticker, r.sector
ORDER  BY crash_return_pct
LIMIT  10;
