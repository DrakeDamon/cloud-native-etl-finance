-- Pass-through view of your raw staging table
select
  timestamp,
  asset_id,
  price,
  volume,
  market_cap
from `fin-etl-project.fin_analytics.fact_prices_raw`