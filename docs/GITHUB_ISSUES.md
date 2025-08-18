# GitHub Issues for Cloud-Native ETL Finance Pipeline

## Issue Template & Labels

### Suggested Labels:
- `enhancement`: New feature or request
- `bug`: Something isn't working
- `documentation`: Improvements or additions to documentation
- `infrastructure`: Infrastructure and deployment related
- `testing`: Testing related changes
- `priority/high`: High priority items
- `priority/medium`: Medium priority items
- `size/small`: <30 min, <50 LOC
- `size/medium`: 30-60 min, 50-150 LOC
- `phase/foundation`: Phase 1 tasks
- `phase/core`: Phase 2 tasks
- `phase/quality`: Phase 3 tasks
- `phase/sql-docs`: Phase 4 tasks
- `phase/polish`: Phase 5 tasks

---

## Phase 1: Foundation Issues

### Issue #1: Repository Scaffolding
**Title**: Set up project structure and initial documentation  
**Labels**: `enhancement`, `documentation`, `phase/foundation`, `size/small`, `priority/high`

**Description**:
Create the foundational project structure for the crypto ETL pipeline.

**Tasks**:
- [ ] Create folder structure (`app/`, `docs/`, `sql/`, `scripts/`, `tests/`, `docker/`)
- [ ] Add `.gitignore` for Python/Docker/GCP artifacts
- [ ] Create `README.md` with 5-minute quickstart instructions
- [ ] Add `requirements.txt` skeleton

**Acceptance Criteria**:
- All required directories exist and are properly organized
- `.gitignore` covers Python cache, Docker images, env files, data outputs  
- README provides clear setup and run instructions
- Project structure follows Python best practices

**Estimated Time**: 30 minutes

---

### Issue #2: Configuration Management System
**Title**: Implement flexible configuration system  
**Labels**: `enhancement`, `phase/foundation`, `size/small`, `priority/high`

**Description**:
Set up configuration management using .env and YAML files to avoid hardcoded values.

**Tasks**:
- [ ] Create `.env.example` with required environment variables (no secrets)
- [ ] Add `config/config.yml` with asset list, file paths, API settings
- [ ] Implement Python config parsing for both file types
- [ ] Add validation for required configuration values

**Acceptance Criteria**:
- Config loads successfully from both `.env` and `config.yml`
- Asset list is configurable (defaults to BTC, ETH)
- Output paths and API settings configurable
- No hardcoded values remain in main application code
- Config validation prevents runtime errors

**Estimated Time**: 30 minutes

---

### Issue #3: Architecture Documentation
**Title**: Create technical architecture documentation  
**Labels**: `documentation`, `phase/foundation`, `size/small`, `priority/medium`

**Description**:
Document the system architecture with diagrams and design decisions.

**Tasks**:
- [ ] Create `/docs/ARCHITECTURE.md` with comprehensive system overview
- [ ] Add Mermaid diagram showing data flow: API → Docker → GCS → BigQuery → Looker
- [ ] Document data model and table relationships
- [ ] Include security considerations and best practices

**Acceptance Criteria**:
- Mermaid diagram renders correctly in Markdown preview
- Data flow clearly documented from source to visualization
- Security notes address service accounts and least privilege
- Architecture supports future enhancements (streaming, more assets)

**Estimated Time**: 30 minutes

---

### Issue #4: Python Application Skeleton
**Title**: Create CLI application foundation  
**Labels**: `enhancement`, `phase/foundation`, `size/small`, `priority/high`

**Description**:
Build the basic Python application structure with CLI interface and logging.

**Tasks**:
- [ ] Create `app/main.py` with argument parsing using argparse
- [ ] Add structured logging configuration with timestamps
- [ ] Implement stub functions for main workflows (extract, normalize, upload)
- [ ] Add CLI parameters: `--assets`, `--output-dir`, `--date-range`

**Acceptance Criteria**:
- `python app/main.py --help` displays comprehensive usage information
- CLI accepts and validates all required parameters
- Logging outputs formatted messages with timestamps
- Application runs without errors (stub functions only)
- Code follows Python best practices and PEP 8

**Estimated Time**: 30 minutes

---

## Phase 2: Core Functionality Issues

