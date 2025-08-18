

  create or replace view `fin-etl-project`.`fin_analytics`.`dim_asset`
  OPTIONS()
  as -- Simple dimension from observed assets in stg_prices
select distinct
  asset_id,
  upper(substr(asset_id, 1, 3)) as symbol_guess,
  asset_id as asset_name
from `fin-etl-project`.`fin_analytics`.`stg_prices`;

