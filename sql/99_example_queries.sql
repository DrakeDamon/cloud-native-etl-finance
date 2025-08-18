-- Cloud-Native ETL Finance Pipeline - Example Analytical Queries
-- AGENT C: Sample queries for validation, analysis, and business insights
--
-- PURPOSE: Provide ready-to-use queries for:
--   - Data validation and quality checks
--   - Technical analysis and trading signals
--   - Risk assessment and portfolio analysis
--   - Performance comparison across assets
--
-- USAGE: Copy and run individual queries as needed

-- =============================================================================
-- DATA VALIDATION QUERIES
-- =============================================================================

-- 1. Data Quality Check: Record counts and date ranges
SELECT 
  'fact_prices_raw' as table_name,
  COUNT(*) as total_records,
  COUNT(DISTINCT asset_id) as unique_assets,
  MIN(DATE(ts)) as earliest_date,
  MAX(DATE(ts)) as latest_date,
  COUNT(DISTINCT DATE(ts)) as unique_days
FROM fin_analytics.fact_prices_raw

UNION ALL

SELECT 
  'fact_prices' as table_name,
  COUNT(*) as total_records,
  COUNT(DISTINCT asset_id) as unique_assets,
  MIN(price_date) as earliest_date,
  MAX(price_date) as latest_date,
  COUNT(DISTINCT price_date) as unique_days
FROM fin_analytics.fact_prices;

-- 2. Missing Data Analysis
SELECT 
  asset_id,
  COUNT(*) as total_days,
  COUNT(CASE WHEN close IS NULL THEN 1 END) as missing_prices,
  COUNT(CASE WHEN volume IS NULL THEN 1 END) as missing_volume,
  ROUND(COUNT(CASE WHEN close IS NULL THEN 1 END) / COUNT(*) * 100, 2) as pct_missing
FROM fin_analytics.fact_prices
WHERE price_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY)
GROUP BY asset_id
ORDER BY pct_missing DESC;

-- =============================================================================
-- TECHNICAL ANALYSIS QUERIES
-- =============================================================================

-- 3. Golden Cross Detection (7-day MA crosses above 30-day MA)
WITH golden_crosses AS (
  SELECT 
    asset_id,
    price_date,
    close,
    ma7,
    ma30,
    LAG(ma7) OVER (PARTITION BY asset_id ORDER BY price_date) as prev_ma7,
    LAG(ma30) OVER (PARTITION BY asset_id ORDER BY price_date) as prev_ma30
  FROM fin_analytics.fact_prices
  WHERE price_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 180 DAY)
)
SELECT 
  a.symbol,
  gc.asset_id,
  gc.price_date,
  ROUND(gc.close, 2) as price,
  ROUND(gc.ma7, 2) as ma7,
  ROUND(gc.ma30, 2) as ma30,
  ROUND((gc.close - LAG(gc.close, 30) OVER (PARTITION BY gc.asset_id ORDER BY gc.price_date)) / 
         LAG(gc.close, 30) OVER (PARTITION BY gc.asset_id ORDER BY gc.price_date) * 100, 2) as return_30d_pct
FROM golden_crosses gc
JOIN fin_analytics.dim_asset a ON gc.asset_id = a.asset_id
WHERE gc.prev_ma7 < gc.prev_ma30 
  AND gc.ma7 >= gc.ma30
ORDER BY gc.price_date DESC;

-- 4. Volatility Ranking (Most volatile assets in last 30 days)
SELECT 
  a.symbol,
  fp.asset_id,
  ROUND(AVG(fp.volatility_30d), 6) as avg_volatility_30d,
  ROUND(MAX(fp.volatility_30d), 6) as max_volatility_30d,
  ROUND(AVG(ABS(fp.daily_return)), 6) as avg_abs_daily_return,
  COUNT(*) as trading_days
FROM fin_analytics.fact_prices fp
JOIN fin_analytics.dim_asset a ON fp.asset_id = a.asset_id
WHERE fp.price_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY)
  AND fp.volatility_30d IS NOT NULL
GROUP BY a.symbol, fp.asset_id
ORDER BY avg_volatility_30d DESC
LIMIT 10;

-- =============================================================================
-- PERFORMANCE ANALYSIS QUERIES
-- =============================================================================

-- 5. Asset Performance Comparison (Last 30 days)
SELECT 
  a.symbol,
  fp.asset_id,
  ROUND(MIN(fp.close), 2) as min_price_30d,
  ROUND(MAX(fp.close), 2) as max_price_30d,
  ROUND(LAST_VALUE(fp.close) OVER (PARTITION BY fp.asset_id ORDER BY fp.price_date 
                                  ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING), 2) as current_price,
  ROUND(AVG(fp.daily_return) * 100, 3) as avg_daily_return_pct,
  ROUND(STDDEV(fp.daily_return) * 100, 3) as daily_volatility_pct,
  ROUND((MAX(fp.close) - MIN(fp.close)) / MIN(fp.close) * 100, 2) as price_range_pct
