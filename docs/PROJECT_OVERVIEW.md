# Cloud-Native ETL Finance Pipeline - Project Overview

## Executive Summary
Building a production-ready, cloud-native ETL pipeline for public financial data (cryptocurrency) using GCP stack. The system will ingest crypto market data from CoinGecko API, process it through BigQuery, and provide visualization capabilities via Looker Studio.

## Scope & Objectives

### Primary Scope
- **Data Source**: CoinGecko API (BTC, ETH initially)
- **Data Types**: Historical price candles, market metrics
- **Processing**: Raw JSON → Normalized CSV → BigQuery tables
- **Analytics**: Moving averages, daily returns, volatility calculations
- **Visualization**: Looker Studio dashboards

### Hard Constraints
- **Local Development Only**: No cloud commands executed, all scripts/docs provided
- **Production-Ready**: All code, tests, docs, IaC stubs, CI ready for deployment
- **Time-Boxed**: 1-day MVP delivery target

## Technology Stack

### Core Components
- **Language**: Python 3.11
- **Container**: Docker (for Cloud Run Job)
- **Storage**: Google Cloud Storage (landing zone)
- **Warehouse**: BigQuery (SQL transforms + scheduled queries)
- **BI**: Looker Studio
- **Quality**: pytest, ruff, black
- **CI/CD**: GitHub Actions

### Data Architecture
```
CoinGecko API → Python Extractor → GCS → BigQuery → Looker Studio
     ↓              ↓               ↓        ↓           ↓
  REST JSON    Docker Container   Raw/Norm  Transforms  Charts
```

## Milestones & Deliverables

### 1-Day MVP Scope
**Core Functionality (Must Have)**
- [ ] Python extractor fetches BTC/ETH data locally
- [ ] Raw JSON + normalized CSV output to `/data/` directories
- [ ] BigQuery SQL scripts (documented, not executed)
- [ ] Docker containerization working
- [ ] Makefile with all commands
- [ ] Basic unit tests passing
- [ ] Documentation for dashboard setup

**Quality & Production Readiness (Must Have)**
- [ ] CI workflow configured
- [ ] Linting and formatting tools
- [ ] Security best practices (no secrets in code)
- [ ] Architecture documentation with Mermaid diagrams

**Future Enhancements (Nice to Have)**
- [ ] IaC Terraform stubs
- [ ] Great Expectations data quality
- [ ] Extended crypto asset coverage
- [ ] Real-time streaming capabilities

## Data Model

### Dimensional Model
```sql
-- Dimensions
dim_asset(asset_id STRING, symbol STRING, name STRING)

-- Facts
fact_prices_raw(ts TIMESTAMP, asset_id STRING, price NUMERIC)
  PARTITION BY DATE(ts)

fact_prices(
  price_date DATE,
  asset_id STRING, 
  close NUMERIC,
  ma7 NUMERIC,
  ma30 NUMERIC, 
  ma90 NUMERIC,
  daily_return NUMERIC,
  volatility_30d NUMERIC
)
```

## Risks & Mitigation Strategies

### High-Risk Items
1. **API Rate Limits**
   - Risk: CoinGecko throttling/blocking requests
   - Mitigation: Built-in rate limiting, exponential backoff

2. **Data Quality**
   - Risk: Missing/corrupt data from API
   - Mitigation: Validation, retry logic, data quality checks

3. **Configuration Drift**
   - Risk: Local dev vs cloud environment differences  
   - Mitigation: Docker containerization, environment parity

### Medium-Risk Items
1. **Scope Creep**
   - Risk: Adding too many features within 1-day timeline
   - Mitigation: Strict MVP definition, deferring nice-to-haves

2. **BigQuery Schema Evolution**
   - Risk: Breaking changes to data model
   - Mitigation: Versioned schemas, migration scripts

## Assumptions & Dependencies

### Key Assumptions
- CoinGecko free tier API limits sufficient for MVP
- BigQuery standard SQL compatibility
- Looker Studio free tier meets visualization needs
- Docker available in target deployment environment

### External Dependencies
- CoinGecko API availability and stability
- GCP service availability
- Python package ecosystem (requests, pandas, etc.)

### Internal Dependencies
- None (greenfield project)

## Success Criteria

### Technical Success
- `make run-local` executes end-to-end successfully
- All data files generated with >0 rows
- `make test && make lint` passes
- SQL scripts validated for syntax
- Docker container builds and runs

### Business Success
- Clear path to cloud deployment documented
- Scalable architecture for additional assets
- BI dashboard mockups/instructions complete
- Security and compliance considerations addressed

## Next Steps
1. **PLAN Phase**: Create detailed work breakdown and task schedule
2. **EXECUTE Phase**: Implement in PR-sized chunks with continuous validation
3. **HANDOFF**: Provide complete deployment runbook and operational docs

---
*Generated: 2025-08-10*
*MVP Target: 1-Day Local Development*
*Cloud Deployment: Scripts & Documentation Only*