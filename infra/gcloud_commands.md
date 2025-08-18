# GCP Infrastructure Commands

**AGENT F SCOPE**: Infrastructure as Code stubs and deployment commands

## TODO: Agent F implementation

### Core Infrastructure Setup
```bash
# Enable required APIs
gcloud services enable bigquery.googleapis.com
gcloud services enable storage.googleapis.com
gcloud services enable run.googleapis.com

# Create GCS bucket
gsutil mb gs://<BUCKET_NAME>

# Create service account
gcloud iam service-accounts create crypto-etl-sa
```

### IAM Configuration
```bash
# Grant necessary permissions
gcloud projects add-iam-policy-binding <PROJECT_ID> \
  --member="serviceAccount:crypto-etl-sa@<PROJECT_ID>.iam.gserviceaccount.com" \
  --role="roles/bigquery.dataEditor"
```

Agent F will provide complete infrastructure automation.