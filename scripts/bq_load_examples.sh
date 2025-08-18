#!/bin/bash
# Cloud-Native ETL Finance Pipeline - BigQuery Data Loading Script
# AGENT C: Automate CSV data loading to BigQuery tables
#
# PURPOSE: Load CSV files from local data directory or GCS to BigQuery
# USAGE: ./scripts/bq_load_examples.sh [PROJECT_ID] [LOCAL|GCS] [BUCKET_NAME]
#
# Prerequisites:
# 1. bq_bootstrap.sh has been run successfully
# 2. ETL pipeline has generated CSV files
# 3. For GCS mode: gsutil access and data uploaded to GCS

set -e

# Configuration
PROJECT_ID="${1:-${GCP_PROJECT_ID:-$PROJECT_ID}}"
LOAD_MODE="${2:-LOCAL}"  # LOCAL or GCS
BUCKET_NAME="${3:-fin-etl-raw-$PROJECT_ID}"
DATASET="fin_analytics"
LOCAL_DATA_DIR="$(dirname "$0")/../data"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Validation
if [ -z "$PROJECT_ID" ]; then
    log_error "PROJECT_ID is required. Usage: $0 [PROJECT_ID] [LOCAL|GCS] [BUCKET_NAME]"
    exit 1
fi

log_info "Starting BigQuery data loading for project: $PROJECT_ID"
log_info "Load mode: $LOAD_MODE"

# Function to load from local CSV files
load_local_data() {
    log_info "Loading data from local CSV files..."
    
    # Check if local data directory exists
    if [ ! -d "$LOCAL_DATA_DIR/normalized/coingecko" ]; then
        log_error "Local data directory not found: $LOCAL_DATA_DIR/normalized/coingecko"
        log_error "Run the ETL pipeline first: make run-docker"
        exit 1
    fi
    
    # Load market_chart data (default mode)
    log_info "Loading market_chart data to fact_prices_raw..."
    for asset_dir in "$LOCAL_DATA_DIR"/normalized/coingecko/*/; do
        if [ -d "$asset_dir" ]; then
            asset_name=$(basename "$asset_dir")
            log_info "Loading data for asset: $asset_name"
            
            for csv_file in "$asset_dir"*.csv; do
                if [ -f "$csv_file" ]; then
                    log_info "  Loading file: $(basename "$csv_file")"
                    bq load --source_format=CSV \
                           --skip_leading_rows=1 \
                           --project_id="$PROJECT_ID" \
                           "$DATASET.fact_prices_raw" \
                           "$csv_file" \
                           ts:TIMESTAMP,asset_id:STRING,price:NUMERIC,volume:NUMERIC,market_cap:NUMERIC
                fi
            done
        fi
    done
    
    # Load markets mode data if available
    markets_dir="$LOCAL_DATA_DIR/normalized/coingecko/markets"
    if [ -d "$markets_dir" ]; then
        log_info "Loading markets snapshot data..."
        for csv_file in "$markets_dir"/*.csv; do
            if [ -f "$csv_file" ]; then
                log_info "  Loading markets file: $(basename "$csv_file")"
                bq load --source_format=CSV \
                       --skip_leading_rows=1 \
                       --project_id="$PROJECT_ID" \
                       "$DATASET.stg_markets_snapshot" \
                       "$csv_file" \
                       ts:TIMESTAMP,asset_id:STRING,price:NUMERIC,market_cap:NUMERIC,volume:NUMERIC,rank:INTEGER,price_change_24h:NUMERIC
            fi
        done
    fi
    
    # Load OHLC data if available
    ohlc_base_dir="$LOCAL_DATA_DIR/normalized/coingecko/ohlc"
    if [ -d "$ohlc_base_dir" ]; then
        log_info "Loading OHLC candlestick data..."
        for asset_dir in "$ohlc_base_dir"/*/; do
            if [ -d "$asset_dir" ]; then
                for csv_file in "$asset_dir"*.csv; do
                    if [ -f "$csv_file" ]; then
                        log_info "  Loading OHLC file: $(basename "$csv_file")"
                        bq load --source_format=CSV \
                               --skip_leading_rows=1 \
                               --project_id="$PROJECT_ID" \
                               "$DATASET.stg_ohlc" \
                               "$csv_file" \
                               ts:TIMESTAMP,asset_id:STRING,open:NUMERIC,high:NUMERIC,low:NUMERIC,close:NUMERIC
                    fi
                done
            fi
        done
    fi
    
    # Load history data if available
    history_base_dir="$LOCAL_DATA_DIR/normalized/coingecko/history"
    if [ -d "$history_base_dir" ]; then
        log_info "Loading daily history data..."
        for asset_dir in "$history_base_dir"/*/; do
            if [ -d "$asset_dir" ]; then
                for csv_file in "$asset_dir"*.csv; do
                    if [ -f "$csv_file" ]; then
                        log_info "  Loading history file: $(basename "$csv_file")"
                        bq load --source_format=CSV \
                               --skip_leading_rows=1 \
                               --project_id="$PROJECT_ID" \
                               "$DATASET.stg_history_daily" \
                               "$csv_file" \
                               date_snapshot:DATE,asset_id:STRING,price:NUMERIC,market_cap:NUMERIC,volume:NUMERIC
                    fi
                done
            fi
        done
    fi
}

# Function to load from GCS
load_gcs_data() {
    log_info "Loading data from GCS bucket: gs://$BUCKET_NAME"
    
    # Check if bucket exists
    if ! gsutil ls "gs://$BUCKET_NAME" > /dev/null 2>&1; then
        log_error "GCS bucket not found: gs://$BUCKET_NAME"
        log_error "Create bucket and upload data first"
        exit 1
    fi
    
    # Load market_chart data
    log_info "Loading market_chart data from GCS..."
    bq load --source_format=CSV \
           --skip_leading_rows=1 \
           --project_id="$PROJECT_ID" \
           "$DATASET.fact_prices_raw" \
           "gs://$BUCKET_NAME/normalized/coingecko/*/*.csv" \
           ts:TIMESTAMP,asset_id:STRING,price:NUMERIC,volume:NUMERIC,market_cap:NUMERIC
    
    # Load markets data if available
    if gsutil ls "gs://$BUCKET_NAME/normalized/coingecko/markets/*.csv" > /dev/null 2>&1; then
        log_info "Loading markets data from GCS..."
        bq load --source_format=CSV \
               --skip_leading_rows=1 \
               --project_id="$PROJECT_ID" \
               "$DATASET.stg_markets_snapshot" \
               "gs://$BUCKET_NAME/normalized/coingecko/markets/*.csv" \
               ts:TIMESTAMP,asset_id:STRING,price:NUMERIC,market_cap:NUMERIC,volume:NUMERIC,rank:INTEGER,price_change_24h:NUMERIC
    fi
    
    # Load OHLC data if available
    if gsutil ls "gs://$BUCKET_NAME/normalized/coingecko/ohlc/*/*.csv" > /dev/null 2>&1; then
        log_info "Loading OHLC data from GCS..."
        bq load --source_format=CSV \
               --skip_leading_rows=1 \
               --project_id="$PROJECT_ID" \
               "$DATASET.stg_ohlc" \
               "gs://$BUCKET_NAME/normalized/coingecko/ohlc/*/*.csv" \
               ts:TIMESTAMP,asset_id:STRING,open:NUMERIC,high:NUMERIC,low:NUMERIC,close:NUMERIC
    fi
}

