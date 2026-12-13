# FE 513 Final Project - The Primary Keys
# Downloads daily prices for 30 stocks and SPY from Yahoo Finance (2019-2025)
# and saves companies.csv and daily_prices.csv for loading into PostgreSQL.
# We ran this in Google Colab.

# In Colab, install yfinance first with:  !pip install -q yfinance

import time
import pandas as pd
import yfinance as yf
from google.colab import files

START, END = "2019-01-01", "2026-01-01"   # end date is exclusive, so 31 Dec 2025 is included

COMPANIES = {
    "AAPL":  ("Apple Inc.", "Technology", "Consumer Electronics"),
    "MSFT":  ("Microsoft Corporation", "Technology", "Software"),
    "NVDA":  ("NVIDIA Corporation", "Technology", "Semiconductors"),
    "GOOGL": ("Alphabet Inc. (Class A)", "Technology", "Internet Content & Information"),
    "META":  ("Meta Platforms, Inc.", "Technology", "Internet Content & Information"),
    "JPM":   ("JPMorgan Chase & Co.", "Financials", "Banks - Diversified"),
    "BAC":   ("Bank of America Corporation", "Financials", "Banks - Diversified"),
    "GS":    ("The Goldman Sachs Group, Inc.", "Financials", "Capital Markets"),
    "V":     ("Visa Inc.", "Financials", "Credit Services"),
    "MA":    ("Mastercard Incorporated", "Financials", "Credit Services"),
    "JNJ":   ("Johnson & Johnson", "Healthcare", "Drug Manufacturers"),
    "UNH":   ("UnitedHealth Group Inc.", "Healthcare", "Healthcare Plans"),
    "PFE":   ("Pfizer Inc.", "Healthcare", "Drug Manufacturers"),
    "MRK":   ("Merck & Co., Inc.", "Healthcare", "Drug Manufacturers"),
    "ABBV":  ("AbbVie Inc.", "Healthcare", "Drug Manufacturers"),
    "XOM":   ("Exxon Mobil Corporation", "Energy", "Oil & Gas Integrated"),
    "CVX":   ("Chevron Corporation", "Energy", "Oil & Gas Integrated"),
    "COP":   ("ConocoPhillips", "Energy", "Oil & Gas E&P"),
    "SLB":   ("SLB N.V.", "Energy", "Oil & Gas Equipment & Services"),
    "EOG":   ("EOG Resources, Inc.", "Energy", "Oil & Gas E&P"),
    "AMZN":  ("Amazon.com, Inc.", "Consumer", "Internet Retail"),
    "WMT":   ("Walmart Inc.", "Consumer", "Discount Stores"),
    "KO":    ("The Coca-Cola Company", "Consumer", "Beverages - Non-Alcoholic"),
    "PG":    ("The Procter & Gamble Company", "Consumer", "Household & Personal Products"),
    "MCD":   ("McDonald's Corporation", "Consumer", "Restaurants"),
    "CAT":   ("Caterpillar Inc.", "Industrials", "Farm & Heavy Construction Machinery"),
    "BA":    ("The Boeing Company", "Industrials", "Aerospace & Defense"),
    "GE":    ("GE Aerospace", "Industrials", "Aerospace & Defense"),
    "HON":   ("Honeywell International Inc.", "Industrials", "Conglomerates"),
    "UPS":   ("United Parcel Service, Inc.", "Industrials", "Integrated Freight & Logistics"),
    "SPY":   ("SPDR S&P 500 ETF Trust", "Benchmark", "Exchange Traded Fund"),
}

# companies.csv
pd.DataFrame([(t, *v) for t, v in COMPANIES.items()],
             columns=["ticker", "company_name", "sector", "industry"]
             ).to_csv("companies.csv", index=False)

# daily_prices.csv (one download per ticker, retried up to 3 times)
frames, failed = [], []
for t in COMPANIES:
    df = pd.DataFrame()
    for attempt in range(3):
        try:
            df = yf.download(t, start=START, end=END, auto_adjust=False,
                             actions=False, progress=False, threads=False)
            if not df.empty:
                break
        except Exception as e:
            print(t, "retrying:", e)
        time.sleep(2)
    if df.empty:
        failed.append(t); continue
    if isinstance(df.columns, pd.MultiIndex):
        df.columns = df.columns.get_level_values(0)
    df = df.reset_index().rename(columns={"Date": "trade_date", "Open": "open", "High": "high",
                                          "Low": "low", "Close": "close",
                                          "Adj Close": "adj_close", "Volume": "volume"})
    df["trade_date"] = pd.to_datetime(df["trade_date"]).dt.date
    df["ticker"] = t
    frames.append(df[["trade_date", "ticker", "open", "high", "low", "close", "adj_close", "volume"]])
    print(f"{t:<5} {len(df):,} rows")

prices = pd.concat(frames, ignore_index=True)
prices.to_csv("daily_prices.csv", index=False)
print(f"\nTotal: {len(prices):,} rows.  Failed tickers: {failed or 'none'}")

files.download("companies.csv")
files.download("daily_prices.csv")
