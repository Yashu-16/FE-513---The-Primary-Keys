/* ===========================================================================
   07_charts_pgadmin.sql  - findings + chart-ready queries
   =========================================================================== */


/* ---------------------------------------------------------------------------
   F. KEY FINDINGS
   --------------------------------------------------------------------------- */
WITH s AS (SELECT * FROM v_sector_risk_return WHERE sector <> 'Benchmark'),
     spy AS (SELECT * FROM v_sector_risk_return WHERE sector = 'Benchmark'),
     ev AS (SELECT * FROM v_event_sector_performance WHERE sector <> 'Benchmark')
SELECT 1 AS q, 'Highest annual return' AS finding,
       (SELECT sector || ': ' || ROUND((annual_return*100)::numeric,1) || '% per year'
        FROM s ORDER BY annual_return DESC LIMIT 1)                          AS best,
       (SELECT 'lowest ' || sector || ': ' || ROUND((annual_return*100)::numeric,1) || '%'
        FROM s ORDER BY annual_return ASC LIMIT 1)                           AS worst,
       (SELECT 'SPY: ' || ROUND((annual_return*100)::numeric,1) || '% per year' FROM spy) AS benchmark
UNION ALL
SELECT 2, 'Most volatile (annualised)',
       (SELECT sector || ': ' || ROUND((annual_vol*100)::numeric,1) || '%' FROM s ORDER BY annual_vol DESC LIMIT 1),
       (SELECT 'least ' || sector || ': ' || ROUND((annual_vol*100)::numeric,1) || '%' FROM s ORDER BY annual_vol ASC LIMIT 1),
       (SELECT 'SPY: ' || ROUND((annual_vol*100)::numeric,1) || '%' FROM spy)
UNION ALL
SELECT 2, 'Deepest drawdown',
       (SELECT sector || ': ' || ROUND((max_drawdown*100)::numeric,1) || '% (trough ' || trough_date || ')'
        FROM s ORDER BY max_drawdown ASC LIMIT 1),
       (SELECT 'shallowest ' || sector || ': ' || ROUND((max_drawdown*100)::numeric,1) || '%'
        FROM s ORDER BY max_drawdown DESC LIMIT 1),
       (SELECT 'SPY: ' || ROUND((max_drawdown*100)::numeric,1) || '%' FROM spy)
UNION ALL
SELECT 3, 'COVID-19 crash (19 Feb - 23 Mar 2020)',
       (SELECT 'held up best ' || sector || ': ' || ROUND((period_return*100)::numeric,1) || '%'
        FROM ev WHERE event_name = 'COVID-19 crash' ORDER BY period_return DESC LIMIT 1),
       (SELECT 'fell most ' || sector || ': ' || ROUND((period_return*100)::numeric,1) || '%'
        FROM ev WHERE event_name = 'COVID-19 crash' ORDER BY period_return ASC LIMIT 1),
       (SELECT 'SPY: ' || ROUND((period_return*100)::numeric,1) || '%'
        FROM v_event_sector_performance WHERE event_name = 'COVID-19 crash' AND sector = 'Benchmark')
UNION ALL
SELECT 3, '2022 rate-hike bear market (3 Jan - 12 Oct 2022)',
       (SELECT 'best ' || sector || ': ' || ROUND((period_return*100)::numeric,1) || '%'
        FROM ev WHERE event_name = '2022 rate-hike bear market' ORDER BY period_return DESC LIMIT 1),
       (SELECT 'worst ' || sector || ': ' || ROUND((period_return*100)::numeric,1) || '%'
        FROM ev WHERE event_name = '2022 rate-hike bear market' ORDER BY period_return ASC LIMIT 1),
       (SELECT 'SPY: ' || ROUND((period_return*100)::numeric,1) || '%'
        FROM v_event_sector_performance WHERE event_name = '2022 rate-hike bear market' AND sector = 'Benchmark')
UNION ALL
SELECT 4, 'Best risk-adjusted return (Sharpe ratio)',
       (SELECT sector || ': ' || ROUND(sharpe_ratio::numeric,2) FROM s ORDER BY sharpe_ratio DESC LIMIT 1),
       (SELECT 'worst ' || sector || ': ' || ROUND(sharpe_ratio::numeric,2) FROM s ORDER BY sharpe_ratio ASC LIMIT 1),
       (SELECT 'SPY: ' || ROUND(sharpe_ratio::numeric,2) FROM spy)