### Issue #5: CoinGecko API Integration
**Title**: Implement robust CoinGecko API client  
**Labels**: `enhancement`, `phase/core`, `size/medium`, `priority/high`

**Description**:
Create HTTP client for fetching cryptocurrency data with proper error handling and rate limiting.

**Tasks**:
- [ ] Research CoinGecko API endpoints for historical price data
- [ ] Implement HTTP client using requests library with session management
- [ ] Add exponential backoff retry logic for transient failures
- [ ] Implement basic rate limiting to prevent API throttling
- [ ] Add comprehensive error handling for different HTTP status codes

**Acceptance Criteria**:
- Successfully fetches BTC and ETH historical data
- Gracefully handles HTTP errors without crashing
- Rate limiting prevents API quota exhaustion
- Raw JSON responses saved to structured file paths
- Retry logic recovers from transient network issues

**Estimated Time**: 45 minutes

---

### Issue #6: Data Normalization Engine
**Title**: Transform API responses to structured data  
**Labels**: `enhancement`, `phase/core`, `size/medium`, `priority/high`

**Description**:
Parse JSON responses and convert to standardized CSV format for downstream processing.

**Tasks**:
- [ ] Parse CoinGecko JSON response fields (timestamps, prices, volumes)
- [ ] Convert to standardized schema: (timestamp, asset_id, price, volume)
- [ ] Generate CSV files with proper headers and data types
- [ ] Handle missing or invalid data points gracefully
- [ ] Add data validation and quality checks

**Acceptance Criteria**:
- CSV files generated with consistent schema across all assets
- Timestamps converted to ISO 8601 format for BigQuery compatibility
- Asset names normalized (BTC→bitcoin, ETH→ethereum) 
- Invalid data logged as warnings but doesn't crash pipeline
- Output validates against expected schema

**Estimated Time**: 45 minutes

---

### Issue #7: Local File Management
**Title**: Implement file organization and GCS upload interface  
**Labels**: `enhancement`, `phase/core`, `size/small`, `priority/high`

**Description**:
Organize output files and create interface for cloud storage uploads.

**Tasks**:
- [ ] Implement directory structure: `/data/raw/<asset>/`, `/data/normalized/<asset>/`
- [ ] Add timestamp-based file naming convention
- [ ] Create GCS upload interface with proper abstractions (stub implementation)
- [ ] Add file validation (size checks, format validation)
- [ ] Implement cleanup for old files (configurable retention)

**Acceptance Criteria**:
- Files organized hierarchically by asset and timestamp
- Directory auto-creation works correctly
- GCS upload interface defined with clear method signatures
- File validation catches empty or corrupt files
- Old files cleaned up based on retention policy

**Estimated Time**: 30 minutes

---

### Issue #8: End-to-End Integration Testing
**Title**: Validate complete data pipeline  
**Labels**: `testing`, `phase/core`, `size/small`, `priority/high`

**Description**:
Test the complete data flow from API to local files.

**Tasks**:
- [ ] Run full extraction process for BTC and ETH
- [ ] Verify both raw JSON and normalized CSV files are created
- [ ] Validate data completeness and format correctness
- [ ] Add comprehensive logging for row counts, processing time, file paths
- [ ] Test error scenarios (API failures, disk space, invalid responses)

**Acceptance Criteria**:
- `python app/main.py --assets BTC,ETH` completes successfully
- Both raw and normalized files contain expected number of rows
- Log output provides clear processing summary with metrics
- No errors or warnings in happy path execution
- Error scenarios handled gracefully with appropriate messages

**Estimated Time**: 30 minutes

---

## Phase 3: Quality & Infrastructure Issues

### Issue #9: Unit Test Suite
**Title**: Create comprehensive test coverage  
**Labels**: `testing`, `phase/quality`, `size/medium`, `priority/medium`

**Description**:
Build unit tests for core business logic with fixtures and mocks.

**Tasks**:
- [ ] Create `tests/fixtures/` with sample CoinGecko API responses
- [ ] Test JSON parsing and data normalization logic
- [ ] Test configuration loading and validation
- [ ] Test error handling scenarios with mocked failures
- [ ] Add pytest configuration and test discovery

