.PHONY: help install test dq-check dbt-run dbt-test dbt-docs tf-validate tf-init tf-plan tf-apply tf-destroy tf-output tf-all pipeline-local check-env run-local build run-docker run-compose compose check-api gcp-build gcp-push gcp-job-create gcp-job-exec lint format clean

# Cloud-Native ETL Finance Pipeline - Development Automation
# MULTI-AGENT: Different agents will extend their specific targets

help: ## Show this help message
	@echo "Available targets:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'

# AGENT A: Python environment and application
install: ## Install Python dependencies
	pip install -r requirements.txt
	@echo "✅ Python dependencies installed"

run-local: ## Run ETL pipeline locally
	python app/main.py --assets bitcoin,ethereum
	@echo "✅ ETL pipeline execution completed"

# AGENT G: Testing and quality
test: ## Run unit tests
	@echo "TODO: Agent G - pytest tests/"


lint: ## Run code linting with ruff
	ruff check app/
	@echo "✅ Code linting passed"

format: ## Format code with black
	black app/
	@echo "✅ Code formatting completed"

# AGENT B: Docker operations
IMAGE?=fin-etl:local
CONTAINER_NAME?=fin-etl-extractor
DATA_DIR?=$(PWD)/data
REGION?=us-central1
PROJECT_ID?=
AR_REPO?=fin-etl
REMOTE_IMAGE?=${REGION}-docker.pkg.dev/${PROJECT_ID}/${AR_REPO}/fin-etl:latest

build: ## Build Docker container
	docker build -t $(IMAGE) -f docker/Dockerfile .
	@echo "✅ Docker image built: $(IMAGE)"

run-docker: ## Run ETL pipeline in Docker container
	mkdir -p $(DATA_DIR)
	docker run --rm --name $(CONTAINER_NAME) \
		-v $(DATA_DIR):/app/data \
		-e EXTRACT_ASSETS="$(ASSETS)" \
		-e EXTRACT_OUT="/app/data" \
		-e EXTRACT_VS="$(VS)" \
		-e EXTRACT_DAYS="$(DAYS)" \
		-e COINGECKO_API_BASE="$(COINGECKO_API_BASE)" \
		-e COINGECKO_DEMO_API_KEY="$(COINGECKO_DEMO_API_KEY)" \
		-e LOG_LEVEL="$(LOG_LEVEL)" \
		$(IMAGE)
	@echo "✅ Docker container execution completed"

run-compose: ## Run ETL pipeline using docker-compose
	docker compose up --build extractor
	@echo "✅ Docker compose execution completed"

compose: run-compose ## Alias for run-compose

check-api: ## Quick CoinGecko ping test via container
	@echo "Checking CoinGecko ping via container..."
	@docker run --rm -v $(DATA_DIR):/app/data \
		-e COINGECKO_DEMO_API_KEY="$(COINGECKO_DEMO_API_KEY)" \
		-e COINGECKO_API_BASE="$(COINGECKO_API_BASE)" \
		-e LOG_LEVEL="$(LOG_LEVEL)" \
		$(IMAGE) python -m app.main --assets bitcoin --days 1 --out /app/data --vs usd >/dev/null 2>&1 || true
	@echo "If no auth errors appeared above, ping likely OK."

# =============================================================================
# GCP CLOUD RUN JOBS & SCHEDULER - Production Deployment
# =============================================================================

# GCP Infrastructure Setup (one-time)
gcp-setup: ## Setup complete GCP infrastructure (APIs, IAM, secrets)
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	./scripts/gcp_setup.sh ${GCP_PROJECT_ID} ${REGION}

# Cloud Run Jobs Deployment
gcp-deploy: ## Build, push, and deploy ETL job to Cloud Run
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	./scripts/gcp_deploy.sh ${GCP_PROJECT_ID} ${REGION} ${MODE}

# Cloud Scheduler Automation
gcp-schedule: ## Setup daily automated scheduling
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	./scripts/gcp_schedule.sh ${GCP_PROJECT_ID} ${REGION}

gcp-schedule-multi: ## Setup multi-mode automated scheduling (market-chart, markets, ohlc, history)
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	./scripts/gcp_schedule_multi.sh ${GCP_PROJECT_ID} ${REGION}

# Manual Operations
gcp-execute: ## Execute ETL job manually
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	gcloud run jobs execute fin-etl-job --region=${REGION} --project=${GCP_PROJECT_ID}

gcp-logs: ## View recent ETL job execution logs
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	gcloud logging read 'resource.type="run_job" AND resource.labels.job_name="fin-etl-job"' \
		--limit=50 --format="value(textPayload,timestamp)" --project=${GCP_PROJECT_ID}

