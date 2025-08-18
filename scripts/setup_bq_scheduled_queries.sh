#!/bin/bash
# Cloud-Native ETL Finance Pipeline - BigQuery Scheduled Queries Setup
# Setup automated BigQuery scheduled queries for data pipeline refresh
#
# PURPOSE: Configure BigQuery scheduled queries to refresh staging and fact tables
# USAGE: ./scripts/setup_bq_scheduled_queries.sh [PROJECT_ID] [REGION]
#
# Prerequisites:
# 1. BigQuery dataset and tables exist
# 2. Service account with BigQuery permissions

set -e

# Configuration with environment variable fallback
PROJECT_ID="${1:-${GCP_PROJECT_ID:-$PROJECT_ID}}"
REGION="${2:-${REGION:-us-central1}}"
DATASET="fin_analytics"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}ℹ INFO:${NC} $1"
}

log_success() {
    echo -e "${GREEN}✅ SUCCESS:${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}⚠ WARNING:${NC} $1"
}

log_error() {
    echo -e "${RED}❌ ERROR:${NC} $1"
}

# Validation
if [[ -z "$PROJECT_ID" ]]; then
    log_error "PROJECT_ID is required"
    echo "Usage: $0 [PROJECT_ID] [REGION]"
    echo "   or: set GCP_PROJECT_ID environment variable"
    exit 1
fi

log_info "Setting up BigQuery scheduled queries for ETL pipeline"
log_info "Project: $PROJECT_ID"
log_info "Dataset: $DATASET"

# Set the active project
gcloud config set project "$PROJECT_ID"

# Function to create a scheduled query
create_scheduled_query() {
    local query_name="$1"
    local schedule="$2"
    local sql_file="$3"
    local description="$4"
    
    log_info "Creating scheduled query: $query_name"
    log_info "Schedule: $schedule"
    
    if [[ ! -f "$sql_file" ]]; then
        log_error "SQL file not found: $sql_file"
        return 1
    fi
    
    # Check if scheduled query already exists
    existing_query=$(bq ls --transfer_config --filter="displayName:$query_name" --format="value(name)" --project_id="$PROJECT_ID" 2>/dev/null | head -n1 || echo "")
    
    if [[ -n "$existing_query" ]]; then
        log_warning "Scheduled query '$query_name' already exists. Skipping creation."
        log_info "To update, delete existing query: bq rm --transfer_config $existing_query"
        return 0
    fi
    
    # Create the scheduled query
    bq mk --transfer_config \
        --project_id="$PROJECT_ID" \
        --data_source=scheduled_query \
        --display_name="$query_name" \
        --target_dataset="$DATASET" \
        --schedule="$schedule" \
        --params="{
            \"query\": \"$(cat "$sql_file" | sed 's/"/\\"/g' | tr '\n' ' ')\"
        }" \
        --notification_pubsub_topic="" \
        --notification_slack_webhook="" \
        --notification_user_email="" \
        --refresh_window_days=1
        
    if [[ $? -eq 0 ]]; then
        log_success "Scheduled query '$query_name' created successfully"
    else
        log_error "Failed to create scheduled query '$query_name'"
        return 1
    fi
}

