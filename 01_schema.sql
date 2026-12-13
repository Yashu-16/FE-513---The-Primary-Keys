/* ===========================================================================
   FE 513 - Sector Performance and Risk Analysis of U.S. Stocks (2019-2025)
   01_schema.sql
================================================================================*/

DROP VIEW  IF EXISTS v_event_sector_performance, v_sector_risk_return, v_stock_risk_return,
                     v_sector_max_drawdown, v_sector_drawdown, v_sector_volatility_yearly,
                     v_sector_volatility, v_sector_cumulative, v_monthly_sector_returns,
                     v_sector_daily_returns CASCADE;
DROP TABLE IF EXISTS monthly_returns, daily_returns, trading_calendar,
                     daily_prices, stg_daily_prices, market_events,
                     risk_free_rates, companies CASCADE;

-- ---------------------------------------------------------------------------
-- Dimension: companies
-- ---------------------------------------------------------------------------
CREATE TABLE companies (
    ticker        VARCHAR(10)  PRIMARY KEY,
    company_name  VARCHAR(100) NOT NULL,
    sector        VARCHAR(30)  NOT NULL
                  CHECK (sector IN ('Technology','Financials','Healthcare',
                                    'Energy','Consumer','Industrials','Benchmark')),
    industry      VARCHAR(100)
);

-- ---------------------------------------------------------------------------
-- Staging: raw CSV lands here unchanged 
-- ---------------------------------------------------------------------------
CREATE TABLE stg_daily_prices (
    trade_date  DATE,
    ticker      VARCHAR(10),
    open        NUMERIC,
    high        NUMERIC,
    low         NUMERIC,
    close       NUMERIC,
    adj_close   NUMERIC,
    volume      NUMERIC        
);

-- ---------------------------------------------------------------------------
-- Fact: cleaned daily prices
-- ---------------------------------------------------------------------------
CREATE TABLE daily_prices (
    ticker      VARCHAR(10)   NOT NULL REFERENCES companies(ticker),
    trade_date  DATE          NOT NULL,
    open        NUMERIC(14,4),
    high        NUMERIC(14,4),
    low         NUMERIC(14,4),
    close       NUMERIC(14,4) NOT NULL CHECK (close > 0),
    adj_close   NUMERIC(16,6) NOT NULL CHECK (adj_close > 0),
    volume      BIGINT        CHECK (volume >= 0),
    PRIMARY KEY (ticker, trade_date),
    CHECK (high IS NULL OR low IS NULL OR high >= low)
);

-- ---------------------------------------------------------------------------
-- Reference: annual risk-free rate (average 3-month U.S. T-bill, % per year)
-- ---------------------------------------------------------------------------
CREATE TABLE risk_free_rates (
    year          INT          PRIMARY KEY,
    annual_rate   NUMERIC(6,4) NOT NULL       -- decimal, e.g. 0.0206 = 2.06%
);
INSERT INTO risk_free_rates (year, annual_rate) VALUES
    (2019, 0.0206), (2020, 0.0035), (2021, 0.0005), (2022, 0.0202),
    (2023, 0.0507), (2024, 0.0497), (2025, 0.0407);

-- ---------------------------------------------------------------------------
-- Reference: market events analysed in the project
-- ---------------------------------------------------------------------------
CREATE TABLE market_events (
    event_id    SERIAL       PRIMARY KEY,
    event_name  VARCHAR(60)  NOT NULL UNIQUE,
    start_date  DATE         NOT NULL,
    end_date    DATE         NOT NULL,
    description TEXT,
    CHECK (end_date > start_date)
);
INSERT INTO market_events (event_name, start_date, end_date, description) VALUES
 ('COVID-19 crash',       '2020-02-19', '2020-03-23',
  'S&P 500 peak-to-trough fall at the start of the pandemic'),
 ('COVID-19 recovery',    '2020-03-23', '2020-12-31',
  'Rebound from the March 2020 low to year end'),
 ('2022 rate-hike bear market', '2022-01-03', '2022-10-12',
  'Fed tightening cycle; S&P 500 peak (3 Jan) to trough (12 Oct)'),
 ('AI-driven rally',      '2023-01-01', '2025-12-31',
  'Post-ChatGPT rally led by mega-cap technology');
