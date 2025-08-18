# Cloud-Native ETL Finance Pipeline

**Production-Ready Cryptocurrency Data Pipeline** - Complete serverless ETL infrastructure with automated scheduling.

## 🚀 Quick Start

### Local Development (5 minutes)
```bash
# 1. Clone and setup
git clone https://github.com/DrakeDamon/cloud-native-etl-finance.git
cd cloud-native-etl-finance
cp .env.example .env  # Edit with your CoinGecko Demo API key
make install

# 2. Run locally
make run-local        # Fetch BTC/ETH data to ./data/

# 3. Docker execution
make build
make run-docker       # Run ETL in container
```

### Cloud Production Deployment
```bash
# 1. Setup GCP environment
export GCP_PROJECT_ID="your-project-id"
export COINGECKO_DEMO_API_KEY="CG-your-api-key"

# 2. Complete deployment (one command)
make gcp-full-deploy  # Setup + Deploy + Schedule

# 3. Monitor and manage
make gcp-status       # Check job and scheduler status
make gcp-logs         # View execution logs
make gcp-execute      # Manual execution
```

## 📁 Multi-Agent Directory Structure

Each directory is owned by a specific agent to prevent merge conflicts:

### 🐍 Agent A: Python Extractor (`app/`)
- **Scope**: CoinGecko API integration, data normalization, CLI interface
- **Files**: `app/main.py`, `app/config.yml`
- **Focus**: Pure Python extraction and processing logic

### 🐳 Agent B: Docker (`docker/`)
- **Scope**: Containerization for Cloud Run deployment  
- **Files**: `docker/Dockerfile`
- **Focus**: Container optimization, security, Cloud Run compatibility

### 📊 Agent C: SQL (`sql/`)
- **Scope**: BigQuery schema, transformations, analytical queries
- **Files**: `sql/*.sql` (DDL, DML, examples)
- **Focus**: Data warehouse design and SQL optimization

### ⚙️ Agent D: Scripts (`scripts/`)
- **Scope**: GCP deployment automation, BigQuery operations
- **Files**: `scripts/*.sh`, `scripts/*.md`
- **Focus**: Infrastructure setup and operational scripts

### 📖 Agent E: Documentation (`docs/`)
- **Scope**: Architecture, security, dashboard guides
- **Files**: `docs/*.md` (existing planning docs)
- **Focus**: Technical documentation and user guides

### 🏗️ Agent F: Infrastructure (`infra/`)
- **Scope**: IaC stubs, GCP resource provisioning
- **Files**: `infra/gcloud_commands.md`, `infra/terraform/`
- **Focus**: Infrastructure as Code and deployment automation

### 🧪 Agent G: Testing (`tests/`)
- **Scope**: Unit tests, fixtures, quality assurance
- **Files**: `tests/*.py`, `tests/fixtures/`
- **Focus**: Comprehensive test coverage and validation

### 🔄 Agent H: CI/CD (`.github/`)
- **Scope**: GitHub Actions, automated quality gates
- **Files**: `.github/workflows/ci.yml`
- **Focus**: Continuous integration and deployment automation

## 🎯 MVP Scope

**Data Pipeline**: CoinGecko API → Python ETL → GCS → BigQuery → Looker Studio

**Assets**: BTC, ETH (configurable)
**Processing**: Raw JSON + Normalized CSV → Dimensional model with moving averages
**Deployment**: Docker container ready for Cloud Run
**Quality**: Unit tests, linting, CI/CD pipeline

## 🔧 Development Workflow

1. **Agent Assignment**: Each agent works in their designated directory only
2. **Parallel Development**: Agents can work simultaneously without conflicts
3. **Integration**: Use placeholder interfaces until ready to integrate
4. **Testing**: Agent G provides test framework for all components
5. **Documentation**: Agent E maintains comprehensive docs

## 🏗️ Architecture

### Production Infrastructure
- **Cloud Run Jobs**: Serverless ETL execution with auto-scaling
- **Cloud Scheduler**: Automated daily/hourly data extraction  
- **BigQuery**: Data warehouse with advanced analytics (moving averages, volatility)
- **Secret Manager**: Secure API key storage
- **Artifact Registry**: Private container registry

### Cost Optimization
- **Estimated Monthly Cost**: ~$2.36/month
- **Resource Limits**: 1 vCPU, 1 GiB memory, 1-hour timeout
- **Smart Scheduling**: Configurable extraction frequency by mode

## 📊 Data Pipeline Features

### Multi-Endpoint Support
| Mode | Endpoint | Use Case | Scheduling |
|------|----------|----------|------------|
| `market_chart` | Historical time series | Backfill & daily updates | Daily 2 AM |
| `markets` | Current market snapshots | Real-time portfolio tracking | Every 6 hours |
| `ohlc` | Trading candles | Technical analysis | Daily after close |
| `history` | Point-in-time data | Specific date analysis | Weekly |

### Analytics Ready
- **Moving Averages**: 7, 30, 90-day calculations
- **Volatility Metrics**: Rolling standard deviation
- **Technical Indicators**: Golden cross detection
- **Risk Analysis**: Drawdown and correlation analysis

## 📋 Implementation Status

- ✅ **Agent A**: Multi-endpoint Python extractor with authentication
- ✅ **Agent B**: Production Docker container (287MB optimized)
- ✅ **Agent C**: BigQuery data warehouse with 7 tables + analytics
- ✅ **Agent D**: Complete GCP deployment automation (15+ scripts)
- ✅ **Cloud Deployment**: Cloud Run Jobs + Scheduler + monitoring

## 🚀 Production Ready

- **Security**: OIDC authentication, Secret Manager, least-privilege IAM
- **Monitoring**: Cloud Logging, execution tracking, alerting-ready
- **Reliability**: Retry logic, graceful error handling, auto-scaling
- **Documentation**: Complete deployment guides and troubleshooting

---

## 📚 Documentation

- **[Cloud Run Deployment Guide](docs/CLOUD_RUN_DEPLOYMENT.md)**: Complete production deployment
- **[Build Notes](docs/BUILD_NOTES.md)**: Detailed implementation notes
- **[BigQuery Best Practices](docs/BIGQUERY_BEST_PRACTICES.md)**: Data warehouse optimization
- **[Architecture](docs/ARCHITECTURE.md)**: System design and patterns
- **[Implementation Plan](docs/PLAN.md)**: Development roadmap

## 🔗 Links

- **Repository**: https://github.com/DrakeDamon/cloud-native-etl-finance
- **CoinGecko API**: https://www.coingecko.com/en/api/pricing
- **Google Cloud Platform**: https://cloud.google.com/