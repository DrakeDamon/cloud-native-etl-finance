select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
    



select price
from `fin-etl-project`.`fin_analytics`.`stg_prices`
where price is null



      
    ) dbt_internal_test