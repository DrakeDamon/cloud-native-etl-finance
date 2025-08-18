#!/usr/bin/env python3
import os, json, sys
from datetime import datetime, timezone

import great_expectations as gx
from great_expectations.core.batch import BatchRequest
from great_expectations.checkpoint import SimpleCheckpoint
from google.cloud import bigquery

PROJECT_ID = os.environ.get("GCP_PROJECT_ID")
if not PROJECT_ID:
    print("GCP_PROJECT_ID is not set", file=sys.stderr)
    sys.exit(1)

GE_ROOT = "great_expectations"

def main():
    # 1) Load context
    context = gx.get_context(context_root_dir=GE_ROOT)

    # 1b) Ensure datasource exists
    datasource_name = "bigquery_fin"
    if datasource_name not in context.datasources:
        datasource_config = {
            "name": datasource_name,
            "class_name": "Datasource",
            "execution_engine": {
                "class_name": "SqlAlchemyExecutionEngine",
                "connection_string": f"bigquery://{PROJECT_ID}/fin_analytics"
            },
            "data_connectors": {
                "default_inferred_data_connector_name": {
                    "class_name": "InferredAssetSqlDataConnector",
                    "include_schema_name": True
                }
            }
        }
        context.add_datasource(**datasource_config)

    # 2) Build batch request to curated table
    batch_request = BatchRequest(
        datasource_name="bigquery_fin",
        data_connector_name="default_inferred_data_connector_name",
        data_asset_name="fin_analytics.fact_prices",  # schema.table (include_schema_name:true)
    )

    suite_name = "fact_prices_suite"

    # 3) Ensure expectation suite exists (create/update via Validator API)
    try:
        validator = context.get_validator(
            batch_request=batch_request,
            expectation_suite_name=suite_name
        )
    except Exception:
        # Suite doesn't exist yet; create it via validator
        validator = context.get_validator(
            batch_request=batch_request,
            create_expectation_suite_with_name=suite_name
        )

    # Clear existing expectations to avoid duplicates on successive runs
    try:
        context.delete_expectation_suite(expectation_suite_name=suite_name)
    except:
        pass  # Suite doesn't exist yet
    validator = context.get_validator(
        batch_request=batch_request,
        create_expectation_suite_with_name=suite_name
    )

    # 4) Add expectations (your 4 checks)
    validator.expect_table_row_count_to_be_between(min_value=10, max_value=None)
    validator.expect_column_values_to_not_be_null(column="price_date")
    validator.expect_column_values_to_not_be_null(column="asset_id")
    validator.expect_column_values_to_be_between(column="close", min_value=0, strict_min=True)

    # Persist suite to expectations store (filesystem)
    validator.save_expectation_suite(discard_failed_expectations=False)

    # 5) Build an inline checkpoint and run
    checkpoint = SimpleCheckpoint(
        name="fact_prices_checkpoint",            # name can be reused; not persisted
        data_context=context,
        validations=[{
            "batch_request": batch_request,
            "expectation_suite_name": suite_name,
        }],
    )

    results = checkpoint.run()
    success = results["success"]

    # 6) Write a quick PASS/FAIL row to BigQuery
    client = bigquery.Client(project=PROJECT_ID)
    table_id = f"{PROJECT_ID}.fin_analytics.data_quality_log"
    schema = [
        bigquery.SchemaField("check_timestamp", "TIMESTAMP"),
        bigquery.SchemaField("suite_name", "STRING"),
        bigquery.SchemaField("status", "STRING"),
        bigquery.SchemaField("statistics", "JSON"),
    ]
    try:
        client.get_table(table_id)
    except Exception:
        client.create_table(bigquery.Table(table_id, schema=schema))

    row = {
        "check_timestamp": datetime.now(timezone.utc).isoformat(),
        "suite_name": suite_name,
        "status": "PASS" if success else "FAIL",
        "statistics": json.dumps(results.get("statistics", {})),
    }
    errors = client.insert_rows_json(table_id, [row])
    if errors:
        print("BQ insert errors:", errors, file=sys.stderr)

    print("GE checkpoint success:", success)
    sys.exit(0 if success else 1)

if __name__ == "__main__":
    main()