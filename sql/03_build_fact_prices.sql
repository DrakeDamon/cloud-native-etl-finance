-- Cloud-Native ETL Finance Pipeline - Curated Price Facts with Analytics
-- AGENT C: BigQuery SQL for business logic and analytical calculations
--
-- PURPOSE: Transform raw price data into analytical fact table with:
--   - Moving averages (7, 30, 90 days)
--   - Daily returns and volatility
--   - Technical indicators
--
-- USAGE: Run this to create/refresh the analytical fact table
-- This should be run as a scheduled query to refresh daily
--
-- Instructions:
-- Run: bq query --use_legacy_sql=false < 03_build_fact_prices.sql

-- Create the curated fact table with analytical features
CREATE OR REPLACE TABLE fin_analytics.fact_prices
PARTITION BY price_date 
CLUSTER BY asset_id
OPTIONS(
  description="Curated price facts with moving averages, returns, and volatility calculations",
  labels=[("component", "fact"), ("agent", "c"), ("analytical", "true")]
)
AS

-- Step 1: Get daily closing prices (last price of each day)
WITH day_prices AS (
  SELECT
    DATE(ts) AS price_date,
    asset_id,
    -- Get the last price recorded for each day (most recent timestamp)
    LAST_VALUE(price) OVER (
      PARTITION BY asset_id, DATE(ts) 
      ORDER BY ts 
      ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS close_price,
    LAST_VALUE(volume) OVER (
      PARTITION BY asset_id, DATE(ts) 
      ORDER BY ts 
      ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS daily_volume,
    LAST_VALUE(market_cap) OVER (
      PARTITION BY asset_id, DATE(ts) 
      ORDER BY ts 
      ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS daily_market_cap
  FROM fin_analytics.fact_prices_raw
  WHERE ts >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 730 DAY) -- 2 years of data
),

-- Step 2: Deduplicate to one record per asset per day
daily_prices AS (
  SELECT DISTINCT 
    price_date, 
    asset_id, 
    close_price as close,
    daily_volume as volume,
    daily_market_cap as market_cap
  FROM day_prices
),

-- Step 3: Calculate daily returns first (to avoid nested window functions)
daily_returns AS (
  SELECT
    *,
    ROUND(
      SAFE_DIVIDE(
        close - LAG(close) OVER (PARTITION BY asset_id ORDER BY price_date),
        LAG(close) OVER (PARTITION BY asset_id ORDER BY price_date)
      ), 6
    ) AS daily_return
  FROM daily_prices
)

-- Step 4: Calculate analytical features
SELECT
  dr.price_date,
  dr.asset_id,
  dr.close,
  dr.volume,
  dr.market_cap,
  
  -- Moving averages
  ROUND(
    AVG(dr.close) OVER (
      PARTITION BY dr.asset_id 
      ORDER BY dr.price_date 
      ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ), 6
  ) AS ma7,
  
  ROUND(
    AVG(dr.close) OVER (
      PARTITION BY dr.asset_id 
      ORDER BY dr.price_date 
      ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
    ), 6
  ) AS ma30,
  
  ROUND(
    AVG(dr.close) OVER (
      PARTITION BY dr.asset_id 
      ORDER BY dr.price_date 
      ROWS BETWEEN 89 PRECEDING AND CURRENT ROW
    ), 6
  ) AS ma90,
  
  -- Daily return (already calculated)
  dr.daily_return,
  
  -- 30-day rolling volatility (standard deviation of daily returns)
  ROUND(
    STDDEV(dr.daily_return) OVER (
      PARTITION BY dr.asset_id 
      ORDER BY dr.price_date 
      ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
    ), 6
  ) AS volatility_30d,
  
  -- Price momentum indicators
  ROUND(
    SAFE_DIVIDE(dr.close, LAG(dr.close, 7) OVER (PARTITION BY dr.asset_id ORDER BY dr.price_date)) - 1, 6
  ) AS return_7d,
  
  ROUND(
    SAFE_DIVIDE(dr.close, LAG(dr.close, 30) OVER (PARTITION BY dr.asset_id ORDER BY dr.price_date)) - 1, 6
  ) AS return_30d,
  
  -- Technical indicators (simplified golden cross)
  FALSE AS golden_cross_signal,  -- Simplified for now to avoid complex nested functions
  
  -- Volume trend
  ROUND(
    SAFE_DIVIDE(
      dr.volume,
      AVG(dr.volume) OVER (
        PARTITION BY dr.asset_id 
        ORDER BY dr.price_date 
        ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
      )
    ), 2
  ) AS volume_ratio_30d,
  
  CURRENT_TIMESTAMP() AS calculated_at

FROM daily_returns dr
WHERE dr.close IS NOT NULL;