ORDER BY q;


/* ---------------------------------------------------------------------------
   T. SECTOR SCORECARD TABLE
   --------------------------------------------------------------------------- */
SELECT sector,
       ROUND((total_return  * 100)::numeric, 1) AS total_return_pct,
       ROUND((annual_return * 100)::numeric, 1) AS annual_return_pct,
       ROUND((annual_vol    * 100)::numeric, 1) AS annual_vol_pct,
       ROUND(sharpe_ratio::numeric, 2)          AS sharpe_ratio,
       ROUND((max_drawdown  * 100)::numeric, 1) AS max_drawdown_pct,
       trough_date,
       rank_return, rank_volatility, rank_sharpe
FROM   v_sector_risk_return
ORDER  BY rank_sharpe;


/* ---------------------------------------------------------------------------
   C1. GROWTH OF $1 BY SECTOR (month-end values)
   --------------------------------------------------------------------------- */
WITH month_end AS (
    SELECT DISTINCT ON (sector, DATE_TRUNC('month', trade_date))
           sector, TO_CHAR(trade_date, 'YYYY-MM') AS month, growth_of_1
    FROM   v_sector_cumulative
    ORDER  BY sector, DATE_TRUNC('month', trade_date), trade_date DESC
)
SELECT month,
       ROUND(MAX(growth_of_1) FILTER (WHERE sector = 'Technology')::numeric, 3)  AS technology,
       ROUND(MAX(growth_of_1) FILTER (WHERE sector = 'Financials')::numeric, 3)  AS financials,
       ROUND(MAX(growth_of_1) FILTER (WHERE sector = 'Healthcare')::numeric, 3)  AS healthcare,
       ROUND(MAX(growth_of_1) FILTER (WHERE sector = 'Energy')::numeric, 3)      AS energy,
       ROUND(MAX(growth_of_1) FILTER (WHERE sector = 'Consumer')::numeric, 3)    AS consumer,
       ROUND(MAX(growth_of_1) FILTER (WHERE sector = 'Industrials')::numeric, 3) AS industrials,
       ROUND(MAX(growth_of_1) FILTER (WHERE sector = 'Benchmark')::numeric, 3)   AS spy
FROM   month_end
GROUP  BY month
ORDER  BY month;


/* ---------------------------------------------------------------------------
   C2. ANNUALISED RETURN vs VOLATILITY BY SECTOR (%)
   --------------------------------------------------------------------------- */
SELECT sector,
       ROUND((annual_return * 100)::numeric, 1) AS annual_return_pct,
       ROUND((annual_vol    * 100)::numeric, 1) AS annual_vol_pct
FROM   v_sector_risk_return
ORDER  BY annual_return DESC;


/* ---------------------------------------------------------------------------
   C3. CALENDAR-YEAR RETURN BY SECTOR (%)
   --------------------------------------------------------------------------- */
SELECT year::text AS year,
       ROUND(100 * MAX(annual_return) FILTER (WHERE sector = 'Technology')::numeric, 1)  AS technology,
       ROUND(100 * MAX(annual_return) FILTER (WHERE sector = 'Financials')::numeric, 1)  AS financials,
       ROUND(100 * MAX(annual_return) FILTER (WHERE sector = 'Healthcare')::numeric, 1)  AS healthcare,
       ROUND(100 * MAX(annual_return) FILTER (WHERE sector = 'Energy')::numeric, 1)      AS energy,
       ROUND(100 * MAX(annual_return) FILTER (WHERE sector = 'Consumer')::numeric, 1)    AS consumer,
       ROUND(100 * MAX(annual_return) FILTER (WHERE sector = 'Industrials')::numeric, 1) AS industrials,
       ROUND(100 * MAX(annual_return) FILTER (WHERE sector = 'Benchmark')::numeric, 1)   AS spy
FROM   v_sector_volatility_yearly
GROUP  BY year
ORDER  BY year;


