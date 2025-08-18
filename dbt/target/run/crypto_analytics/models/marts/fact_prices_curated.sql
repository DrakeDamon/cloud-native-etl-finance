

  create or replace view `fin-etl-project`.`fin_analytics`.`fact_prices_curated`
  OPTIONS()
  as -- Curated fact view pointing at your existing curated table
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
from `fin-etl-project.fin_analytics.fact_prices`;

