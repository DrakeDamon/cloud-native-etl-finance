# 1-Day MVP Implementation Plan

## Timeline & Approach
- **Total Duration**: 8 hours (1 working day)
- **Task Size**: ≤150 LOC or ≤30 minutes per task
- **Strategy**: Complete MVP functionality first, then polish
- **Rollback**: Each task commits independently, can revert individual PRs

## Task Breakdown

### Phase 1: Foundation (2 hours)

#### Task 1.1: Repository Scaffolding (30 min)
**Scope**: Core project structure and initial documentation
- Create folder structure (`app/`, `docs/`, `sql/`, `scripts/`, `tests/`, `docker/`)
- Add `.gitignore` for Python/Docker/GCP
- Create `README.md` with quickstart
- Add `requirements.txt` skeleton

**Definition of Done**:
- [ ] All required directories exist
- [ ] `.gitignore` covers Python, Docker, env files, data outputs
- [ ] README has clear 5-minute setup instructions
- [ ] Project can be cloned and basic structure verified

**Rollback**: Delete created files/folders

#### Task 1.2: Configuration System (30 min)
**Scope**: Config management and environment setup
- Create `.env.example` (no secrets)
- Add `config/config.yml` with asset list, paths, API settings
- Basic config parsing in Python

**Definition of Done**:
- [ ] Config loads from both `.env` and `config.yml`
- [ ] Asset list configurable (BTC, ETH default)
- [ ] Output paths configurable
- [ ] No hardcoded values in main application code

**Rollback**: Remove config files, revert to hardcoded values

#### Task 1.3: Architecture Documentation (30 min)
**Scope**: Technical architecture and data flow diagrams
- Create `/docs/ARCHITECTURE.md` with Mermaid diagram
- Document data model and processing flow
- Add security considerations

**Definition of Done**:
- [ ] Mermaid diagram renders correctly in Markdown preview
- [ ] Data flow from API → GCS → BigQuery → Looker documented
- [ ] Security notes address service accounts and least privilege

