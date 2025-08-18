#!/bin/bash
# Cloud-Native ETL Finance Pipeline - Multi-Mode Cloud Scheduler Setup
# Setup automated scheduling for different ETL modes with BigQuery integration
#
# PURPOSE: Configure Cloud Scheduler for different ETL modes and BigQuery refresh
# USAGE: ./scripts/gcp_schedule_multi.sh [PROJECT_ID] [REGION]
#
# Prerequisites:
# 1. ./scripts/gcp_setup.sh has been run successfully
# 2. ./scripts/gcp_deploy.sh has been run successfully
# 3. BigQuery staging tables exist

set -e

# Configuration with environment variable fallback
PROJECT_ID="${1:-${GCP_PROJECT_ID:-$PROJECT_ID}}"
REGION="${2:-${REGION:-us-central1}}"
TIME_ZONE="${TIME_ZONE:-America/New_York}"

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

# Check if gcloud is authenticated
if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" | head -n1 > /dev/null; then
    log_error "No active gcloud authentication found. Run: gcloud auth login"
    exit 1
fi

log_info "Setting up multi-mode Cloud Scheduler for ETL pipeline"
log_info "Project: $PROJECT_ID"
log_info "Region: $REGION"
log_info "Time Zone: $TIME_ZONE"

# Set the active project
gcloud config set project "$PROJECT_ID"

# Get Cloud Run Job URI for OIDC authentication
JOB_URI=$(gcloud run jobs describe fin-etl-job --region="$REGION" --format="value(status.latestCreatedExecution.name)" --project="$PROJECT_ID" 2>/dev/null || echo "")
if [[ -z "$JOB_URI" ]]; then
    log_error "Cloud Run Job 'fin-etl-job' not found. Run ./scripts/gcp_deploy.sh first"
    exit 1
fi

# Build the invocation URL
INVOKE_URL="https://${REGION}-run.googleapis.com/apis/run.googleapis.com/v1/namespaces/${PROJECT_ID}/jobs/fin-etl-job:run"
SERVICE_ACCOUNT="fin-etl-scheduler-sa@${PROJECT_ID}.iam.gserviceaccount.com"

log_info "Using invocation URL: $INVOKE_URL"
log_info "Using service account: $SERVICE_ACCOUNT"

# Create scheduler jobs for different ETL modes
declare -A SCHEDULES=(
    ["market-chart"]="0 2 * * *"      # Daily at 2 AM - historical time series
    ["markets"]="0 */6 * * *"         # Every 6 hours - current snapshots
    ["ohlc"]="0 21 * * 1-5"          # Weekdays at 9 PM - after US market close
    ["history"]="0 3 * * 0"          # Weekly on Sunday at 3 AM - comprehensive update
)

declare -A DESCRIPTIONS=(
    ["market-chart"]="Daily market chart data extraction"
    ["markets"]="Current market snapshots every 6 hours"
    ["ohlc"]="OHLC candle data after market close"
    ["history"]="Weekly historical data comprehensive update"
)

# Create ETL jobs
for mode in "${!SCHEDULES[@]}"; do
    schedule="${SCHEDULES[$mode]}"
    description="${DESCRIPTIONS[$mode]}"
    job_name="fin-etl-${mode}"
    
    log_info "Creating scheduler job: $job_name"
    log_info "Schedule: $schedule ($description)"
    
    # Create HTTP request body with mode parameter
    request_body=$(cat <<EOF
{
  "mode": "$mode",
  "assets": "bitcoin,ethereum,cardano,polkadot,chainlink,solana,uniswap,litecoin"
}
EOF
)

    # Create or update the scheduler job
    if gcloud scheduler jobs describe "$job_name" --location="$REGION" --project="$PROJECT_ID" >/dev/null 2>&1; then
        log_info "Updating existing scheduler job: $job_name"
        gcloud scheduler jobs update http "$job_name" \
            --location="$REGION" \
            --schedule="$schedule" \
            --time-zone="$TIME_ZONE" \
            --uri="$INVOKE_URL" \
            --http-method=POST \
            --headers="Content-Type=application/json" \
            --message-body="$request_body" \
            --oidc-service-account-email="$SERVICE_ACCOUNT" \
            --project="$PROJECT_ID" \
            --quiet
    else
        log_info "Creating new scheduler job: $job_name"
        gcloud scheduler jobs create http "$job_name" \
            --location="$REGION" \
            --schedule="$schedule" \
            --time-zone="$TIME_ZONE" \
            --uri="$INVOKE_URL" \
            --http-method=POST \
            --headers="Content-Type=application/json" \
            --message-body="$request_body" \
            --oidc-service-account-email="$SERVICE_ACCOUNT" \
            --project="$PROJECT_ID" \
            --description="$description" \
            --quiet
    fi
    
    log_success "Scheduler job '$job_name' configured successfully"
done

# Create BigQuery refresh job (runs after ETL jobs)
log_info "Creating BigQuery refresh scheduler job"
bq_job_name="fin-etl-bq-refresh"
bq_schedule="0 4 * * *"  # Daily at 4 AM (after ETL jobs)

# BigQuery job will use Cloud Functions or another approach
# For now, create a placeholder that can trigger a workflow
if gcloud scheduler jobs describe "$bq_job_name" --location="$REGION" --project="$PROJECT_ID" >/dev/null 2>&1; then
    log_info "BigQuery refresh scheduler job already exists"
else
    # This would ideally trigger a Cloud Function that runs the BigQuery refresh
    # For now, create a basic HTTP job that can be extended
    log_warning "BigQuery refresh job creation skipped - requires Cloud Function implementation"
    log_info "Manual refresh: make bq-load-all-staging && make bq-build-fact-inc"
fi

# Summary
log_success "Multi-mode Cloud Scheduler setup completed!"
echo
echo "📋 Created Scheduler Jobs:"
for mode in "${!SCHEDULES[@]}"; do
    schedule="${SCHEDULES[$mode]}"
    echo "├── fin-etl-${mode}: $schedule"
done
echo
echo "🔧 Management Commands:"
echo "├── View all jobs: gcloud scheduler jobs list --location=$REGION --project=$PROJECT_ID"
echo "├── Pause all jobs: gcloud scheduler jobs pause [JOB_NAME] --location=$REGION --project=$PROJECT_ID"
echo "├── Resume all jobs: gcloud scheduler jobs resume [JOB_NAME] --location=$REGION --project=$PROJECT_ID"
echo "└── Test execution: gcloud scheduler jobs run [JOB_NAME] --location=$REGION --project=$PROJECT_ID"
echo
echo "📊 Next Steps:"
echo "1. Test a job: gcloud scheduler jobs run fin-etl-market-chart --location=$REGION --project=$PROJECT_ID"
echo "2. Monitor logs: make gcp-logs"
echo "3. Verify data: make bq-verify-staging"
echo "4. Setup BigQuery scheduled queries in BigQuery Console"
echo
echo "⚠️  Note: BigQuery refresh automation requires additional setup"
echo "   Consider using BigQuery scheduled queries for automatic fact table refresh"