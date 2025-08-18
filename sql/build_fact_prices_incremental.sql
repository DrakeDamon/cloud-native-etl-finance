-- Incremental refresh of fin_analytics.fact_prices
-- Recomputes only recent days (default 120) but includes padding so moving averages are correct
-- Usage: bq query --parameter=since_days:INT64:60 < sql/build_fact_prices_incremental.sql

DECLARE since_days INT64 DEFAULT @since_days; -- provided via CLI param
DECLARE since DATE DEFAULT DATE_SUB(CURRENT_DATE(), INTERVAL since_days DAY);

-- Create temporary table with recalculated data
CREATE TEMP TABLE recent_fact
AS
WITH ranked AS (
  SELECT
    asset_id,
    DATE(timestamp) AS price_date,
    timestamp,
    price,
    volume,
    market_cap,
    ROW_NUMBER() OVER (
      PARTITION BY asset_id, DATE(timestamp)
      ORDER BY timestamp DESC
    ) AS rn
  FROM `fin_analytics.stg_prices`
  WHERE DATE(timestamp) >= DATE_SUB(since, INTERVAL 100 DAY) -- padding for rolling windows
),
daily AS (
  -- "close" = last observation of the day per asset
  SELECT
    price_date,
    asset_id,
    CAST(price AS NUMERIC)  AS close,
    CAST(volume AS NUMERIC) AS volume,
    CAST(market_cap AS NUMERIC) AS market_cap
  FROM ranked
  WHERE rn = 1
),
feats AS (
  SELECT
    d.*,
    -- moving averages
    AVG(close) OVER (PARTITION BY asset_id ORDER BY price_date
                     ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)  AS ma7,
    AVG(close) OVER (PARTITION BY asset_id ORDER BY price_date
                     ROWS BETWEEN 29 PRECEDING AND CURRENT ROW) AS ma30,
    AVG(close) OVER (PARTITION BY asset_id ORDER BY price_date
                     ROWS BETWEEN 89 PRECEDING AND CURRENT ROW) AS ma90,

    -- daily return
    SAFE_DIVIDE(
      close - LAG(close) OVER (PARTITION BY asset_id ORDER BY price_date),
      LAG(close)         OVER (PARTITION BY asset_id ORDER BY price_date)
    ) AS daily_return,

    -- 30d volatility (stddev of close)
    STDDEV_SAMP(close) OVER (PARTITION BY asset_id ORDER BY price_date
                             ROWS BETWEEN 29 PRECEDING AND CURRENT ROW) AS volatility_30d,

    -- cumulative returns
    SAFE_DIVIDE(close - LAG(close, 7)  OVER (PARTITION BY asset_id ORDER BY price_date),
                LAG(close, 7)          OVER (PARTITION BY asset_id ORDER BY price_date)) AS return_7d,
    SAFE_DIVIDE(close - LAG(close, 30) OVER (PARTITION BY asset_id ORDER BY price_date),
                LAG(close, 30)         OVER (PARTITION BY asset_id ORDER BY price_date)) AS return_30d
  FROM daily d
),
signals AS (
  SELECT
    *,
    CASE
      WHEN LAG(ma7)  OVER (PARTITION BY asset_id ORDER BY price_date) <
           LAG(ma30) OVER (PARTITION BY asset_id ORDER BY price_date)
       AND ma7 >= ma30
      THEN TRUE ELSE FALSE
    END AS golden_cross_signal,
    SAFE_DIVIDE(
      volume,
      AVG(volume) OVER (PARTITION BY asset_id ORDER BY price_date
                        ROWS BETWEEN 29 PRECEDING AND CURRENT ROW)
    ) AS volume_ratio_30d
  FROM feats
)
SELECT
  price_date,
  asset_id,
  close,
  volume,
  market_cap,
  ma7,
  ma30,
  ma90,
  daily_return,
  CAST(volatility_30d AS FLOAT64) AS volatility_30d,
  return_7d,
  return_30d,
  golden_cross_signal,
  volume_ratio_30d,
  CURRENT_TIMESTAMP() AS calculated_at
FROM signals
WHERE price_date >= since;

-- Replace recent partitions in transaction
BEGIN TRANSACTION;
  -- Delete existing data for the refresh period
  DELETE FROM `fin_analytics.fact_prices`
  WHERE price_date >= since;

  -- Insert recalculated data
  INSERT INTO `fin_analytics.fact_prices`
  SELECT * FROM recent_fact;
COMMIT TRANSACTION;

-- Verification query
SELECT 
  CONCAT('Incremental refresh completed for ', CAST(since_days AS STRING), ' days') AS status,
  COUNT(*) as rows_updated,
  MIN(price_date) as earliest_updated,
  MAX(price_date) as latest_updated,
  COUNT(DISTINCT asset_id) as assets_updated
FROM `fin_analytics.fact_prices`
WHERE price_date >= since
  AND calculated_at >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 MINUTE);