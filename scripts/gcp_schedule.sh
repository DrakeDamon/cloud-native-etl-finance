#!/bin/bash
# Cloud-Native ETL Finance Pipeline - Cloud Scheduler Setup
# Setup automated daily scheduling for ETL Cloud Run Jobs
#
# PURPOSE: Configure Cloud Scheduler to run ETL pipeline daily with OIDC authentication
# USAGE: ./scripts/gcp_schedule.sh [PROJECT_ID] [REGION] [SCHEDULE]
#
# Prerequisites:
# 1. ./scripts/gcp_setup.sh has been run successfully
# 2. ./scripts/gcp_deploy.sh has been run successfully
# 3. App Engine application exists in the project

set -e

# Configuration with environment variable fallback
PROJECT_ID="${1:-${GCP_PROJECT_ID:-$PROJECT_ID}}"
REGION="${2:-${REGION:-us-central1}}"
SCHEDULE="${3:-${SCHEDULE:-0 2 * * *}}"  # Daily at 2 AM
TIME_ZONE="${TIME_ZONE:-America/New_York}"

# Derived variables
SCHEDULER_SA="fin-etl-scheduler-sa@${PROJECT_ID}.iam.gserviceaccount.com"
JOB_NAME="fin-etl-job"
SCHEDULER_JOB_NAME="fin-etl-daily"
JOBS_RUN_URI="https://${REGION}-run.googleapis.com/apis/run.googleapis.com/v1/namespaces/${PROJECT_ID}/jobs/${JOB_NAME}:run"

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
    log_error "PROJECT_ID is required. Usage: $0 [PROJECT_ID] [REGION] [SCHEDULE]"
    log_error "Or set environment variable: export GCP_PROJECT_ID=your-project-id"
    exit 1
fi

# Check if prerequisites exist
if ! gcloud iam service-accounts describe "$SCHEDULER_SA" --project="$PROJECT_ID" > /dev/null 2>&1; then
    log_error "Scheduler service account not found. Run ./scripts/gcp_setup.sh first"
    exit 1
fi

if ! gcloud run jobs describe "$JOB_NAME" --region="$REGION" --project="$PROJECT_ID" > /dev/null 2>&1; then
    log_error "Cloud Run Job not found. Run ./scripts/gcp_deploy.sh first"
    exit 1
fi

log_info "Setting up Cloud Scheduler for automated ETL execution"
log_info "Project: $PROJECT_ID"
log_info "Region: $REGION"  
log_info "Schedule: $SCHEDULE ($TIME_ZONE)"
log_info "Target Job: $JOB_NAME"
log_info "Scheduler SA: $SCHEDULER_SA"

# Set the active project
gcloud config set project "$PROJECT_ID"

# Step 1: Verify App Engine application exists (required for Cloud Scheduler)
log_info "Verifying App Engine application..."
if ! gcloud app describe --project="$PROJECT_ID" > /dev/null 2>&1; then
    log_error "App Engine application not found. Run ./scripts/gcp_setup.sh to create it"
    exit 1
fi
log_success "App Engine application verified"

# Step 2: Create or update Cloud Scheduler job
log_info "Creating Cloud Scheduler job..."

# Check if scheduler job already exists
if gcloud scheduler jobs describe "$SCHEDULER_JOB_NAME" --location="$REGION" --project="$PROJECT_ID" > /dev/null 2>&1; then
    log_info "Updating existing Cloud Scheduler job..."
    
    # Update existing scheduler job
    gcloud scheduler jobs update http "$SCHEDULER_JOB_NAME" \
        --location="$REGION" \
        --schedule="$SCHEDULE" \
        --time-zone="$TIME_ZONE" \
        --uri="$JOBS_RUN_URI" \
        --http-method=POST \
        --oidc-service-account-email="$SCHEDULER_SA" \
        --oidc-token-audience="https://${REGION}-run.googleapis.com/" \
        --project="$PROJECT_ID"
    
    log_success "Cloud Scheduler job updated successfully"
    
else
    log_info "Creating new Cloud Scheduler job..."
    
    # Create new scheduler job
    gcloud scheduler jobs create http "$SCHEDULER_JOB_NAME" \
        --location="$REGION" \
        --schedule="$SCHEDULE" \
        --time-zone="$TIME_ZONE" \
        --uri="$JOBS_RUN_URI" \
        --http-method=POST \
        --oidc-service-account-email="$SCHEDULER_SA" \
        --oidc-token-audience="https://${REGION}-run.googleapis.com/" \
        --description="Daily ETL pipeline execution for cryptocurrency data" \
        --project="$PROJECT_ID"
    
    log_success "Cloud Scheduler job created successfully"
