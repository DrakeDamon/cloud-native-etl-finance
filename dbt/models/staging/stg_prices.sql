-- Pass-through view of your raw staging table
select
  timestamp,
  asset_id,
  price,
  volume,
  market_cap
from `{{ env_var('GCP_PROJECT_ID') }}.fin_analytics.fact_prices_raw`