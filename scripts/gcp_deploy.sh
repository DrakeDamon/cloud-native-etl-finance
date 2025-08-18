#!/bin/bash
# Cloud-Native ETL Finance Pipeline - Cloud Run Jobs Deployment
# Build, push, and deploy ETL container as a Cloud Run Job
#
# PURPOSE: Deploy production-ready ETL pipeline to Cloud Run Jobs
# USAGE: ./scripts/gcp_deploy.sh [PROJECT_ID] [REGION] [MODE]
#
# Prerequisites:
# 1. ./scripts/gcp_setup.sh has been run successfully
# 2. Docker daemon is running
# 3. gcloud CLI authenticated with appropriate permissions

set -e

# Configuration with environment variable fallback
PROJECT_ID="${1:-${GCP_PROJECT_ID:-$PROJECT_ID}}"
REGION="${2:-${REGION:-us-central1}}"
MODE="${3:-${MODE:-market_chart}}"
REPO_NAME="${REPO_NAME:-fin-etl}"
IMAGE_NAME="${IMAGE_NAME:-fin-etl:latest}"

# Derived variables
AR_IMAGE="${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPO_NAME}/${IMAGE_NAME}"
JOB_SA="fin-etl-job-sa@${PROJECT_ID}.iam.gserviceaccount.com"
JOB_NAME="fin-etl-job"

# Default ETL configuration for production
DEFAULT_ASSETS="${ASSETS:-bitcoin,ethereum}"
DEFAULT_VS="${VS:-usd}"
DEFAULT_DAYS="${DAYS:-1}"  # Daily incremental load
DEFAULT_OUT="/app/data"
DEFAULT_LOG_LEVEL="${LOG_LEVEL:-INFO}"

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
    log_error "PROJECT_ID is required. Usage: $0 [PROJECT_ID] [REGION] [MODE]"
    log_error "Or set environment variable: export GCP_PROJECT_ID=your-project-id"
    exit 1
fi

# Check if setup has been run
if ! gcloud secrets describe coingecko-demo-api-key --project="$PROJECT_ID" > /dev/null 2>&1; then
    log_error "GCP infrastructure not found. Run ./scripts/gcp_setup.sh first"
    exit 1
fi

log_info "Starting Cloud Run Jobs deployment for ETL pipeline"
log_info "Project: $PROJECT_ID"
log_info "Region: $REGION"
log_info "Mode: $MODE"
log_info "Image: $AR_IMAGE"

# Set the active project
gcloud config set project "$PROJECT_ID"

# Step 1: Build the container image
log_info "Building container image..."
if ! docker build -f docker/Dockerfile -t "$AR_IMAGE" .; then
    log_error "Container build failed"
    exit 1
fi
log_success "Container built successfully"

# Step 2: Push to Artifact Registry
log_info "Pushing image to Artifact Registry..."
if ! docker push "$AR_IMAGE"; then
    log_error "Image push failed. Ensure Docker authentication is configured:"
    log_error "gcloud auth configure-docker ${REGION}-docker.pkg.dev"
    exit 1
fi
log_success "Image pushed to Artifact Registry"

# Step 3: Deploy/Update Cloud Run Job
log_info "Deploying Cloud Run Job..."

# Check if job already exists
if gcloud run jobs describe "$JOB_NAME" --region="$REGION" --project="$PROJECT_ID" > /dev/null 2>&1; then
    log_info "Updating existing Cloud Run Job..."
    
    # Update existing job
    gcloud run jobs update "$JOB_NAME" \
        --image "$AR_IMAGE" \
        --region "$REGION" \
        --service-account "$JOB_SA" \
        --set-env-vars "COINGECKO_API_BASE=https://api.coingecko.com/api/v3" \
        --set-env-vars "MODE=${MODE}" \
        --set-env-vars "ASSETS=${DEFAULT_ASSETS}" \
        --set-env-vars "VS=${DEFAULT_VS}" \
        --set-env-vars "DAYS=${DEFAULT_DAYS}" \
        --set-env-vars "OUT=${DEFAULT_OUT}" \
        --set-env-vars "LOG_LEVEL=${DEFAULT_LOG_LEVEL}" \
        --set-secrets "COINGECKO_DEMO_API_KEY=coingecko-demo-api-key:latest" \
        --cpu=1 \
        --memory=1Gi \
        --max-retries=3 \
        --tasks=1 \
        --task-timeout=3600 \
        --project="$PROJECT_ID"
    
    log_success "Cloud Run Job updated successfully"
    
