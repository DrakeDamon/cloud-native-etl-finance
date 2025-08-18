-- Create staging table for raw daily price data from ETL extractor
-- This table receives direct CSV uploads from the extraction pipeline
-- Schema matches the normalized CSV output: timestamp, asset_id, price, volume, market_cap

CREATE TABLE IF NOT EXISTS `fin_analytics.stg_prices` (
  timestamp   TIMESTAMP,
  asset_id    STRING,
  price       NUMERIC,
  volume      NUMERIC,
  market_cap  NUMERIC
)
PARTITION BY DATE(timestamp)
CLUSTER BY asset_id
OPTIONS (
  description = "Staging table for raw cryptocurrency price data from CoinGecko ETL pipeline",
  labels = [("component", "staging"), ("source", "coingecko"), ("team", "analytics")]
);

-- Create indexes for common query patterns
-- Note: BigQuery automatically optimizes based on partitioning and clustering

-- Example load command for reference:
-- bq load --project_id=$GCP_PROJECT_ID \
--   --source_format=CSV --skip_leading_rows=1 --autodetect \
--   fin_analytics.stg_prices \
--   ./data/normalized/coingecko/bitcoin/*.csv

-- Quick verification query:
-- SELECT 
--   COUNT(*) as total_rows,
--   COUNT(DISTINCT asset_id) as unique_assets,
--   MIN(timestamp) as earliest_data,
--   MAX(timestamp) as latest_data,
--   MIN(DATE(timestamp)) as earliest_date,
--   MAX(DATE(timestamp)) as latest_date
-- FROM fin_analytics.stg_prices;