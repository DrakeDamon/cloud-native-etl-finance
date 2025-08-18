-- Cloud-Native ETL Finance Pipeline - Multi-Mode Staging Tables
-- AGENT C: BigQuery SQL DDL for markets, ohlc, and history data
--
-- PURPOSE: Create staging tables for new extraction modes (markets, ohlc, history)
-- USAGE: Run after 02_create_fact_prices_raw.sql
--
-- Instructions:
-- Run: bq query --use_legacy_sql=false < 02b_create_multi_mode_tables.sql

-- Markets snapshot table (from markets mode)
CREATE OR REPLACE TABLE fin_analytics.stg_markets_snapshot (
  ts TIMESTAMP NOT NULL OPTIONS(description="Snapshot timestamp"),
  asset_id STRING NOT NULL OPTIONS(description="Asset identifier, references dim_asset.asset_id"),
  price NUMERIC OPTIONS(description="Current price in USD"),
  market_cap NUMERIC OPTIONS(description="Market capitalization in USD"),
  total_volume NUMERIC OPTIONS(description="24h trading volume in USD"),
  rank INT64 OPTIONS(description="Market cap rank"),
  price_change_24h NUMERIC OPTIONS(description="24h price change percentage"),
  data_source STRING DEFAULT 'coingecko' OPTIONS(description="Source of the data"),
  extraction_mode STRING DEFAULT 'markets' OPTIONS(description="ETL extraction mode used"),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP() OPTIONS(description="Record insertion timestamp")
)
PARTITION BY DATE(ts)
CLUSTER BY asset_id, rank
OPTIONS(
  description="Market snapshot data from CoinGecko markets endpoint. Ideal for current market conditions and rankings.",
  labels=[("component", "fact"), ("agent", "c"), ("mode", "markets")]
);

-- OHLC candlestick table (from ohlc mode)
CREATE OR REPLACE TABLE fin_analytics.stg_ohlc (
  ts TIMESTAMP NOT NULL OPTIONS(description="Candlestick timestamp"),
  asset_id STRING NOT NULL OPTIONS(description="Asset identifier, references dim_asset.asset_id"),
  open NUMERIC NOT NULL OPTIONS(description="Opening price"),
  high NUMERIC NOT NULL OPTIONS(description="Highest price in period"),
  low NUMERIC NOT NULL OPTIONS(description="Lowest price in period"),
  close NUMERIC NOT NULL OPTIONS(description="Closing price"),
  data_source STRING DEFAULT 'coingecko' OPTIONS(description="Source of the data"),
  extraction_mode STRING DEFAULT 'ohlc' OPTIONS(description="ETL extraction mode used"),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP() OPTIONS(description="Record insertion timestamp")
)
PARTITION BY DATE(ts)
CLUSTER BY asset_id, DATE(ts)
OPTIONS(
  description="OHLC candlestick data from CoinGecko ohlc endpoint. Used for technical analysis and charting.",
  labels=[("component", "fact"), ("agent", "c"), ("mode", "ohlc")]
);

-- Daily history snapshots table (from history mode)
CREATE OR REPLACE TABLE fin_analytics.stg_history_daily (
  date_snapshot DATE NOT NULL OPTIONS(description="Snapshot date (DD-MM-YYYY from API)"),
  asset_id STRING NOT NULL OPTIONS(description="Asset identifier, references dim_asset.asset_id"),
  price NUMERIC OPTIONS(description="Price on the snapshot date"),
  market_cap NUMERIC OPTIONS(description="Market cap on the snapshot date"),
  volume NUMERIC OPTIONS(description="24h volume on the snapshot date"),
  data_source STRING DEFAULT 'coingecko' OPTIONS(description="Source of the data"),
  extraction_mode STRING DEFAULT 'history' OPTIONS(description="ETL extraction mode used"),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP() OPTIONS(description="Record insertion timestamp")
)
PARTITION BY date_snapshot
CLUSTER BY asset_id
OPTIONS(
  description="Daily historical snapshots from CoinGecko history endpoint. Point-in-time daily data.",
  labels=[("component", "fact"), ("agent", "c"), ("mode", "history")]
);

-- Create a unified view across all data sources
CREATE OR REPLACE VIEW fin_analytics.vw_all_price_data AS
SELECT 
  ts as timestamp,
  asset_id,
  price,
  volume,
  market_cap,
  'market_chart' as source_mode,
  created_at
FROM fin_analytics.fact_prices_raw

UNION ALL

SELECT 
  ts as timestamp,
  asset_id,
  price,
  total_volume as volume,
  market_cap,
  'markets' as source_mode,
  created_at
FROM fin_analytics.stg_markets_snapshot

UNION ALL

SELECT 
  ts as timestamp,
  asset_id,
  close as price,
  NULL as volume,
  NULL as market_cap,
  'ohlc' as source_mode,
  created_at
FROM fin_analytics.stg_ohlc

UNION ALL

SELECT 
  TIMESTAMP(date_snapshot) as timestamp,
  asset_id,
  price,
  volume,
  market_cap,
  'history' as source_mode,
  created_at
FROM fin_analytics.stg_history_daily;