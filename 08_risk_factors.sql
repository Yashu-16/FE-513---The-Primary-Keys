/* ===========================================================================
   08_risk_factors.sql  -  Risk factor identification
   =========================================================================== */

DROP VIEW IF EXISTS v_sector_risk_flags, v_sector_risk_factors, v_stock_risk_factors;

-- ---------------------------------------------------------------------------
-- A. Risk factors per SECTOR (equal-weighted sector portfolios)
-- ---------------------------------------------------------------------------
CREATE VIEW v_sector_risk_factors AS
WITH paired AS (                        
    SELECT s.sector, s.trade_date,
           s.sector_return AS r,
           m.sector_return AS mkt
    FROM   v_sector_daily_returns s
    JOIN   v_sector_daily_returns m
           ON m.trade_date = s.trade_date AND m.sector = 'Benchmark'
),
var AS (
    SELECT sector,
           PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY r) AS var_95
    FROM   paired
    GROUP  BY sector
)
SELECT p.sector,
       REGR_SLOPE(p.r, p.mkt)                                  AS beta,
       CORR(p.r, p.mkt)                                        AS corr_with_spy,
       REGR_R2(p.r, p.mkt)                                     AS systematic_share,
       1 - REGR_R2(p.r, p.mkt)                                 AS idiosyncratic_share,
       STDDEV_SAMP(p.r) * SQRT(252)                            AS annual_vol,
       SQRT(AVG(POWER(LEAST(p.r, 0), 2))) * SQRT(252)          AS downside_dev,
       v.var_95,
       AVG(p.r) FILTER (WHERE p.r <= v.var_95)                 AS cvar_95,
       COUNT(*) FILTER (WHERE p.r < -0.05)                     AS days_loss_over_5pct
FROM   paired p
JOIN   var v USING (sector)
GROUP  BY p.sector, v.var_95;

-- ---------------------------------------------------------------------------
-- B. Risk factors per STOCK (each stock against SPY)
-- ---------------------------------------------------------------------------
CREATE VIEW v_stock_risk_factors AS
WITH paired AS (
    SELECT d.ticker, d.sector, d.trade_date,
           d.daily_return AS r,
           m.daily_return AS mkt
    FROM   daily_returns d
    JOIN   daily_returns m
           ON m.trade_date = d.trade_date AND m.ticker = 'SPY'
    WHERE  d.ticker <> 'SPY'
),
var AS (
    SELECT ticker,
           PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY r) AS var_95
    FROM   paired
    GROUP  BY ticker
)
SELECT p.ticker,
       p.sector,
       REGR_SLOPE(p.r, p.mkt)                                  AS beta,
       REGR_R2(p.r, p.mkt)                                     AS systematic_share,
       1 - REGR_R2(p.r, p.mkt)                                 AS idiosyncratic_share,
       STDDEV_SAMP(p.r) * SQRT(252)                            AS annual_vol,
       v.var_95,
       AVG(p.r) FILTER (WHERE p.r <= v.var_95)                 AS cvar_95
FROM   paired p
JOIN   var v USING (ticker)
GROUP  BY p.ticker, p.sector, v.var_95;

-- ---------------------------------------------------------------------------
-- C. Risk flags per sector: which risks is each sector exposed to?
-- ---------------------------------------------------------------------------
CREATE VIEW v_sector_risk_flags AS
WITH f AS (
    SELECT rf.sector, rf.beta, rf.var_95, rf.cvar_95, rf.corr_with_spy, rf.idiosyncratic_share,
           crash.period_return AS covid_return,
           hikes.period_return AS hikes_return
    FROM   v_sector_risk_factors rf
    JOIN   v_event_sector_performance crash
           ON crash.sector = rf.sector AND crash.event_name = 'COVID-19 crash'
    JOIN   v_event_sector_performance hikes
           ON hikes.sector = rf.sector AND hikes.event_name = '2022 rate-hike bear market'
),
spy AS (SELECT * FROM f WHERE sector = 'Benchmark')
SELECT f.sector,
       (f.beta > 1.10)                       AS high_market_risk,    -- amplifies market moves
       (f.var_95 < spy.var_95)               AS high_tail_risk,      -- worse bad days than SPY
       (f.covid_return < spy.covid_return)   AS crash_sensitive,     -- fell more than SPY in 2020
       (f.hikes_return < spy.hikes_return)   AS rate_sensitive,      -- fell more than SPY in 2022
       (f.idiosyncratic_share > 0.40)        AS high_specific_risk,  -- driven by its own news
       ( (f.beta > 1.10)::int + (f.var_95 < spy.var_95)::int
       + (f.covid_return < spy.covid_return)::int + (f.hikes_return < spy.hikes_return)::int
       + (f.idiosyncratic_share > 0.40)::int ) AS risk_score,
       CASE WHEN f.beta > 1.10 THEN 'Aggressive'
            WHEN f.beta < 0.90 THEN 'Defensive'
            ELSE 'Market-like' END            AS market_profile
FROM   f CROSS JOIN spy
WHERE  f.sector <> 'Benchmark';


-- ===========================================================================
-- QUERIES FOR THE PRESENTATION
-- ===========================================================================

-- R1. Risk factor table by sector
SELECT sector,
       ROUND(beta::numeric, 2)                         AS beta,
       ROUND((systematic_share * 100)::numeric, 0)     AS market_driven_pct,
       ROUND((annual_vol   * 100)::numeric, 1)         AS annual_vol_pct,
       ROUND((downside_dev * 100)::numeric, 1)         AS downside_dev_pct,
       ROUND((var_95  * 100)::numeric, 2)              AS var_95_pct,
       ROUND((cvar_95 * 100)::numeric, 2)              AS cvar_95_pct,
       days_loss_over_5pct
FROM   v_sector_risk_factors
ORDER  BY beta DESC;

-- R2. Risk flags and score
SELECT sector, market_profile, risk_score,
       high_market_risk, high_tail_risk, crash_sensitive, rate_sensitive, high_specific_risk
FROM   v_sector_risk_flags
ORDER  BY risk_score DESC, sector;

-- R3. Chart: beta by sector
SELECT sector, ROUND(beta::numeric, 2) AS beta
FROM   v_sector_risk_factors
ORDER  BY beta DESC;

-- R4. Chart: tail risk by sector
SELECT sector,
       ROUND((-var_95  * 100)::numeric, 2) AS var_95_loss_pct,
       ROUND((-cvar_95 * 100)::numeric, 2) AS cvar_95_loss_pct
FROM   v_sector_risk_factors
ORDER  BY var_95;

-- R5. Riskiest and safest individual stocks by beta
SELECT ticker, sector,
       ROUND(beta::numeric, 2)                     AS beta,
       ROUND((annual_vol * 100)::numeric, 1)       AS annual_vol_pct,
       ROUND((var_95 * 100)::numeric, 2)           AS var_95_pct,
       ROUND((idiosyncratic_share * 100)::numeric, 0) AS company_specific_pct
FROM   v_stock_risk_factors
ORDER  BY beta DESC;