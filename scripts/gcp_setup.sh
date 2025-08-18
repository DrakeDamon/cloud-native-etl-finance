#!/bin/bash
# Cloud-Native ETL Finance Pipeline - GCP Infrastructure Setup
# One-time setup for Cloud Run Jobs, Cloud Scheduler, and Secret Manager
#
# PURPOSE: Complete GCP infrastructure provisioning for production ETL pipeline
# USAGE: ./scripts/gcp_setup.sh [PROJECT_ID] [REGION] [COINGECKO_API_KEY]
#
# Prerequisites:
# 1. gcloud CLI installed and authenticated (gcloud auth login)
# 2. Billing account linked to the project
# 3. Project Owner or Editor permissions

set -e

# Configuration with environment variable fallback
PROJECT_ID="${1:-${GCP_PROJECT_ID:-$PROJECT_ID}}"
REGION="${2:-${REGION:-us-central1}}"
COINGECKO_API_KEY="${3:-$COINGECKO_DEMO_API_KEY}"
REPO_NAME="${REPO_NAME:-fin-etl}"
IMAGE_NAME="${IMAGE_NAME:-fin-etl:latest}"

# Derived variables
AR_IMAGE="${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPO_NAME}/${IMAGE_NAME}"
JOB_SA="fin-etl-job-sa@${PROJECT_ID}.iam.gserviceaccount.com"
SCHEDULER_SA="fin-etl-scheduler-sa@${PROJECT_ID}.iam.gserviceaccount.com"
JOBS_RUN_URI="https://${REGION}-run.googleapis.com/apis/run.googleapis.com/v1/namespaces/${PROJECT_ID}/jobs/fin-etl-job:run"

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
    log_error "PROJECT_ID is required. Usage: $0 [PROJECT_ID] [REGION] [COINGECKO_API_KEY]"
    log_error "Or set environment variable: export GCP_PROJECT_ID=your-project-id"
    exit 1
fi

if [ -z "$COINGECKO_API_KEY" ]; then
    log_error "COINGECKO_API_KEY is required for Secret Manager setup"
    log_error "Pass as argument or set COINGECKO_DEMO_API_KEY environment variable"
    exit 1
fi

# Check if gcloud is authenticated
if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" | head -n1 > /dev/null; then
    log_error "No active gcloud authentication found. Run: gcloud auth login"
    exit 1
fi

log_info "Starting GCP infrastructure setup for Cloud-Native ETL Pipeline"
log_info "Project: $PROJECT_ID"
log_info "Region: $REGION"
log_info "Repository: $REPO_NAME"

# Set the active project
log_info "Setting active GCP project..."
gcloud config set project "$PROJECT_ID"

# Step 1: Enable required APIs
log_info "Enabling required GCP APIs..."
gcloud services enable \
    artifactregistry.googleapis.com \
    run.googleapis.com \
    cloudscheduler.googleapis.com \
    secretmanager.googleapis.com \
    bigquery.googleapis.com \
    logging.googleapis.com \
    cloudbuild.googleapis.com \
    iamcredentials.googleapis.com \
    cloudresourcemanager.googleapis.com \
    storage.googleapis.com

log_success "All required APIs enabled"

# Step 2: Create Artifact Registry repository
log_info "Creating Artifact Registry repository..."
if gcloud artifacts repositories create "$REPO_NAME" \
    --repository-format=docker \
    --location="$REGION" \
    --description="ETL container images for cryptocurrency data pipeline" 2>/dev/null; then
    log_success "Artifact Registry repository created: $REPO_NAME"
else
    log_warning "Repository $REPO_NAME may already exist"
fi

# Configure Docker authentication
log_info "Configuring Docker authentication..."
gcloud auth configure-docker "${REGION}-docker.pkg.dev" -q
log_success "Docker authentication configured"

# Create GCS bucket for data storage
BUCKET_NAME="fin-etl-raw-${PROJECT_ID}"
log_info "Creating GCS bucket for data storage..."
if gsutil ls -b "gs://$BUCKET_NAME" >/dev/null 2>&1; then
    log_info "GCS bucket '$BUCKET_NAME' already exists"
else
    gsutil mb -p "$PROJECT_ID" -l "$REGION" "gs://$BUCKET_NAME"
    
    # Enable versioning for data protection
    gsutil versioning set on "gs://$BUCKET_NAME"
    
    # Set lifecycle policy to clean up old files (optional)
    cat > /tmp/lifecycle.json << EOF
{
  "lifecycle": {
    "rule": [
      {
        "action": {"type": "Delete"},
        "condition": {"age": 365}
      }
    ]
  }
}
EOF
    gsutil lifecycle set /tmp/lifecycle.json "gs://$BUCKET_NAME"
    rm /tmp/lifecycle.json
    
    log_success "GCS bucket '$BUCKET_NAME' created with versioning and lifecycle policy"
fi

# Step 3: Create and store secrets in Secret Manager
log_info "Creating secrets in Secret Manager..."

# Store CoinGecko API key
if printf "%s" "$COINGECKO_API_KEY" | gcloud secrets create coingecko-demo-api-key \
    --replication-policy=automatic \
    --data-file=- 2>/dev/null; then
    log_success "Secret coingecko-demo-api-key created"