/* ---------------------------------------------------------------------------
   C4. VOLATILITY AND DRAWDOWN DEPTH BY SECTOR (%)
   --------------------------------------------------------------------------- */
SELECT v.sector,
       ROUND((v.annual_vol * 100)::numeric, 1)      AS annual_vol_pct,
       ROUND((-m.max_drawdown * 100)::numeric, 1)   AS max_drawdown_depth_pct
FROM   v_sector_volatility v
JOIN   v_sector_max_drawdown m USING (sector)
ORDER  BY v.annual_vol DESC;


/* ---------------------------------------------------------------------------
   C5. DRAWDOWN OVER TIME (worst point each month, %)
   --------------------------------------------------------------------------- */
SELECT TO_CHAR(DATE_TRUNC('month', trade_date), 'YYYY-MM') AS month,
       ROUND(100 * MIN(drawdown) FILTER (WHERE sector = 'Technology')::numeric, 1)  AS technology,
       ROUND(100 * MIN(drawdown) FILTER (WHERE sector = 'Financials')::numeric, 1)  AS financials,
       ROUND(100 * MIN(drawdown) FILTER (WHERE sector = 'Healthcare')::numeric, 1)  AS healthcare,
       ROUND(100 * MIN(drawdown) FILTER (WHERE sector = 'Energy')::numeric, 1)      AS energy,
       ROUND(100 * MIN(drawdown) FILTER (WHERE sector = 'Consumer')::numeric, 1)    AS consumer,
       ROUND(100 * MIN(drawdown) FILTER (WHERE sector = 'Industrials')::numeric, 1) AS industrials,
       ROUND(100 * MIN(drawdown) FILTER (WHERE sector = 'Benchmark')::numeric, 1)   AS spy
FROM   v_sector_drawdown
GROUP  BY DATE_TRUNC('month', trade_date)
ORDER  BY 1;


/* ---------------------------------------------------------------------------
   C6. SECTOR RETURN DURING MARKET EVENTS (%)
   --------------------------------------------------------------------------- */
SELECT sector,
       ROUND(100 * MAX(period_return) FILTER (WHERE event_name = 'COVID-19 crash')::numeric, 1)             AS covid_crash,
       ROUND(100 * MAX(period_return) FILTER (WHERE event_name = 'COVID-19 recovery')::numeric, 1)          AS covid_recovery,
       ROUND(100 * MAX(period_return) FILTER (WHERE event_name = '2022 rate-hike bear market')::numeric, 1) AS rate_hikes_2022,
       ROUND(100 * MAX(period_return) FILTER (WHERE event_name = 'AI-driven rally')::numeric, 1)            AS ai_rally
FROM   v_event_sector_performance
GROUP  BY sector
ORDER  BY CASE sector WHEN 'Benchmark' THEN 2 ELSE 1 END, sector;


SELECT event_name, rank_in_event, sector,
       ROUND((period_return * 100)::numeric, 1) AS return_pct,
       ROUND((vs_spy        * 100)::numeric, 1) AS vs_spy_pct,
       ROUND((max_drawdown  * 100)::numeric, 1) AS max_drawdown_pct
FROM   v_event_sector_performance
WHERE  event_name IN ('COVID-19 crash', '2022 rate-hike bear market')
ORDER  BY event_id, rank_in_event;


/* ---------------------------------------------------------------------------
   C7. SHARPE RATIO BY SECTOR
   --------------------------------------------------------------------------- */
SELECT sector, ROUND(sharpe_ratio::numeric, 2) AS sharpe_ratio
FROM   v_sector_risk_return
ORDER  BY sharpe_ratio DESC;


/* ---------------------------------------------------------------------------
   C8. SHARPE RATIO BY STOCK
   --------------------------------------------------------------------------- */
SELECT ticker || ' (' || sector || ')'                  AS label,
       ROUND(sharpe_ratio::numeric, 2)                  AS sharpe_ratio,
       ROUND((annual_return * 100)::numeric, 1)         AS annual_return_pct,
       ROUND((annual_vol    * 100)::numeric, 1)         AS annual_vol_pct
FROM   v_stock_risk_return
WHERE  sector <> 'Benchmark'
ORDER  BY sharpe_ratio DESC;