FROM fin_analytics.fact_prices fp
JOIN fin_analytics.dim_asset a ON fp.asset_id = a.asset_id
WHERE fp.price_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY)
GROUP BY a.symbol, fp.asset_id
ORDER BY avg_daily_return_pct DESC;

-- 6. Worst Drawdowns in Last 180 Days
SELECT 
  a.symbol,
  fp.asset_id,
  fp.price_date,
  ROUND(fp.close, 2) as price,
  ROUND(fp.daily_return * 100, 2) as daily_return_pct,
  ROUND(fp.return_7d * 100, 2) as return_7d_pct,
  ROUND(fp.return_30d * 100, 2) as return_30d_pct
FROM fin_analytics.fact_prices fp
JOIN fin_analytics.dim_asset a ON fp.asset_id = a.asset_id
WHERE fp.price_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 180 DAY)
  AND fp.daily_return IS NOT NULL
ORDER BY fp.daily_return ASC
LIMIT 20;

-- =============================================================================
-- CORRELATION AND PORTFOLIO ANALYSIS
-- =============================================================================

-- 7. Price Correlation Between Bitcoin and Other Assets
WITH btc_prices AS (
  SELECT price_date, close as btc_close
  FROM fin_analytics.fact_prices
  WHERE asset_id = 'bitcoin'
    AND price_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 90 DAY)
),
other_prices AS (
  SELECT asset_id, price_date, close
  FROM fin_analytics.fact_prices
  WHERE asset_id != 'bitcoin'
    AND price_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 90 DAY)
)
SELECT 
  a.symbol,
  op.asset_id,
  COUNT(*) as observation_days,
  ROUND(CORR(btc.btc_close, op.close), 4) as correlation_with_btc
FROM other_prices op
JOIN btc_prices btc ON op.price_date = btc.price_date
JOIN fin_analytics.dim_asset a ON op.asset_id = a.asset_id
GROUP BY a.symbol, op.asset_id
HAVING COUNT(*) >= 30  -- At least 30 days of data
ORDER BY correlation_with_btc DESC;

-- =============================================================================
-- MARKET SNAPSHOT QUERIES (if markets mode data available)
-- =============================================================================

-- 8. Current Market Rankings (from markets mode data)
SELECT 
  a.symbol,
  sms.asset_id,
  ROUND(sms.price, 2) as current_price,
  sms.rank as market_cap_rank,
  ROUND(sms.market_cap / 1000000000, 2) as market_cap_billions,
  ROUND(sms.price_change_24h, 2) as change_24h_pct,
  ROUND(sms.total_volume / 1000000, 2) as volume_24h_millions,
  sms.ts as snapshot_time
FROM fin_analytics.stg_markets_snapshot sms
JOIN fin_analytics.dim_asset a ON sms.asset_id = a.asset_id
WHERE DATE(sms.ts) = (SELECT MAX(DATE(ts)) FROM fin_analytics.stg_markets_snapshot)
ORDER BY sms.rank ASC;

-- =============================================================================
-- OHLC TECHNICAL ANALYSIS (if ohlc mode data available)
-- =============================================================================

-- 9. OHLC Pattern Analysis - Doji Candles (Open ≈ Close)
SELECT 
  a.symbol,
  ohlc.asset_id,
  DATE(ohlc.ts) as trade_date,
  ROUND(ohlc.open, 2) as open_price,
  ROUND(ohlc.high, 2) as high_price,
  ROUND(ohlc.low, 2) as low_price,
  ROUND(ohlc.close, 2) as close_price,
  ROUND(ABS(ohlc.close - ohlc.open) / ohlc.open * 100, 3) as body_size_pct,
  ROUND((ohlc.high - ohlc.low) / ohlc.open * 100, 2) as range_pct
FROM fin_analytics.stg_ohlc ohlc
JOIN fin_analytics.dim_asset a ON ohlc.asset_id = a.asset_id
WHERE DATE(ohlc.ts) >= DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY)
  AND ABS(ohlc.close - ohlc.open) / ohlc.open < 0.005  -- Body less than 0.5% of price
ORDER BY trade_date DESC, body_size_pct ASC;

-- =============================================================================
-- SCHEDULED QUERY SUGGESTIONS
-- =============================================================================

-- 10. Daily Portfolio Summary (suitable for scheduled reporting)
SELECT 
  CURRENT_DATE() as report_date,
  COUNT(DISTINCT fp.asset_id) as assets_tracked,
  ROUND(AVG(fp.daily_return) * 100, 3) as avg_daily_return_pct,
  ROUND(STDDEV(fp.daily_return) * 100, 3) as market_volatility_pct,
  COUNT(CASE WHEN fp.daily_return > 0 THEN 1 END) as gainers,
  COUNT(CASE WHEN fp.daily_return < 0 THEN 1 END) as losers,
  ROUND(MAX(fp.daily_return) * 100, 2) as best_performer_pct,
  ROUND(MIN(fp.daily_return) * 100, 2) as worst_performer_pct
FROM fin_analytics.fact_prices fp
WHERE fp.price_date = DATE_SUB(CURRENT_DATE(), INTERVAL 1 DAY)  -- Yesterday's data
  AND fp.daily_return IS NOT NULL;