**Acceptance Criteria**:
- `pytest tests/` passes all tests with clear output
- Coverage includes JSON parsing, CSV generation, config loading
- Tests use fixtures to avoid external API dependencies
- Test execution completes in under 10 seconds
- Clear test failure messages for debugging

**Estimated Time**: 45 minutes

---

### Issue #10: Docker Containerization
**Title**: Create production-ready Docker container  
**Labels**: `infrastructure`, `phase/quality`, `size/small`, `priority/high`

**Description**:
Package application in Docker container optimized for Cloud Run deployment.

**Tasks**:
- [ ] Create `docker/Dockerfile` with Python 3.11 slim base image
- [ ] Pin all package versions for reproducible builds
- [ ] Optimize Docker layers for build speed and image size
- [ ] Add container health check endpoint
- [ ] Test container build and execution locally

**Acceptance Criteria**:
- `docker build -t crypto-etl .` completes successfully
- Container runs data extraction without errors
- Final image size under 500MB
- No security vulnerabilities in container scan
- Health check responds correctly

**Estimated Time**: 30 minutes

---

### Issue #11: Developer Workflow Automation
**Title**: Create Makefile and development tools  
**Labels**: `infrastructure`, `phase/quality`, `size/small`, `priority/medium`

**Description**:
Automate common development tasks with Makefile and code quality tools.

**Tasks**:
- [ ] Create `Makefile` with install, test, run-local, build, lint, format targets
- [ ] Configure ruff for fast Python linting
- [ ] Configure black for consistent code formatting
- [ ] Add development dependency management
- [ ] Optional: Set up pre-commit hooks

**Acceptance Criteria**:
- `make install` sets up development environment correctly
- `make test` runs pytest with proper output
- `make run-local` executes end-to-end data pipeline
- `make lint` and `make format` work without errors
- All tools configured with consistent style rules

**Estimated Time**: 30 minutes

---

### Issue #12: Continuous Integration
**Title**: Set up GitHub Actions workflow  
**Labels**: `infrastructure`, `phase/quality`, `size/small`, `priority/medium`

**Description**:
Automate testing and quality checks on every push and pull request.

**Tasks**:
- [ ] Create `.github/workflows/ci.yml` with comprehensive checks
- [ ] Run linting, formatting, and test suite
- [ ] Add Docker build verification
- [ ] Configure workflow triggers (push, pull_request)
- [ ] Optional: Matrix testing across Python versions

**Acceptance Criteria**:
- Workflow triggers correctly on push and PR events
- All quality checks pass in CI environment
- Docker build completes successfully in CI
- Workflow execution time under 5 minutes
- Clear failure reporting for debugging

**Estimated Time**: 15 minutes

---

## Phase 4: SQL & Documentation Issues

### Issue #13: BigQuery SQL Schema and Transformations
**Title**: Create data warehouse SQL scripts  
**Labels**: `enhancement`, `phase/sql-docs`, `size/medium`, `priority/high`

**Description**:
Design and implement BigQuery tables and transformation logic.

**Tasks**:
- [ ] Create `sql/01_dim_asset.sql` for asset dimension table
- [ ] Create `sql/02_fact_prices_raw.sql` for raw price data
- [ ] Create `sql/03_build_fact_prices.sql` for calculated metrics (MA, returns, volatility)
- [ ] Add `sql/99_examples.sql` with sample analytical queries
- [ ] Include comprehensive comments explaining business logic

**Acceptance Criteria**:
- All SQL files validate successfully in BigQuery syntax checker
- Comments clearly explain calculations and business rules
- Parameterized queries use `<PROJECT_ID>`, `<DATASET>` placeholders
- Moving averages and volatility calculations are mathematically correct
- Example queries demonstrate common use cases

**Estimated Time**: 30 minutes

---

### Issue #14: BigQuery Deployment Scripts
**Title**: Create database setup and loading automation  
**Labels**: `infrastructure`, `phase/sql-docs`, `size/small`, `priority/high`

**Description**:
Automate BigQuery dataset, table creation, and data loading processes.

**Tasks**:
- [ ] Create `scripts/bq_bootstrap.sh` for initial dataset and table creation
- [ ] Create `scripts/bq_load_examples.sh` with GCS to BigQuery loading examples
- [ ] Create `scripts/sched_query_instructions.md` for scheduled query setup
- [ ] Add error handling for resources that already exist
- [ ] Include parameter validation and usage examples

