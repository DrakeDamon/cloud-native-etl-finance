-- Cloud-Native ETL Finance Pipeline - Asset Dimension Table
-- AGENT C: BigQuery SQL DDL/DML Implementation
--
-- PURPOSE: Create asset dimension table with cryptocurrency metadata
-- USAGE: Run this first to establish the asset dimension before loading facts
-- 
-- Instructions:
-- 1. Replace PROJECT_ID with your actual GCP project ID
-- 2. Run: bq query --use_legacy_sql=false < 01_create_dim_asset.sql

-- Create the asset dimension table
CREATE OR REPLACE TABLE fin_analytics.dim_asset (
  asset_id STRING NOT NULL OPTIONS(description="CoinGecko asset identifier (e.g., bitcoin)"),
  symbol STRING NOT NULL OPTIONS(description="Trading symbol (e.g., BTC)"),
  name STRING NOT NULL OPTIONS(description="Human-readable name (e.g., Bitcoin)"),
  category STRING OPTIONS(description="Asset category for grouping"),
  market_cap_rank INT64 OPTIONS(description="Current market cap ranking"),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP() OPTIONS(description="Record creation timestamp"),
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP() OPTIONS(description="Last update timestamp")
)
OPTIONS(
  description="Asset dimension table for cryptocurrency metadata and reference data",
  labels=[("component", "dimension"), ("agent", "c")]
);

-- Insert initial asset data for common cryptocurrencies
INSERT INTO fin_analytics.dim_asset (asset_id, symbol, name, category, market_cap_rank) VALUES
  ('bitcoin', 'BTC', 'Bitcoin', 'cryptocurrency', 1),
  ('ethereum', 'ETH', 'Ethereum', 'cryptocurrency', 2),
  ('tether', 'USDT', 'Tether', 'stablecoin', 3),
  ('binancecoin', 'BNB', 'BNB', 'exchange-token', 4),
  ('solana', 'SOL', 'Solana', 'cryptocurrency', 5),
  ('usd-coin', 'USDC', 'USD Coin', 'stablecoin', 6),
  ('xrp', 'XRP', 'XRP', 'cryptocurrency', 7),
  ('steth', 'STETH', 'Lido Staked Ether', 'liquid-staking', 8),
  ('dogecoin', 'DOGE', 'Dogecoin', 'meme-coin', 9),
  ('cardano', 'ADA', 'Cardano', 'cryptocurrency', 10),
  ('tron', 'TRX', 'TRON', 'cryptocurrency', 11),
  ('avalanche-2', 'AVAX', 'Avalanche', 'cryptocurrency', 12),
  ('shiba-inu', 'SHIB', 'Shiba Inu', 'meme-coin', 13),
  ('wrapped-bitcoin', 'WBTC', 'Wrapped Bitcoin', 'wrapped-token', 14),
  ('chainlink', 'LINK', 'Chainlink', 'oracle', 15),
  ('polkadot', 'DOT', 'Polkadot', 'cryptocurrency', 16),
  ('bitcoin-cash', 'BCH', 'Bitcoin Cash', 'cryptocurrency', 17),
  ('near', 'NEAR', 'NEAR Protocol', 'cryptocurrency', 18),
  ('uniswap', 'UNI', 'Uniswap', 'defi', 19),
  ('litecoin', 'LTC', 'Litecoin', 'cryptocurrency', 20);

-- Note: Search indexes can be created separately if needed:
-- CREATE SEARCH INDEX asset_search_idx ON fin_analytics.dim_asset(ALL COLUMNS);