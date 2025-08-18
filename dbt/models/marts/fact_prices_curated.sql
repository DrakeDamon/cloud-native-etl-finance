-- Curated fact view pointing at your existing curated table
select
  price_date,
  asset_id,
  close,
  volume,
  market_cap,
  ma7,
  ma30,
  ma90,
  daily_return,
  volatility_30d,
  return_7d,
  return_30d,
  golden_cross_signal,
  volume_ratio_30d,
  calculated_at
from `{{ env_var('GCP_PROJECT_ID') }}.fin_analytics.fact_prices`