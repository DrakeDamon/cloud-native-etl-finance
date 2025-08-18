
    
    

with dbt_test__target as (

  select asset_id as unique_field
  from `fin-etl-project`.`fin_analytics`.`dim_asset`
  where asset_id is not null

)

select
    unique_field,
    count(*) as n_records

from dbt_test__target
group by unique_field
having count(*) > 1


