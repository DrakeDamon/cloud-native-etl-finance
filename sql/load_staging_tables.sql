-- Load data into staging tables from GCS bucket for different ETL modes
-- This script loads CSV files from different extraction modes into their respective staging tables

-- Load market_chart mode data into stg_prices
-- Schema: timestamp, asset_id, price, volume, market_cap
LOAD DATA INTO `fin_analytics.stg_prices`
FROM FILES (
  format = 'CSV',
  skip_leading_rows = 1,
  uris = ['gs://fin-etl-raw-${PROJECT_ID}/normalized/coingecko/*/market_chart_*.csv']
);

-- Load markets mode data into stg_markets_snapshot  
-- Schema: timestamp, asset_id, price, market_cap, volume, rank, price_change_24h
LOAD DATA INTO `fin_analytics.stg_markets_snapshot`
FROM FILES (
  format = 'CSV',
  skip_leading_rows = 1,
  uris = ['gs://fin-etl-raw-${PROJECT_ID}/normalized/coingecko/markets/markets_*.csv']
);

-- Load OHLC mode data into stg_ohlc
-- Schema: timestamp, asset_id, open, high, low, close
LOAD DATA INTO `fin_analytics.stg_ohlc`
FROM FILES (
  format = 'CSV',
  skip_leading_rows = 1,
  uris = ['gs://fin-etl-raw-${PROJECT_ID}/normalized/coingecko/*/ohlc_*.csv']
);

-- Load history mode data into stg_history_daily
-- Schema: date, asset_id, price, market_cap, volume
LOAD DATA INTO `fin_analytics.stg_history_daily`
FROM FILES (
  format = 'CSV',
  skip_leading_rows = 1,
  uris = ['gs://fin-etl-raw-${PROJECT_ID}/normalized/coingecko/*/history_*.csv']
);

-- Verification queries for loaded data
SELECT 
  'stg_prices' as table_name,
  COUNT(*) as total_rows,
  COUNT(DISTINCT asset_id) as unique_assets,
  MIN(timestamp) as earliest_data,
  MAX(timestamp) as latest_data
FROM `fin_analytics.stg_prices`
WHERE DATE(timestamp) = CURRENT_DATE()

UNION ALL

SELECT 
  'stg_markets_snapshot' as table_name,
  COUNT(*) as total_rows,
  COUNT(DISTINCT asset_id) as unique_assets,
  MIN(timestamp) as earliest_data,
  MAX(timestamp) as latest_data
FROM `fin_analytics.stg_markets_snapshot`
WHERE DATE(timestamp) = CURRENT_DATE()

UNION ALL

SELECT 
  'stg_ohlc' as table_name,
  COUNT(*) as total_rows,
  COUNT(DISTINCT asset_id) as unique_assets,
  MIN(timestamp) as earliest_data,
  MAX(timestamp) as latest_data
FROM `fin_analytics.stg_ohlc`
WHERE DATE(timestamp) = CURRENT_DATE()

UNION ALL

SELECT 
  'stg_history_daily' as table_name,
  COUNT(*) as total_rows,
  COUNT(DISTINCT asset_id) as unique_assets,
  MIN(TIMESTAMP(date)) as earliest_data,
  MAX(TIMESTAMP(date)) as latest_data
FROM `fin_analytics.stg_history_daily`
WHERE date = CURRENT_DATE()

ORDER BY table_name;