-- Cloud-Native ETL Finance Pipeline - Raw Price Facts Table
-- AGENT C: BigQuery SQL DDL for staging price data
--
-- PURPOSE: Create raw fact table for time-series price data from market_chart mode
-- USAGE: This table receives data from ETL pipeline CSV uploads
--
-- Instructions:
-- 1. Run after creating the dataset: bq mk --location=US fin_analytics
-- 2. Run: bq query --use_legacy_sql=false < 02_create_fact_prices_raw.sql

-- Raw price facts table from market_chart mode
CREATE OR REPLACE TABLE fin_analytics.fact_prices_raw (
  ts TIMESTAMP NOT NULL OPTIONS(description="Price timestamp from CoinGecko API"),
  asset_id STRING NOT NULL OPTIONS(description="Asset identifier, references dim_asset.asset_id"),
  price NUMERIC NOT NULL OPTIONS(description="Price in USD (or specified vs_currency)"),
  volume NUMERIC OPTIONS(description="24h trading volume in USD"),
  market_cap NUMERIC OPTIONS(description="Market capitalization in USD"),
  data_source STRING DEFAULT 'coingecko' OPTIONS(description="Source of the data"),
  extraction_mode STRING DEFAULT 'market_chart' OPTIONS(description="ETL extraction mode used"),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP() OPTIONS(description="Record insertion timestamp")
)
PARTITION BY DATE(ts)
CLUSTER BY asset_id, DATE(ts)
OPTIONS(
  description="Raw price time-series data from CoinGecko market_chart endpoint. Partitioned by date for optimal query performance.",
  labels=[("component", "fact"), ("agent", "c"), ("mode", "market_chart")]
);

-- Create external table for direct CSV access (optional)
-- Uncomment and adjust GCS bucket path as needed:
/*
CREATE OR REPLACE EXTERNAL TABLE fin_analytics.prices_external
OPTIONS (
  format = 'CSV',
  uris = ['gs://fin-etl-raw-*/normalized/coingecko/*/*.csv'],
  skip_leading_rows = 1
)
AS SELECT * FROM fin_analytics.fact_prices_raw LIMIT 0;
*/