# Function to create incremental refresh query
create_incremental_query_sql() {
    local output_file="$1"
    cat > "$output_file" << 'EOF'
-- Incremental refresh of fact_prices table (triggered by scheduled query)
-- This query runs daily after ETL jobs complete

DECLARE since_days INT64 DEFAULT 3; -- Refresh last 3 days to handle any late arrivals
DECLARE since DATE DEFAULT DATE_SUB(CURRENT_DATE(), INTERVAL since_days DAY);

-- Create temporary table with recalculated data
CREATE TEMP TABLE recent_fact AS
WITH ranked AS (
  SELECT
    asset_id,
    DATE(timestamp) AS price_date,
    timestamp,
    price,
    volume,
    market_cap,
    ROW_NUMBER() OVER (
      PARTITION BY asset_id, DATE(timestamp)
      ORDER BY timestamp DESC
    ) AS rn
  FROM `fin_analytics.stg_prices`
  WHERE DATE(timestamp) >= DATE_SUB(since, INTERVAL 100 DAY) -- padding for rolling windows
),
daily AS (
  SELECT
    price_date,
    asset_id,
    price  AS close,
    volume,
    market_cap
  FROM ranked
  WHERE rn = 1
),
feats AS (
  SELECT
    d.*,
    AVG(close) OVER (PARTITION BY asset_id ORDER BY price_date
                     ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)  AS ma7,
    AVG(close) OVER (PARTITION BY asset_id ORDER BY price_date
                     ROWS BETWEEN 29 PRECEDING AND CURRENT ROW) AS ma30,
    AVG(close) OVER (PARTITION BY asset_id ORDER BY price_date
                     ROWS BETWEEN 89 PRECEDING AND CURRENT ROW) AS ma90,
    SAFE_DIVIDE(
      close - LAG(close) OVER (PARTITION BY asset_id ORDER BY price_date),
      LAG(close)         OVER (PARTITION BY asset_id ORDER BY price_date)
    ) AS daily_return,
    STDDEV_SAMP(close) OVER (PARTITION BY asset_id ORDER BY price_date
                             ROWS BETWEEN 29 PRECEDING AND CURRENT ROW) AS volatility_30d,
    SAFE_DIVIDE(close - LAG(close, 7)  OVER (PARTITION BY asset_id ORDER BY price_date),
                LAG(close, 7)          OVER (PARTITION BY asset_id ORDER BY price_date)) AS return_7d,
    SAFE_DIVIDE(close - LAG(close, 30) OVER (PARTITION BY asset_id ORDER BY price_date),
                LAG(close, 30)         OVER (PARTITION BY asset_id ORDER BY price_date)) AS return_30d
  FROM daily d
),
signals AS (
  SELECT
    *,
    CASE
      WHEN LAG(ma7)  OVER (PARTITION BY asset_id ORDER BY price_date) <
           LAG(ma30) OVER (PARTITION BY asset_id ORDER BY price_date)
       AND ma7 >= ma30
      THEN TRUE ELSE FALSE
    END AS golden_cross_signal,
    SAFE_DIVIDE(
      volume,
      AVG(volume) OVER (PARTITION BY asset_id ORDER BY price_date
                        ROWS BETWEEN 29 PRECEDING AND CURRENT ROW)
    ) AS volume_ratio_30d
  FROM feats
)
SELECT
  price_date,
  asset_id,
  close,
  volume,
  market_cap,
  ma7,
  ma30,
  ma90,
  daily_return,
  CAST(volatility_30d AS FLOAT64) AS volatility_30d,
  return_7d,
  return_30d,
  golden_cross_signal,
  volume_ratio_30d,
  CURRENT_TIMESTAMP() AS calculated_at
FROM signals
WHERE price_date >= since;

-- Replace recent partitions in transaction
BEGIN TRANSACTION;
  DELETE FROM `fin_analytics.fact_prices`
  WHERE price_date >= since;

  INSERT INTO `fin_analytics.fact_prices`
  SELECT * FROM recent_fact;
COMMIT TRANSACTION;
EOF
}

# Create SQL files for scheduled queries
mkdir -p /tmp/bq_scheduled_queries

# Create incremental refresh query
log_info "Creating incremental refresh SQL..."
create_incremental_query_sql "/tmp/bq_scheduled_queries/incremental_refresh.sql"

# Create data quality check query
log_info "Creating data quality check SQL..."
cat > /tmp/bq_scheduled_queries/data_quality_check.sql << 'EOF'
-- Data quality monitoring query
-- Logs data quality metrics to a monitoring table

CREATE TABLE IF NOT EXISTS `fin_analytics.data_quality_log` (
  check_timestamp TIMESTAMP,
  table_name STRING,
  metric_name STRING,
  metric_value NUMERIC,
  status STRING,
  details STRING
);