/* ---------------------------------------------------------------------------
   C9. CORRELATION OF DAILY SECTOR RETURNS (table - diversification)
   --------------------------------------------------------------------------- */
WITH w AS (
    SELECT trade_date,
           MAX(sector_return) FILTER (WHERE sector = 'Technology')  AS tech,
           MAX(sector_return) FILTER (WHERE sector = 'Financials')  AS fin,
           MAX(sector_return) FILTER (WHERE sector = 'Healthcare')  AS hlth,
           MAX(sector_return) FILTER (WHERE sector = 'Energy')      AS enrg,
           MAX(sector_return) FILTER (WHERE sector = 'Consumer')    AS cons,
           MAX(sector_return) FILTER (WHERE sector = 'Industrials') AS ind,
           MAX(sector_return) FILTER (WHERE sector = 'Benchmark')   AS spy
    FROM   v_sector_daily_returns
    GROUP  BY trade_date
)
SELECT 'Technology' AS sector, ROUND(CORR(tech,tech)::numeric,2) AS technology, ROUND(CORR(tech,fin)::numeric,2) AS financials, ROUND(CORR(tech,hlth)::numeric,2) AS healthcare, ROUND(CORR(tech,enrg)::numeric,2) AS energy, ROUND(CORR(tech,cons)::numeric,2) AS consumer, ROUND(CORR(tech,ind)::numeric,2) AS industrials, ROUND(CORR(tech,spy)::numeric,2) AS spy FROM w
UNION ALL SELECT 'Financials',  ROUND(CORR(fin,tech)::numeric,2),  ROUND(CORR(fin,fin)::numeric,2),  ROUND(CORR(fin,hlth)::numeric,2),  ROUND(CORR(fin,enrg)::numeric,2),  ROUND(CORR(fin,cons)::numeric,2),  ROUND(CORR(fin,ind)::numeric,2),  ROUND(CORR(fin,spy)::numeric,2)  FROM w
UNION ALL SELECT 'Healthcare',  ROUND(CORR(hlth,tech)::numeric,2), ROUND(CORR(hlth,fin)::numeric,2), ROUND(CORR(hlth,hlth)::numeric,2), ROUND(CORR(hlth,enrg)::numeric,2), ROUND(CORR(hlth,cons)::numeric,2), ROUND(CORR(hlth,ind)::numeric,2), ROUND(CORR(hlth,spy)::numeric,2) FROM w
UNION ALL SELECT 'Energy',      ROUND(CORR(enrg,tech)::numeric,2), ROUND(CORR(enrg,fin)::numeric,2), ROUND(CORR(enrg,hlth)::numeric,2), ROUND(CORR(enrg,enrg)::numeric,2), ROUND(CORR(enrg,cons)::numeric,2), ROUND(CORR(enrg,ind)::numeric,2), ROUND(CORR(enrg,spy)::numeric,2) FROM w
UNION ALL SELECT 'Consumer',    ROUND(CORR(cons,tech)::numeric,2), ROUND(CORR(cons,fin)::numeric,2), ROUND(CORR(cons,hlth)::numeric,2), ROUND(CORR(cons,enrg)::numeric,2), ROUND(CORR(cons,cons)::numeric,2), ROUND(CORR(cons,ind)::numeric,2), ROUND(CORR(cons,spy)::numeric,2) FROM w
UNION ALL SELECT 'Industrials', ROUND(CORR(ind,tech)::numeric,2),  ROUND(CORR(ind,fin)::numeric,2),  ROUND(CORR(ind,hlth)::numeric,2),  ROUND(CORR(ind,enrg)::numeric,2),  ROUND(CORR(ind,cons)::numeric,2),  ROUND(CORR(ind,ind)::numeric,2),  ROUND(CORR(ind,spy)::numeric,2)  FROM w
UNION ALL SELECT 'SPY',         ROUND(CORR(spy,tech)::numeric,2),  ROUND(CORR(spy,fin)::numeric,2),  ROUND(CORR(spy,hlth)::numeric,2),  ROUND(CORR(spy,enrg)::numeric,2),  ROUND(CORR(spy,cons)::numeric,2),  ROUND(CORR(spy,ind)::numeric,2),  ROUND(CORR(spy,spy)::numeric,2)  FROM w;