fi

# Step 3: Test the scheduler job
log_info "Testing scheduler job with manual trigger..."
if gcloud scheduler jobs run "$SCHEDULER_JOB_NAME" --location="$REGION" --project="$PROJECT_ID"; then
    log_success "Manual scheduler trigger successful"
    
    # Wait a moment and check the Cloud Run Job execution
    log_info "Checking Cloud Run Job execution status..."
    sleep 10
    
    # Get recent executions
    if gcloud run jobs executions list --job="$JOB_NAME" --region="$REGION" --limit=1 --project="$PROJECT_ID" 2>/dev/null; then
        log_success "Cloud Run Job execution triggered successfully"
    else
        log_warning "Could not verify job execution. Check manually in Cloud Console"
    fi
    
else
    log_error "Manual scheduler trigger failed"
    exit 1
fi

# Step 4: Setup monitoring and alerting (optional recommendations)
log_info "Setting up monitoring recommendations..."

cat << 'EOF'

📊 Monitoring & Alerting Setup (Recommended):

1. Cloud Run Job Failure Alerting:
   - Go to Cloud Monitoring → Alerting
   - Create policy for: resource.type="run_job" AND severity="ERROR"
   - Set notification channels (email, Slack, etc.)

2. Cloud Scheduler Failure Alerting:
   - Monitor metric: cloudscheduler.googleapis.com/job/num_failed_runs
   - Alert when failed runs > 0

3. BigQuery Data Freshness:
   - Monitor: bigquery.googleapis.com/table/uploaded_bytes
   - Alert if no new data in fin_analytics tables for 25+ hours

4. Cost Monitoring:
   - Set up billing alerts for Cloud Run, BigQuery, and Scheduler costs
   - Typical monthly cost estimate: $5-20 for this pipeline

EOF

# Summary
log_success "Cloud Scheduler setup completed successfully!"
echo
echo "📋 Scheduler Configuration:"
echo "├── Job Name: $SCHEDULER_JOB_NAME"
echo "├── Schedule: $SCHEDULE"
echo "├── Time Zone: $TIME_ZONE"
echo "├── Target: $JOB_NAME"
echo "├── Authentication: OIDC with $SCHEDULER_SA"
echo "└── Status: Active"
echo
echo "🔧 Schedule Examples:"
echo "├── Daily 2 AM: '0 2 * * *'"
echo "├── Every 6 hours: '0 */6 * * *'"
echo "├── Weekdays only: '0 2 * * 1-5'"
echo "└── Weekly Sunday: '0 2 * * 0'"
echo
echo "🚀 Management Commands:"
echo "1. Pause scheduling:"
echo "   gcloud scheduler jobs pause ${SCHEDULER_JOB_NAME} --location=${REGION} --project=${PROJECT_ID}"
echo
echo "2. Resume scheduling:"
echo "   gcloud scheduler jobs resume ${SCHEDULER_JOB_NAME} --location=${REGION} --project=${PROJECT_ID}"
echo
echo "3. Manual trigger:"
echo "   gcloud scheduler jobs run ${SCHEDULER_JOB_NAME} --location=${REGION} --project=${PROJECT_ID}"
echo
echo "4. View job details:"
echo "   gcloud scheduler jobs describe ${SCHEDULER_JOB_NAME} --location=${REGION} --project=${PROJECT_ID}"
echo
echo "5. View execution history:"
echo "   gcloud run jobs executions list --job=${JOB_NAME} --region=${REGION} --project=${PROJECT_ID}"
echo
echo "📊 Monitor in Cloud Console:"
echo "├── Scheduler: https://console.cloud.google.com/cloudscheduler?project=${PROJECT_ID}"
echo "├── Cloud Run: https://console.cloud.google.com/run/jobs/details/${REGION}/${JOB_NAME}?project=${PROJECT_ID}"
echo "└── Logs: https://console.cloud.google.com/logs?project=${PROJECT_ID}"
echo
echo "⏰ Next Execution: $(gcloud scheduler jobs describe ${SCHEDULER_JOB_NAME} --location=${REGION} --project=${PROJECT_ID} --format='value(schedule)' 2>/dev/null || echo 'Check Cloud Console')"

# Show current status
log_info "Current scheduler job status:"
gcloud scheduler jobs describe "$SCHEDULER_JOB_NAME" --location="$REGION" --project="$PROJECT_ID" --format="table(name,schedule,timeZone,state)" 2>/dev/null || log_warning "Could not retrieve status"