# Execute based on mode
case "$LOAD_MODE" in
    "LOCAL")
        load_local_data
        ;;
    "GCS")
        load_gcs_data
        ;;
    *)
        log_error "Invalid load mode: $LOAD_MODE. Use LOCAL or GCS"
        exit 1
        ;;
esac

# Refresh the curated fact table
log_info "Refreshing curated fact table with analytical features..."
bq query --use_legacy_sql=false --project_id="$PROJECT_ID" < "$(dirname "$0")/../sql/03_build_fact_prices.sql"

# Verify the data
log_info "Verifying loaded data..."
echo
echo "Data summary:"
bq query --use_legacy_sql=false --project_id="$PROJECT_ID" \
    "SELECT 
       'fact_prices_raw' as table_name,
       COUNT(*) as records,
       COUNT(DISTINCT asset_id) as assets,
       MIN(DATE(ts)) as earliest_date,
       MAX(DATE(ts)) as latest_date
     FROM fin_analytics.fact_prices_raw
     
     UNION ALL
     
     SELECT 
       'fact_prices' as table_name,
       COUNT(*) as records,
       COUNT(DISTINCT asset_id) as assets,
       MIN(price_date) as earliest_date,
       MAX(price_date) as latest_date
     FROM fin_analytics.fact_prices"

log_success "Data loading completed!"
echo
echo "Next steps:"
echo "1. View data in BigQuery Console:"
echo "   https://console.cloud.google.com/bigquery?project=$PROJECT_ID"
echo
echo "2. Run example analytical queries:"
echo "   cat sql/99_example_queries.sql"
echo
echo "3. Setup scheduled query for daily fact_prices refresh"
echo "4. Connect to Looker Studio for visualization"