else
    log_info "Creating new Cloud Run Job..."
    
    # Create new job
    gcloud run jobs create "$JOB_NAME" \
        --image "$AR_IMAGE" \
        --region "$REGION" \
        --service-account "$JOB_SA" \
        --set-env-vars "COINGECKO_API_BASE=https://api.coingecko.com/api/v3" \
        --set-env-vars "MODE=${MODE}" \
        --set-env-vars "ASSETS=${DEFAULT_ASSETS}" \
        --set-env-vars "VS=${DEFAULT_VS}" \
        --set-env-vars "DAYS=${DEFAULT_DAYS}" \
        --set-env-vars "OUT=${DEFAULT_OUT}" \
        --set-env-vars "LOG_LEVEL=${DEFAULT_LOG_LEVEL}" \
        --set-secrets "COINGECKO_DEMO_API_KEY=coingecko-demo-api-key:latest" \
        --cpu=1 \
        --memory=1Gi \
        --max-retries=3 \
        --tasks=1 \
        --task-timeout=3600 \
        --labels="component=etl,pipeline=cryptocurrency,agent=production" \
        --project="$PROJECT_ID"
    
    log_success "Cloud Run Job created successfully"
fi

# Step 4: Test the deployment with a manual execution
log_info "Testing deployment with manual execution..."
EXECUTION_NAME="test-$(date +%Y%m%d-%H%M%S)"

if gcloud run jobs execute "$JOB_NAME" \
    --region="$REGION" \
    --wait \
    --project="$PROJECT_ID"; then
    
    log_success "Test execution completed successfully"
    
    # Show recent logs
    log_info "Recent execution logs:"
    gcloud logging read \
        "resource.type=\"run_job\" AND resource.labels.job_name=\"${JOB_NAME}\"" \
        --limit=20 \
        --format="value(textPayload)" \
        --project="$PROJECT_ID" 2>/dev/null || log_warning "Could not retrieve logs"
    
else
    log_error "Test execution failed. Check logs:"
    log_error "gcloud logging read 'resource.type=\"run_job\" AND resource.labels.job_name=\"${JOB_NAME}\"' --limit=50 --project=${PROJECT_ID}"
    exit 1
fi

# Summary
log_success "Cloud Run Jobs deployment completed successfully!"
echo
echo "📋 Deployment Summary:"
echo "├── Job Name: $JOB_NAME"
echo "├── Image: $AR_IMAGE"
echo "├── Region: $REGION"
echo "├── Service Account: $JOB_SA"
echo "├── ETL Mode: $MODE"
echo "├── Assets: $DEFAULT_ASSETS"
echo "└── Schedule: Manual (use gcp_schedule.sh for automation)"
echo
echo "🔧 Job Configuration:"
echo "├── CPU: 1 vCPU"
echo "├── Memory: 1 GiB"
echo "├── Timeout: 1 hour"
echo "├── Max Retries: 3"
echo "└── Concurrency: 1 task"
echo
echo "🚀 Next Steps:"
echo "1. Setup daily scheduling:"
echo "   ./scripts/gcp_schedule.sh"
echo
echo "2. Manual execution:"
echo "   gcloud run jobs execute ${JOB_NAME} --region=${REGION} --project=${PROJECT_ID}"
echo
echo "3. View logs:"
echo "   gcloud logging read 'resource.type=\"run_job\" AND resource.labels.job_name=\"${JOB_NAME}\"' --project=${PROJECT_ID}"
echo
echo "4. Update job configuration:"
echo "   ./scripts/gcp_deploy.sh ${PROJECT_ID} ${REGION} markets  # Change to markets mode"
echo
echo "📊 Monitor in Cloud Console:"
echo "https://console.cloud.google.com/run/jobs/details/${REGION}/${JOB_NAME}?project=${PROJECT_ID}"