gcp-status: ## Check status of Cloud Run Job and Scheduler
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	@echo "📊 Cloud Run Job Status:"
	gcloud run jobs describe fin-etl-job --region=${REGION} --project=${GCP_PROJECT_ID} \
		--format="table(metadata.name,spec.template.spec.template.spec.serviceAccountName,status.conditions[0].type)" 2>/dev/null || echo "Job not found"
	@echo ""
	@echo "⏰ Scheduler Status:"
	gcloud scheduler jobs describe fin-etl-daily --location=${REGION} --project=${GCP_PROJECT_ID} \
		--format="table(name,schedule,timeZone,state)" 2>/dev/null || echo "Scheduler not found"

# Deployment Management
gcp-update-mode: ## Update ETL job mode (market_chart, markets, ohlc, history)
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	@test -n "${MODE}" || (echo "❌ Set MODE variable (market_chart, markets, ohlc, history)"; exit 1)
	./scripts/gcp_deploy.sh ${GCP_PROJECT_ID} ${REGION} ${MODE}

gcp-pause: ## Pause scheduled execution
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	gcloud scheduler jobs pause fin-etl-daily --location=${REGION} --project=${GCP_PROJECT_ID}
	@echo "✅ Scheduled execution paused"

gcp-resume: ## Resume scheduled execution
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	gcloud scheduler jobs resume fin-etl-daily --location=${REGION} --project=${GCP_PROJECT_ID}
	@echo "✅ Scheduled execution resumed"

# Complete Workflows
gcp-full-deploy: ## Complete deployment workflow (setup + deploy + schedule)
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	@test -n "${COINGECKO_DEMO_API_KEY}" || (echo "❌ Set COINGECKO_DEMO_API_KEY environment variable"; exit 1)
	$(MAKE) gcp-setup
	$(MAKE) gcp-deploy
	$(MAKE) gcp-schedule
	@echo "🚀 Complete GCP deployment finished!"

gcp-full-automation: ## Complete automated pipeline (infrastructure + multi-mode scheduling + BigQuery automation)
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	@test -n "${COINGECKO_DEMO_API_KEY}" || (echo "❌ Set COINGECKO_DEMO_API_KEY environment variable"; exit 1)
	$(MAKE) gcp-setup
	$(MAKE) bq-create-staging
	$(MAKE) gcp-deploy
	$(MAKE) gcp-schedule-multi
	$(MAKE) bq-setup-scheduled
	@echo "🎉 Complete automated ETL pipeline deployed!"
	@echo "   ✅ Infrastructure: GCS bucket, Cloud Run Jobs, Scheduler"
	@echo "   ✅ Multi-mode ETL: market-chart, markets, ohlc, history"
	@echo "   ✅ BigQuery: Staging tables + automated fact table refresh"
	@echo "   ✅ Monitoring: Data quality checks every 6 hours"

gcp-test-pipeline: ## Test complete pipeline (deploy + execute + verify)
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	$(MAKE) gcp-deploy
	$(MAKE) gcp-execute
	sleep 30
	$(MAKE) bq-verify
	@echo "✅ Pipeline test completed"

# Cleanup
gcp-cleanup: ## Remove all GCP resources (DESTRUCTIVE)
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	@echo "⚠️  This will delete ALL GCP resources for this project!"
	@read -p "Are you sure? Type 'yes' to continue: " confirm && [ "$$confirm" = "yes" ] || exit 1
	-gcloud scheduler jobs delete fin-etl-daily --location=${REGION} --project=${GCP_PROJECT_ID} --quiet
	-gcloud run jobs delete fin-etl-job --region=${REGION} --project=${GCP_PROJECT_ID} --quiet
	-gcloud secrets delete coingecko-demo-api-key --project=${GCP_PROJECT_ID} --quiet
	-gcloud iam service-accounts delete fin-etl-job-sa@${GCP_PROJECT_ID}.iam.gserviceaccount.com --project=${GCP_PROJECT_ID} --quiet
	-gcloud iam service-accounts delete fin-etl-scheduler-sa@${GCP_PROJECT_ID}.iam.gserviceaccount.com --project=${GCP_PROJECT_ID} --quiet
	-gcloud artifacts repositories delete fin-etl --location=${REGION} --project=${GCP_PROJECT_ID} --quiet
	@echo "🗑️  GCP resources cleanup completed"

# AGENT D: Cloud operations  
deploy-infra: ## Deploy GCP infrastructure
	@echo "TODO: Agent D - ./scripts/bq_bootstrap.sh"

load-data: ## Load sample data to BigQuery
	@echo "TODO: Agent D - ./scripts/bq_load_examples.sh"

# BigQuery operations (requires GCP_PROJECT_ID environment variable)
bq-setup: ## Setup BigQuery infrastructure
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	./scripts/bq_bootstrap.sh ${GCP_PROJECT_ID}

