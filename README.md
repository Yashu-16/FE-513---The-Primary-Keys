# Sector Performance and Risk Analysis of U.S. Stocks (2019–2025)

FE 513 Financial Lab: Database Design, Final Project. Team: The Primary Keys (Harsh Adivrekar, Pranil Pawar, Sanat Kandalkar, Yash Randhe).

We compare six U.S. market sectors (5 stocks each) against SPY using daily prices from Yahoo Finance. All cleaning and analysis is done in PostgreSQL.

## Files and run order

| File | What it does |
| --- | --- |
| `00_download_data.py` | Downloads the prices with `yfinance` and writes `companies.csv` and `daily_prices.csv` (we ran it in Google Colab) |
| `01_schema.sql` | Tables, keys, constraints, risk-free rates and market events |
| `02_load_data_pgadmin.sql` | Empties the tables; the CSVs are then imported with pgAdmin's Import/Export tool |
| `03_data_cleaning.sql` | Data quality checks, clean insert into `daily_prices`, trading calendar, indexes |
| `04_returns.sql` | `daily_returns` and `monthly_returns` tables |
| `05_views.sql` | Sector returns, volatility, drawdown and Sharpe ratio views |
| `06_event_analysis.sql` | Sector performance in the 2020 crash, 2022 rate hikes and other events |
| `08_risk_factors.sql` | Beta, R², VaR/CVaR, downside deviation and risk flags |
| `07_charts_pgadmin.sql` | Key findings and the data behind our charts |

Run the SQL files in pgAdmin in the order above (01 to 06, then 08, then 07). Tested on PostgreSQL 18.
