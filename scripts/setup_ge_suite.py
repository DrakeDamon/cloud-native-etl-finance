#!/usr/bin/env python3
import os
import great_expectations as gx
from great_expectations.core.expectation_suite import ExpectationSuite
from great_expectations.core.expectation_configuration import ExpectationConfiguration

# Ensure environment variable is set
PROJECT_ID = os.environ.get("GCP_PROJECT_ID")
if not PROJECT_ID:
    print("GCP_PROJECT_ID environment variable must be set")
    exit(1)

# Get context
context = gx.get_context(context_root_dir="great_expectations")

# Create expectation suite
try:
    suite = context.get_expectation_suite("fact_prices_suite")
    print("Found existing suite, updating...")
except:
    suite = ExpectationSuite(expectation_suite_name="fact_prices_suite")
    print("Creating new suite...")

# Add expectations to the suite
suite.add_expectation(ExpectationConfiguration(
    expectation_type="expect_table_row_count_to_be_between",
    kwargs={"min_value": 10, "max_value": None}
))

suite.add_expectation(ExpectationConfiguration(
    expectation_type="expect_column_values_to_not_be_null",
    kwargs={"column": "price_date"}
))

suite.add_expectation(ExpectationConfiguration(
    expectation_type="expect_column_values_to_not_be_null", 
    kwargs={"column": "asset_id"}
))

suite.add_expectation(ExpectationConfiguration(
    expectation_type="expect_column_values_to_be_between",
    kwargs={"column": "close", "min_value": 0, "strict_min": True}
))

# Save the suite
context.save_expectation_suite(suite)

# Create and save checkpoint - try to delete existing first
try:
    context.delete_checkpoint("fact_prices_checkpoint")
except:
    pass

checkpoint_config = {
    "name": "fact_prices_checkpoint",
    "config_version": 1.0,
    "class_name": "Checkpoint",
    "run_name_template": "%Y%m%d-%H%M%S-fact_prices",
    "validations": [
        {
            "batch_request": {
                "datasource_name": "bigquery_fin",
                "data_connector_name": "default_inferred_data_connector_name",
                "data_asset_name": "fin_analytics.fact_prices"
            },
            "expectation_suite_name": "fact_prices_suite"
        }
    ]
}

context.add_checkpoint(**checkpoint_config)

print("✅ Great Expectations suite and checkpoint created successfully")
print(f"Available expectation suites: {context.list_expectation_suite_names()}")
print(f"Available checkpoints: {context.list_checkpoints()}")