INSERT INTO `fin_analytics.data_quality_log`
WITH quality_checks AS (
  -- Check staging table freshness
  SELECT
    CURRENT_TIMESTAMP() as check_timestamp,
    'stg_prices' as table_name,
    'hours_since_last_data' as metric_name,
    TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), MAX(timestamp), HOUR) as metric_value,
    CASE 
      WHEN TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), MAX(timestamp), HOUR) > 25 THEN 'ALERT'
      WHEN TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), MAX(timestamp), HOUR) > 12 THEN 'WARNING'
      ELSE 'OK'
    END as status,
    CONCAT('Latest data: ', CAST(MAX(timestamp) AS STRING)) as details
  FROM `fin_analytics.stg_prices`
  
  UNION ALL
  
  -- Check for data gaps
  SELECT
    CURRENT_TIMESTAMP() as check_timestamp,
    'stg_prices' as table_name,
    'missing_days_last_week' as metric_name,
    7 - COUNT(DISTINCT DATE(timestamp)) as metric_value,
    CASE 
      WHEN COUNT(DISTINCT DATE(timestamp)) < 5 THEN 'ALERT'
      WHEN COUNT(DISTINCT DATE(timestamp)) < 7 THEN 'WARNING'
      ELSE 'OK'
    END as status,
    CONCAT('Days with data: ', CAST(COUNT(DISTINCT DATE(timestamp)) AS STRING), '/7') as details
  FROM `fin_analytics.stg_prices`
  WHERE DATE(timestamp) >= DATE_SUB(CURRENT_DATE(), INTERVAL 7 DAY)
  
  UNION ALL
  
  -- Check fact table freshness
  SELECT
    CURRENT_TIMESTAMP() as check_timestamp,
    'fact_prices' as table_name,
    'days_since_last_calculation' as metric_name,
    DATE_DIFF(CURRENT_DATE(), MAX(price_date), DAY) as metric_value,
    CASE 
      WHEN DATE_DIFF(CURRENT_DATE(), MAX(price_date), DAY) > 2 THEN 'ALERT'
      WHEN DATE_DIFF(CURRENT_DATE(), MAX(price_date), DAY) > 1 THEN 'WARNING'
      ELSE 'OK'
    END as status,
    CONCAT('Latest calculation: ', CAST(MAX(price_date) AS STRING)) as details
  FROM `fin_analytics.fact_prices`
)
SELECT * FROM quality_checks;
EOF

# Setup scheduled queries
log_info "Setting up scheduled queries..."

# Daily incremental refresh (runs at 5 AM, after ETL jobs)
create_scheduled_query \
    "ETL Pipeline - Daily Fact Table Refresh" \
    "0 5 * * *" \
    "/tmp/bq_scheduled_queries/incremental_refresh.sql" \
    "Daily incremental refresh of fact_prices table with analytics"

# Data quality monitoring (runs every 6 hours)
create_scheduled_query \
    "ETL Pipeline - Data Quality Monitoring" \
    "0 */6 * * *" \
    "/tmp/bq_scheduled_queries/data_quality_check.sql" \
    "Data quality monitoring and alerting for ETL pipeline"

# Cleanup temporary files
rm -rf /tmp/bq_scheduled_queries

# Summary
log_success "BigQuery scheduled queries setup completed!"
echo
echo "📋 Created Scheduled Queries:"
echo "├── ETL Pipeline - Daily Fact Table Refresh: Daily at 5 AM"
echo "└── ETL Pipeline - Data Quality Monitoring: Every 6 hours"
echo
echo "🔧 Management Commands:"
echo "├── List queries: bq ls --transfer_config --project_id=$PROJECT_ID"
echo "├── View runs: bq ls --transfer_run --transfer_config=[CONFIG_ID] --project_id=$PROJECT_ID"
echo "└── Manual run: bq mk --transfer_run --transfer_config=[CONFIG_ID] --project_id=$PROJECT_ID"
echo
echo "📊 Monitoring:"
echo "├── Query logs: BigQuery Console → Scheduled Queries"
echo "├── Data quality: SELECT * FROM \`$PROJECT_ID.$DATASET.data_quality_log\` ORDER BY check_timestamp DESC"
echo "└── Alerts: Configure based on data_quality_log.status = 'ALERT'"
echo
echo "✅ Your ETL pipeline is now fully automated!"
echo "   Data flows: Cloud Scheduler → Cloud Run → GCS → BigQuery (automated refresh)"