**Rollback**: Remove architecture docs (won't affect code)

#### Task 1.4: Python Application Skeleton (30 min)
**Scope**: Basic Python app structure and CLI interface
- Create `app/main.py` with CLI argument parsing
- Add basic logging configuration
- Stub main functions (extract, normalize, upload)

**Definition of Done**:
- [ ] `python app/main.py --help` shows usage
- [ ] CLI accepts `--assets`, `--output-dir`, `--date-range` parameters  
- [ ] Logging outputs to console with timestamps
- [ ] Application runs without errors (stubs only)

**Rollback**: Remove `app/main.py`

### Phase 2: Core Functionality (3 hours)

#### Task 2.1: CoinGecko API Integration (45 min)
**Scope**: HTTP client for fetching crypto data
- Research CoinGecko API endpoints and response format
- Implement API client with error handling
- Add request retry logic with exponential backoff
- Basic rate limiting (simple delay between requests)

**Definition of Done**:
- [ ] Successfully fetches BTC and ETH historical data
- [ ] Handles HTTP errors gracefully (logs and continues)
- [ ] Rate limiting prevents API throttling
- [ ] Raw JSON responses saved to local files

**Rollback**: Remove API client code, revert to stubs

#### Task 2.2: Data Normalization (45 min) 
**Scope**: Transform JSON responses to structured CSV
- Parse JSON response fields
- Convert to standardized schema (timestamp, asset_id, price)
- Write CSV with proper headers and formatting
- Handle missing/invalid data points

**Definition of Done**:
- [ ] CSV files generated with consistent schema
- [ ] Timestamps converted to ISO format
- [ ] Asset names normalized (BTC→bitcoin, ETH→ethereum)
- [ ] Invalid data logged but doesn't crash pipeline

**Rollback**: Remove normalization code, keep raw JSON only

#### Task 2.3: Local File Management (30 min)
**Scope**: File output organization and GCS upload stub
- Implement directory structure (`/data/raw/`, `/data/normalized/`)
- Add timestamp-based file naming
- Create GCS upload interface (stub implementation)
- Add file validation (size, format checks)

**Definition of Done**:
- [ ] Files organized by asset and timestamp
- [ ] Directory auto-creation works
- [ ] GCS upload interface defined (no actual upload)
- [ ] File validation catches empty/corrupt files

**Rollback**: Remove file management, output to current directory

#### Task 2.4: End-to-End Integration Test (30 min)
**Scope**: Verify complete data pipeline locally
- Run full extraction for BTC/ETH
- Verify both raw JSON and normalized CSV created
- Validate data completeness and format
- Add logging for row counts and file paths

**Definition of Done**:
- [ ] `python app/main.py --assets BTC,ETH` completes successfully
- [ ] Both raw and normalized files contain >0 rows
- [ ] Log output shows processing summary
- [ ] No errors or warnings for happy path

**Rollback**: Fix integration issues or revert problematic tasks

### Phase 3: Quality & Infrastructure (2 hours)

#### Task 3.1: Unit Tests (45 min)
**Scope**: Test coverage for core business logic
- Add `tests/fixtures/` with sample CoinGecko responses
- Test JSON parsing and normalization logic
- Test configuration loading
- Test error handling scenarios

**Definition of Done**:
- [ ] `pytest tests/` passes all tests
- [ ] Coverage for JSON parsing, CSV generation, config loading
- [ ] Mock API responses prevent external dependencies
- [ ] Tests run in <10 seconds

**Rollback**: Remove test files (won't affect main functionality)

#### Task 3.2: Docker Containerization (30 min)
**Scope**: Container for Cloud Run deployment  
- Create `docker/Dockerfile` with Python 3.11 base
- Pin package versions and optimize layers
- Add container health check
- Test local container build and run

**Definition of Done**:
- [ ] `docker build -t crypto-etl .` succeeds
- [ ] Container runs extraction successfully  
- [ ] Image size <500MB
- [ ] No security warnings from container scan

**Rollback**: Remove Dockerfile (doesn't affect local Python execution)

#### Task 3.3: Makefile & Development Tools (30 min)
**Scope**: Developer workflow automation
- Add `Makefile` with install, test, run-local, build, lint targets
- Configure ruff and black for code formatting
- Add pre-commit hooks setup (optional)

**Definition of Done**:
- [ ] `make install` sets up environment
- [ ] `make test` runs pytest  
- [ ] `make run-local` executes end-to-end pipeline
- [ ] `make lint` and `make format` work correctly

**Rollback**: Remove Makefile, run commands manually

#### Task 3.4: CI Workflow (15 min)
**Scope**: GitHub Actions for automated testing
- Create `.github/workflows/ci.yml`
- Run lint, test, and build on push/PR
- Matrix testing across Python versions (optional)

**Definition of Done**:
- [ ] Workflow triggers on push/PR
- [ ] All quality checks pass
- [ ] Build artifacts generated (if applicable)
- [ ] Fast execution (<5 minutes)

**Rollback**: Remove workflow file (doesn't affect local development)

### Phase 4: SQL & Documentation (1.5 hours)

#### Task 4.1: BigQuery SQL Scripts (30 min)
**Scope**: Data warehouse table creation and transformations
- Create `sql/01_dim_asset.sql` for asset dimension
- Create `sql/02_fact_prices_raw.sql` for raw price data
- Create `sql/03_build_fact_prices.sql` for calculated metrics (MA, returns)
- Add `sql/99_examples.sql` with sample queries

**Definition of Done**:
- [ ] All SQL files have valid syntax (check with BigQuery validator)
- [ ] Comments explain business logic and calculations
- [ ] Parameterized queries use `<PROJECT_ID>`, `<DATASET>` placeholders
- [ ] Moving averages and volatility calculations correct

**Rollback**: Remove SQL files (doesn't affect Python pipeline)

#### Task 4.2: Deployment Scripts (30 min)
**Scope**: BigQuery setup and data loading automation
- Create `scripts/bq_bootstrap.sh` for dataset/table creation
- Create `scripts/bq_load_examples.sh` for GCS → BigQuery loading
- Create `scripts/sched_query_instructions.md` for scheduled queries

**Definition of Done**:
- [ ] Scripts use parameterized values for project/dataset
- [ ] Copy-pasteable commands with clear instructions
- [ ] Error handling for resource already exists
- [ ] Scheduled query setup documented step-by-step

**Rollback**: Remove scripts (doesn't affect core functionality)

#### Task 4.3: Dashboard Documentation (30 min)
**Scope**: Looker Studio connection and visualization guide
- Create `/docs/DASHBOARD_GUIDE.md`
- Document BigQuery connection steps
- Provide sample chart configurations (price, MA overlay, returns)
- Include screenshot placeholders

**Definition of Done**:
- [ ] Step-by-step Looker Studio connection instructions
- [ ] 3 chart types documented with field mappings
- [ ] Troubleshooting section for common issues
- [ ] Clear enough for non-technical user to follow

**Rollback**: Remove dashboard docs (doesn't affect pipeline)

### Phase 5: Final Polish (30 min)

#### Task 5.1: Security & Compliance Documentation (15 min)
**Scope**: Security best practices documentation
- Create `/docs/SECURITY_NOTES.md`
- Document service account permissions
- Add secrets management guidelines
- Include data privacy considerations

**Definition of Done**:
- [ ] Least privilege principle documented for GCP IAM
- [ ] Secret management best practices explained
- [ ] Data retention and privacy guidelines included

**Rollback**: Remove security docs (optional deliverable)

#### Task 5.2: Build Notes & Changelog (15 min)
**Scope**: Implementation log and future maintenance
- Create `/docs/BUILD_NOTES.md` with implementation decisions
- Initialize `/docs/CHANGELOG.md` with proper format
- Add data quality documentation stub

**Definition of Done**:
- [ ] Build notes explain key implementation choices
- [ ] Changelog follows standard format (Keep a Changelog)
- [ ] Data quality future roadmap documented

**Rollback**: Remove documentation files

## Success Metrics

### MVP Complete When:
- [ ] `make run-local` fetches BTC/ETH data successfully  
- [ ] Raw JSON and normalized CSV files created with >0 rows
- [ ] `make test && make lint` passes completely
- [ ] Docker container builds and runs
- [ ] All SQL scripts have valid syntax
- [ ] Documentation provides clear deployment path

### Quality Gates:
- No hardcoded secrets or credentials in code
- All external dependencies pinned to specific versions  
- Error handling doesn't crash pipeline on API failures
- Logs provide sufficient detail for troubleshooting
- Code follows Python best practices (PEP 8, type hints where appropriate)

## Risk Mitigation

### High-Risk Tasks:
- **Task 2.1 (API Integration)**: May hit rate limits or API changes
  - **Mitigation**: Start with single asset, add caching
- **Task 2.4 (Integration Test)**: Dependencies may fail in sequence
  - **Mitigation**: Test each component individually first

### Contingency Plans:
- If CoinGecko API unavailable: Use sample data fixtures
- If BigQuery SQL issues: Focus on table creation, defer transforms
- If Docker problems: Ensure Python pipeline works locally
- If time constraints: Defer Phase 5 (documentation polish)

## Handoff Deliverables

### For Cloud Deployment:
1. Complete `/scripts/` directory with parameterized commands
2. Security and IAM setup documentation
3. Cost estimation and monitoring setup guides
4. Troubleshooting runbook

### For Ongoing Maintenance:
1. Data quality monitoring setup
2. Pipeline failure alerting configuration  
3. Schema evolution procedures
4. Performance optimization guidelines

---
*Estimated Total: 8 hours*  
*Critical Path: API Integration → Data Processing → Quality Validation*  
*Buffer: 30 minutes for unexpected issues*