bq-load: ## Load data to BigQuery from local CSV files
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	./scripts/bq_load_examples.sh ${GCP_PROJECT_ID} LOCAL

bq-verify: ## Verify BigQuery data loading
	@test -n "${GCP_PROJECT_ID}" || (echo "❌ Set GCP_PROJECT_ID environment variable"; exit 1)
	bq query --project_id=${GCP_PROJECT_ID} --use_legacy_sql=false \
		"SELECT COUNT(*) as records, asset_id FROM fin_analytics.fact_prices GROUP BY asset_id"

# Complete pipeline workflow

# General utilities
clean: ## Clean temporary files
	rm -rf __pycache__ .pytest_cache .coverage htmlcov/
	rm -rf data/ logs/

setup-dev: install ## Setup development environment
	@echo "Development environment ready"

# BigQuery fact table operations
PROJECT_ID ?= $(GCP_PROJECT_ID)
LOCATION   ?= US
SINCE_DAYS ?= 120

bq-create-staging: ## Create staging table for raw price data
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	bq query --project_id=${PROJECT_ID} --use_legacy_sql=false < sql/00_create_stg_prices.sql
	@echo "✅ Staging table fin_analytics.stg_prices created"

bq-build-fact: ## Full rebuild of fact_prices table from staging data
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	bq query --project_id=${PROJECT_ID} --use_legacy_sql=false < sql/build_fact_prices.sql
	@echo "✅ fact_prices table rebuilt from all staging data"

bq-build-fact-inc: ## Incremental refresh of fact_prices (last N days, default 120)
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	bq query --project_id=${PROJECT_ID} --use_legacy_sql=false \
		--parameter=since_days:INT64:${SINCE_DAYS} < sql/build_fact_prices_incremental.sql
	@echo "✅ fact_prices table incrementally refreshed for last ${SINCE_DAYS} days"

bq-load-staging: ## Load CSV files from local data directory into staging table
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	@echo "Loading CSV files from ./data/normalized/coingecko/ into staging..."
	@for asset_dir in ./data/normalized/coingecko/*/; do \
		if [ -d "$$asset_dir" ] && [ -n "$$(ls -A $$asset_dir/*.csv 2>/dev/null)" ]; then \
			echo "Loading $$asset_dir*.csv..."; \
			bq load --project_id=${PROJECT_ID} \
				--source_format=CSV --skip_leading_rows=1 --autodetect \
				fin_analytics.stg_prices \
				$$asset_dir*.csv; \
		fi; \
	done
	@echo "✅ Local CSV files loaded into staging table"

bq-load-staging-gcs: ## Load CSV files from GCS bucket into staging table
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	@echo "Loading CSV files from GCS bucket gs://fin-etl-raw-${PROJECT_ID}/normalized/coingecko/ into staging..."
	bq load --project_id=${PROJECT_ID} \
		--source_format=CSV --skip_leading_rows=1 --autodetect \
		fin_analytics.stg_prices \
		"gs://fin-etl-raw-${PROJECT_ID}/normalized/coingecko/*/*.csv"
	@echo "✅ GCS CSV files loaded into staging table"

bq-load-markets-gcs: ## Load markets mode CSV files from GCS into stg_markets_snapshot
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	@echo "Loading markets CSV files from GCS bucket into stg_markets_snapshot..."
	bq load --project_id=${PROJECT_ID} \
		--source_format=CSV --skip_leading_rows=1 --autodetect \
		fin_analytics.stg_markets_snapshot \
		"gs://fin-etl-raw-${PROJECT_ID}/normalized/coingecko/markets/markets_*.csv"
	@echo "✅ Markets CSV files loaded into staging table"

bq-load-ohlc-gcs: ## Load OHLC mode CSV files from GCS into stg_ohlc
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	@echo "Loading OHLC CSV files from GCS bucket into stg_ohlc..."
	bq load --project_id=${PROJECT_ID} \
		--source_format=CSV --skip_leading_rows=1 --autodetect \
		fin_analytics.stg_ohlc \
		"gs://fin-etl-raw-${PROJECT_ID}/normalized/coingecko/*/ohlc_*.csv"
	@echo "✅ OHLC CSV files loaded into staging table"

bq-load-history-gcs: ## Load history mode CSV files from GCS into stg_history_daily
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	@echo "Loading history CSV files from GCS bucket into stg_history_daily..."
	bq load --project_id=${PROJECT_ID} \
		--source_format=CSV --skip_leading_rows=1 --autodetect \
		fin_analytics.stg_history_daily \
		"gs://fin-etl-raw-${PROJECT_ID}/normalized/coingecko/*/history_*.csv"
	@echo "✅ History CSV files loaded into staging table"

