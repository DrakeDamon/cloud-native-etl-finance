-- Rebuild fin_analytics.fact_prices from fin_analytics.stg_prices
-- Assumes stg_prices schema: timestamp, asset_id, price, volume, market_cap
-- This is a complete rebuild that processes all historical data

CREATE OR REPLACE TABLE `fin_analytics.fact_prices`
PARTITION BY price_date
CLUSTER BY asset_id AS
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
FROM signals;

-- Example verification queries:
-- SELECT asset_id, price_date, close, ma7, ma30, daily_return
-- FROM `fin_analytics.fact_prices`
-- ORDER BY price_date DESC
-- LIMIT 20;

-- SELECT 
--   asset_id,
--   COUNT(*) as days_of_data,
--   MIN(price_date) as first_date,
--   MAX(price_date) as last_date,
--   AVG(close) as avg_price,
--   MAX(golden_cross_signal) as has_golden_cross
-- FROM `fin_analytics.fact_prices`
-- GROUP BY asset_id
-- ORDER BY asset_id;