**Acceptance Criteria**:
- Scripts use clear parameter placeholders for project/dataset names
- Commands are copy-pasteable with minimal modifications
- Proper error handling when resources already exist
- Scheduled query setup documented with step-by-step instructions
- Scripts include usage examples and troubleshooting tips

**Estimated Time**: 30 minutes

---

### Issue #15: Business Intelligence Documentation
**Title**: Create Looker Studio dashboard guide  
**Labels**: `documentation`, `phase/sql-docs`, `size/small`, `priority/medium`

**Description**:
Document dashboard creation process and provide visualization examples.

**Tasks**:
- [ ] Create comprehensive `/docs/DASHBOARD_GUIDE.md`
- [ ] Document BigQuery connection setup in Looker Studio
- [ ] Provide sample chart configurations (time series, moving averages, daily returns)
- [ ] Include field mapping and calculation examples
- [ ] Add troubleshooting section for common connection issues

**Acceptance Criteria**:
- Step-by-step Looker Studio connection instructions are clear
- Three distinct chart types documented with specific field mappings
- Instructions are detailed enough for non-technical users
- Troubleshooting section covers common authentication and data issues
- Screenshots or mockups illustrate expected results

**Estimated Time**: 30 minutes

---

## Phase 5: Final Polish Issues

### Issue #16: Security and Compliance Documentation
**Title**: Document security best practices  
**Labels**: `documentation`, `phase/polish`, `size/small`, `priority/medium`

**Description**:
Create comprehensive security guidelines for production deployment.

**Tasks**:
- [ ] Create `/docs/SECURITY_NOTES.md` with GCP security best practices
- [ ] Document least privilege IAM roles and service account setup
- [ ] Add secrets management guidelines and best practices
- [ ] Include data privacy and retention considerations
- [ ] Add security monitoring and audit recommendations

**Acceptance Criteria**:
- Least privilege principle clearly documented for all GCP services
- Secret management best practices explained with examples
- Data retention and privacy guidelines align with regulations
- Security monitoring setup documented
- Practical examples provided for implementation

**Estimated Time**: 15 minutes

---

### Issue #17: Build Documentation and Changelog
**Title**: Create implementation log and maintenance docs  
**Labels**: `documentation`, `phase/polish`, `size/small`, `priority/low`

**Description**:
Document implementation decisions and set up change tracking.

**Tasks**:
- [ ] Create `/docs/BUILD_NOTES.md` documenting key implementation decisions
- [ ] Initialize `/docs/CHANGELOG.md` following Keep a Changelog format
- [ ] Create `/docs/DATA_QUALITY.md` with monitoring recommendations
- [ ] Add future enhancement roadmap
- [ ] Document lessons learned and optimization opportunities

**Acceptance Criteria**:
- Build notes explain rationale behind major technical decisions
- Changelog follows standard format with proper versioning
- Data quality document provides actionable monitoring guidelines
- Future roadmap helps guide next development phases
- Documentation supports ongoing maintenance

**Estimated Time**: 15 minutes

---

## Issue Dependencies

### Critical Path:
1. Issue #1 (Scaffolding) → Issue #2 (Config) → Issue #4 (CLI)
2. Issue #5 (API) → Issue #6 (Normalization) → Issue #7 (Files) → Issue #8 (Integration)
3. Issue #10 (Docker) → Issue #11 (Makefile)
4. Issue #13 (SQL) → Issue #14 (Scripts)

### Parallel Work:
- Issues #3, #9, #12, #15, #16, #17 can be done independently
- Phase 3 and Phase 4 can overlap significantly
- Documentation issues can be started early and refined later

### High Priority Issues:
- #1, #2, #4, #5, #6, #7, #8, #10, #13, #14 (core MVP functionality)

### Medium Priority Issues:
- #3, #9, #11, #12, #15 (quality and operational readiness)

### Low Priority Issues:
- #16, #17 (documentation polish, can be deferred if time constrained)

---
*Total Estimated Time: ~8 hours*  
*Critical Issues: 10 (core functionality)*  
*Quality Issues: 7 (testing, infrastructure, docs)*