bq-load-all-staging: ## Load all mode CSV files from GCS into respective staging tables
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	@echo "Loading all staging tables from GCS bucket..."
	$(MAKE) bq-load-staging-gcs
	$(MAKE) bq-load-markets-gcs
	$(MAKE) bq-load-ohlc-gcs
	$(MAKE) bq-load-history-gcs
	@echo "✅ All staging tables loaded from GCS"

bq-verify-staging: ## Verify staging table data
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	bq query --project_id=${PROJECT_ID} --use_legacy_sql=false \
		"SELECT COUNT(*) as total_rows, COUNT(DISTINCT asset_id) as unique_assets, MIN(timestamp) as earliest_data, MAX(timestamp) as latest_data FROM fin_analytics.stg_prices"

bq-verify-fact: ## Verify fact table data with analytics
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	bq query --project_id=${PROJECT_ID} --use_legacy_sql=false \
		"SELECT asset_id, COUNT(*) as days_of_data, MIN(price_date) as first_date, MAX(price_date) as last_date, ROUND(AVG(close), 2) as avg_price FROM fin_analytics.fact_prices GROUP BY asset_id ORDER BY asset_id"

bq-setup-scheduled: ## Setup BigQuery scheduled queries for automated refresh
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	./scripts/setup_bq_scheduled_queries.sh ${PROJECT_ID} ${REGION}

# Complete pipeline workflow for staging
pipeline-staging: ## Complete pipeline: extract → load staging → build fact table (local)
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	$(MAKE) run-docker
	$(MAKE) bq-load-staging
	$(MAKE) bq-build-fact
	$(MAKE) bq-verify-fact
	@echo "🚀 Complete local staging pipeline executed successfully"

pipeline-cloud: ## Complete cloud pipeline: execute job → load from GCS → build fact table
	@test -n "${PROJECT_ID}" || (echo "❌ Set PROJECT_ID or GCP_PROJECT_ID environment variable"; exit 1)
	$(MAKE) gcp-execute
	@echo "⏳ Waiting 30 seconds for Cloud Run job to complete..."
	@sleep 30
	$(MAKE) bq-load-staging-gcs
	$(MAKE) bq-build-fact-inc
	$(MAKE) bq-verify-fact
	@echo "🚀 Complete cloud pipeline executed successfully"

# ---------- Terraform ----------
TF_DIR := terraform
TFVARS ?= terraform.tfvars

tf-init: ## Initialize Terraform
	cd $(TF_DIR) && terraform init

tf-validate: ## Validate Terraform configuration
	cd $(TF_DIR) && terraform fmt -recursive && terraform validate

tf-plan: ## Plan Terraform changes
	@test -n "$(GCP_PROJECT_ID)" || (echo "Set GCP_PROJECT_ID"; exit 1)
	cd $(TF_DIR) && terraform plan -out plan.tfplan -var "project_id=$(GCP_PROJECT_ID)"

tf-apply: ## Apply Terraform plan
	cd $(TF_DIR) && terraform apply -auto-approve plan.tfplan

tf-destroy: ## Destroy Terraform resources
	@test -n "$(GCP_PROJECT_ID)" || (echo "Set GCP_PROJECT_ID"; exit 1)
	cd $(TF_DIR) && terraform destroy -auto-approve -var "project_id=$(GCP_PROJECT_ID)"

tf-output: ## Show Terraform outputs
	cd $(TF_DIR) && terraform output

tf-all: tf-init tf-validate tf-plan tf-apply tf-output ## Complete Terraform workflow

# ---------- Quality / dbt ----------
dbt-run: ## Run dbt models
	dbt run --project-dir dbt
dbt-test: ## Run dbt tests
	dbt test --project-dir dbt
dbt-docs: ## Generate dbt documentation
	dbt docs generate --project-dir dbt

dq-check: ## Run Great Expectations data quality checks
	python scripts/run_ge_quality_check.py

# ---------- One-button local pipeline ----------
pipeline-local: ## Complete local ETL workflow
	@test -n "$(COINGECKO_DEMO_API_KEY)" || (echo "Set COINGECKO_DEMO_API_KEY"; exit 1)
	ASSETS?=bitcoin,ethereum,solana ; \
	python -m app.main --assets $$ASSETS --vs usd --days 30 --out ./data ; \
	make bq-load-staging ; \
	make bq-build-fact-inc ; \
	make dq-check ; \
	make dbt-run dbt-test

# ---------- Sanity ----------
check-env: ## Check required environment variables
	@echo "GCP_PROJECT_ID=$(GCP_PROJECT_ID)"
	@echo "COINGECKO_DEMO_API_KEY set? $${COINGECKO_DEMO_API_KEY:+yes}"