# BigQuery Best Practices - Cloud-Native ETL Finance Pipeline

## Environment Variable Configuration

### ✅ Step 1: Configure Environment Variables

Add to your `.env` file:
```bash
# GCP Configuration
GCP_PROJECT_ID=fin-etl-project
PROJECT_ID=fin-etl-project  # Fallback for legacy scripts
REGION=us-central1
```

### ✅ Step 2: Load Environment Variables

For current session:
```bash
export GCP_PROJECT_ID=fin-etl-project
# OR load all variables from .env
source .env
```

For permanent setup (add to ~/.bashrc or ~/.zshrc):
```bash
export GCP_PROJECT_ID=fin-etl-project
```

## BigQuery Command Best Practices

### ✅ Explicit Project ID Usage

**Always specify project ID explicitly:**

```bash
# Data Loading
bq load --project_id=$GCP_PROJECT_ID \
  --autodetect --replace --source_format=CSV \
  fin_analytics.fact_prices_raw \
  ./data/normalized/coingecko/bitcoin/*.csv

# Query Execution  
bq query --project_id=$GCP_PROJECT_ID \
  --use_legacy_sql=false \
  "SELECT COUNT(*) FROM fin_analytics.fact_prices"

# Table Listing
bq ls --project_id=$GCP_PROJECT_ID fin_analytics
```

### ✅ Schema-Explicit Loading (Recommended)

Instead of `--autodetect`, use explicit schema for production:

```bash
bq load --project_id=$GCP_PROJECT_ID \
  --source_format=CSV --skip_leading_rows=1 \
  fin_analytics.fact_prices_raw \
  ./data/normalized/coingecko/bitcoin/*.csv \
  ts:TIMESTAMP,asset_id:STRING,price:NUMERIC,volume:NUMERIC,market_cap:NUMERIC
```

## Automated Script Usage

### ✅ Enhanced Script Commands

Our scripts now support environment variable precedence:

```bash
# Use environment variable
export GCP_PROJECT_ID=fin-etl-project
./scripts/bq_bootstrap.sh

# OR pass as argument (overrides environment)
./scripts/bq_bootstrap.sh your-custom-project-id

# Data loading with environment variable
./scripts/bq_load_examples.sh
```

**Precedence Order:**
1. Command line argument: `./script.sh custom-project`
2. GCP_PROJECT_ID environment variable: `$GCP_PROJECT_ID`
3. Legacy PROJECT_ID environment variable: `$PROJECT_ID`
4. Script fails with clear error message

## Docker Integration

### ✅ Environment Variable Passthrough

Update your Docker runs to include GCP_PROJECT_ID:

```bash
# Docker run with environment passthrough
docker run --rm \
  -v $(PWD)/data:/app/data \
  -e GCP_PROJECT_ID="$GCP_PROJECT_ID" \
  -e COINGECKO_DEMO_API_KEY="$COINGECKO_DEMO_API_KEY" \
  fin-etl:local

# Docker Compose (automatically reads .env)
docker compose up --build extractor
```

### ✅ Makefile Integration

Enhanced Makefile targets with GCP project support:

```bash
# Set environment then run
export GCP_PROJECT_ID=fin-etl-project
make gcp-build
make gcp-push
make gcp-job-create
```

## Data Pipeline Workflow

### ✅ Complete End-to-End Process

```bash
# 1. Setup environment
export GCP_PROJECT_ID=fin-etl-project

# 2. Initialize BigQuery infrastructure
./scripts/bq_bootstrap.sh

# 3. Run ETL pipeline
MODE=market_chart ASSETS=bitcoin,ethereum DAYS=30 make run-docker

# 4. Load data to BigQuery
./scripts/bq_load_examples.sh

# 5. Verify data
bq query --project_id=$GCP_PROJECT_ID \
  "SELECT COUNT(*), asset_id FROM fin_analytics.fact_prices GROUP BY asset_id"
```

## Troubleshooting

### ✅ Common Issues and Solutions

**Issue: "Project not found" errors**
```bash
# Check current project
echo "GCP_PROJECT_ID: $GCP_PROJECT_ID"
gcloud config get-value project

# Set if missing
export GCP_PROJECT_ID=your-project-id
gcloud config set project $GCP_PROJECT_ID
```

**Issue: Authentication errors**
```bash
# Re-authenticate
gcloud auth login
gcloud auth application-default login
```

**Issue: Dataset location conflicts**
```bash
# Check dataset location
bq show --project_id=$GCP_PROJECT_ID fin_analytics

# Recreate with correct location
bq rm -r --project_id=$GCP_PROJECT_ID fin_analytics
./scripts/bq_bootstrap.sh $GCP_PROJECT_ID US
```

## Security Best Practices

### ✅ Environment File Management

```bash
# Never commit .env to git
echo ".env" >> .gitignore

# Use different .env files per environment
cp .env.example .env.dev
cp .env.example .env.prod

# Validate environment variables
./scripts/validate_env.sh  # (create if needed)
```

### ✅ IAM Permissions Required

Your user/service account needs:
- `BigQuery Admin` or `BigQuery Data Editor`
- `BigQuery Job User`
- `Storage Object Viewer` (for GCS loading)

## Cost Optimization

### ✅ BigQuery Cost Control

```bash
# Set maximum bytes billed
bq query --project_id=$GCP_PROJECT_ID \
  --maximum_bytes_billed=100000000 \
  --use_legacy_sql=false \
  "SELECT * FROM fin_analytics.fact_prices"

# Monitor costs
gcloud billing budgets list --project=$GCP_PROJECT_ID
```

### ✅ Data Lifecycle

- Raw data: 1 year retention (configurable)
- Analytical data: 2 years retention
- Partition by date for optimal scanning
- Cluster by asset_id for filtered queries

This ensures consistent, reliable BigQuery operations across all environments and deployment scenarios.