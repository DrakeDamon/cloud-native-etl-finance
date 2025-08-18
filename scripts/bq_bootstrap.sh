#!/bin/bash
# Cloud-Native ETL Finance Pipeline - BigQuery Bootstrap Script
# AGENT C: BigQuery infrastructure setup and table creation
#
# PURPOSE: Automated setup of BigQuery dataset and tables for the ETL pipeline
# USAGE: ./scripts/bq_bootstrap.sh [PROJECT_ID] [REGION]
#
# Prerequisites:
# 1. gcloud CLI installed and authenticated
# 2. BigQuery API enabled in your GCP project
# 3. Proper IAM permissions (BigQuery Admin or Editor)

set -e

# Configuration
PROJECT_ID="${1:-${GCP_PROJECT_ID:-$PROJECT_ID}}"
REGION="${2:-US}"
DATASET="fin_analytics"
SQL_DIR="$(dirname "$0")/../sql"

# Color output for better readability
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Validation
if [ -z "$PROJECT_ID" ]; then
    log_error "PROJECT_ID is required. Usage: $0 [PROJECT_ID] [REGION]"
    log_error "Or set environment variable: export PROJECT_ID=your-project-id"
    exit 1
fi

# Check if gcloud is authenticated
if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" | head -n1 > /dev/null; then
    log_error "No active gcloud authentication found. Run: gcloud auth login"
    exit 1
fi

# Set the active project
log_info "Setting active GCP project to: $PROJECT_ID"
gcloud config set project "$PROJECT_ID"

# Check if SQL files exist
if [ ! -d "$SQL_DIR" ]; then
    log_error "SQL directory not found: $SQL_DIR"
    exit 1
fi

log_info "Starting BigQuery infrastructure setup for fin_analytics dataset..."

# Step 1: Create the dataset
log_info "Creating BigQuery dataset: $DATASET"
if bq mk --location="$REGION" --dataset --description="Financial analytics data warehouse for cryptocurrency ETL pipeline" "$PROJECT_ID:$DATASET"; then
    log_success "Dataset $DATASET created successfully"
else
    log_warning "Dataset $DATASET may already exist or creation failed"
fi

# Step 2: Create dimension table
log_info "Creating dimension table: dim_asset"
if bq query --use_legacy_sql=false --project_id="$PROJECT_ID" < "$SQL_DIR/01_create_dim_asset.sql"; then
    log_success "dim_asset table created and populated"
else
    log_error "Failed to create dim_asset table"
    exit 1
fi

# Step 3: Create raw facts table
log_info "Creating raw facts table: fact_prices_raw"
if bq query --use_legacy_sql=false --project_id="$PROJECT_ID" < "$SQL_DIR/02_create_fact_prices_raw.sql"; then
    log_success "fact_prices_raw table created"
else
    log_error "Failed to create fact_prices_raw table"
    exit 1
fi

# Step 4: Create multi-mode staging tables
log_info "Creating multi-mode staging tables (markets, ohlc, history)"
if bq query --use_legacy_sql=false --project_id="$PROJECT_ID" < "$SQL_DIR/02b_create_multi_mode_tables.sql"; then
    log_success "Multi-mode staging tables created"
else
    log_error "Failed to create multi-mode staging tables"
    exit 1
fi

# Step 5: Create curated facts table (initially empty)
log_info "Creating curated facts table: fact_prices"
if bq query --use_legacy_sql=false --project_id="$PROJECT_ID" < "$SQL_DIR/03_build_fact_prices.sql"; then
    log_success "fact_prices table created with analytical features"
else
    log_warning "fact_prices table creation failed (may need data first)"
fi

# Step 6: Verify the setup
log_info "Verifying BigQuery setup..."
echo
echo "Dataset and tables summary:"
bq ls --project_id="$PROJECT_ID" "$DATASET"

echo
echo "Asset dimension data sample:"
bq query --use_legacy_sql=false --max_rows=5 --project_id="$PROJECT_ID" \
    "SELECT asset_id, symbol, name, category FROM fin_analytics.dim_asset ORDER BY market_cap_rank LIMIT 5"

# Step 7: Display next steps
log_success "BigQuery infrastructure setup completed!"
echo
echo "Next steps:"
echo "1. Run ETL pipeline to populate data:"
echo "   MODE=market_chart ASSETS=bitcoin,ethereum make run-docker"
echo
echo "2. Load data to BigQuery (after ETL runs):"
echo "   ./scripts/bq_load_examples.sh $PROJECT_ID"
echo
echo "3. Setup scheduled query for fact_prices refresh:"
echo "   - Go to BigQuery Console -> Scheduled Queries"
echo "   - Create new scheduled query with sql/03_build_fact_prices.sql"
echo "   - Set to run daily at your preferred time"
echo
echo "4. View example analytical queries:"
echo "   cat sql/99_example_queries.sql"
echo
echo "Tables created in $PROJECT_ID.$DATASET:"
echo "- dim_asset (dimension table with crypto metadata)"
echo "- fact_prices_raw (raw price time-series data)"
echo "- fact_prices (curated data with moving averages)"
echo "- stg_markets_snapshot (market snapshots)"
echo "- stg_ohlc (OHLC candlestick data)"
echo "- stg_history_daily (daily historical snapshots)"
echo "- vw_all_price_data (unified view across all sources)"