else
    log_warning "Secret coingecko-demo-api-key may already exist"
    # Update existing secret
    printf "%s" "$COINGECKO_API_KEY" | gcloud secrets versions add coingecko-demo-api-key --data-file=-
    log_info "Secret coingecko-demo-api-key updated with new version"
fi

# Step 4: Create service account for Cloud Run Job execution
log_info "Creating Cloud Run Job service account..."
if gcloud iam service-accounts create fin-etl-job-sa \
    --display-name="Fin ETL Job Runtime Service Account" \
    --description="Service account for executing ETL Cloud Run Jobs" 2>/dev/null; then
    log_success "Job service account created: fin-etl-job-sa"
else
    log_warning "Service account fin-etl-job-sa may already exist"
fi

# Grant minimal required permissions to the job service account
log_info "Granting permissions to job service account..."

# Logging permissions
gcloud projects add-iam-policy-binding "$PROJECT_ID" \
    --member="serviceAccount:${JOB_SA}" \
    --role="roles/logging.logWriter" \
    --quiet

# BigQuery permissions
gcloud projects add-iam-policy-binding "$PROJECT_ID" \
    --member="serviceAccount:${JOB_SA}" \
    --role="roles/bigquery.jobUser" \
    --quiet

gcloud projects add-iam-policy-binding "$PROJECT_ID" \
    --member="serviceAccount:${JOB_SA}" \
    --role="roles/bigquery.dataEditor" \
    --quiet

# Secret Manager access
gcloud secrets add-iam-policy-binding coingecko-demo-api-key \
    --member="serviceAccount:${JOB_SA}" \
    --role="roles/secretmanager.secretAccessor" \
    --quiet

# Optional: Storage permissions (if needed for GCS uploads)
gcloud projects add-iam-policy-binding "$PROJECT_ID" \
    --member="serviceAccount:${JOB_SA}" \
    --role="roles/storage.objectAdmin" \
    --quiet

log_success "Job service account permissions configured"

# Step 5: Create service account for Cloud Scheduler
log_info "Creating Cloud Scheduler service account..."
if gcloud iam service-accounts create fin-etl-scheduler-sa \
    --display-name="Fin ETL Scheduler Service Account" \
    --description="Service account for Cloud Scheduler to trigger ETL jobs" 2>/dev/null; then
    log_success "Scheduler service account created: fin-etl-scheduler-sa"
else
    log_warning "Service account fin-etl-scheduler-sa may already exist"
fi

# Grant Cloud Run invoker permission to scheduler service account
log_info "Granting Cloud Run invoker permission to scheduler..."
gcloud projects add-iam-policy-binding "$PROJECT_ID" \
    --member="serviceAccount:${SCHEDULER_SA}" \
    --role="roles/run.invoker" \
    --quiet

log_success "Scheduler service account permissions configured"

# Step 6: Create App Engine application (required for Cloud Scheduler)
log_info "Checking App Engine application..."
if ! gcloud app describe --project="$PROJECT_ID" > /dev/null 2>&1; then
    log_info "Creating App Engine application for Cloud Scheduler..."
    gcloud app create --region="$REGION" --project="$PROJECT_ID" --quiet
    log_success "App Engine application created"
else
    log_info "App Engine application already exists"
fi

# Step 7: Setup BigQuery infrastructure (if not already done)
log_info "Setting up BigQuery infrastructure..."
if [ -f "$(dirname "$0")/bq_bootstrap.sh" ]; then
    "$(dirname "$0")/bq_bootstrap.sh" "$PROJECT_ID" US
    log_success "BigQuery infrastructure setup completed"
else
    log_warning "BigQuery bootstrap script not found. Run ./scripts/bq_bootstrap.sh manually"
fi

# Summary of created resources
log_success "GCP Infrastructure setup completed successfully!"
echo
echo "📋 Created Resources:"
echo "├── Artifact Registry Repository: ${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPO_NAME}"
echo "├── GCS Bucket: gs://fin-etl-raw-${PROJECT_ID}"
echo "├── Secret Manager Secret: coingecko-demo-api-key"
echo "├── Job Service Account: ${JOB_SA}"
echo "├── Scheduler Service Account: ${SCHEDULER_SA}"
echo "├── BigQuery Dataset: fin_analytics"
echo "└── App Engine Application: ${PROJECT_ID}"
echo
echo "🔧 Service Account Permissions:"
echo "├── Job SA: BigQuery (jobUser, dataEditor), Logging, Storage, Secret Manager"
echo "└── Scheduler SA: Cloud Run (invoker)"
echo
echo "🚀 Next Steps:"
echo "1. Build and deploy the ETL job:"
echo "   ./scripts/gcp_deploy.sh"
echo
echo "2. Setup daily scheduling:"
echo "   ./scripts/gcp_schedule.sh"
echo
echo "3. Test manual execution:"
echo "   make gcp-execute"
echo
echo "📊 Environment Variables for .env:"
echo "GCP_PROJECT_ID=$PROJECT_ID"
echo "REGION=$REGION"
echo "REPO_NAME=$REPO_NAME"
echo "AR_IMAGE=$AR_IMAGE"
echo "JOB_SA=$JOB_SA"
echo "SCHEDULER_SA=$SCHEDULER_SA"