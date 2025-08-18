# Decisions Log & Unknowns

## Critical Unknowns (Need Research/Validation)

### CoinGecko API Specifics
- **Unknown**: Exact endpoint URLs for historical candle data
- **Unknown**: Free tier rate limits (requests per minute/hour)
- **Unknown**: Response payload structure and field names
- **Action**: Research CoinGecko API docs during implementation

### GCP Environment Details  
- **Unknown**: Target GCP project ID and region preferences
- **Unknown**: BigQuery pricing impact for expected data volumes
- **Unknown**: Looker Studio connector requirements and limitations
- **Action**: Document placeholder values, provide estimation scripts

### Docker Runtime Environment
- **Unknown**: Target Cloud Run job memory/CPU requirements
- **Unknown**: Container registry preferences (Artifact Registry vs other)
- **Action**: Provide resource estimation and deployment options

## Key Decisions Required

### Data Retention & Storage
- **Decision Needed**: How long to retain raw vs aggregated data
- **Options**: 90d/1yr/indefinite for different data tiers
- **Impact**: BigQuery storage costs and query performance
- **Recommendation**: 1yr raw, indefinite aggregated

### Error Handling Strategy
- **Decision Needed**: Behavior on API failures vs partial data
- **Options**: Fail-fast vs continue with warnings
- **Impact**: Data completeness vs pipeline reliability  
- **Recommendation**: Continue with warnings, alert on >10% failures

### Deployment Approach
- **Decision Needed**: Cloud Run Job vs Cloud Functions vs Compute Engine
- **Options**: 
  - Cloud Run Job: Better for batch processing, Docker native
  - Cloud Functions: Simpler but limited runtime
  - Compute Engine: More control but more management
- **Recommendation**: Cloud Run Job (aligns with Docker requirement)

### Monitoring & Alerting
- **Decision Needed**: Monitoring stack and alert thresholds
- **Options**: Cloud Monitoring vs external (DataDog, etc.)
- **Impact**: Operational visibility and incident response
- **Recommendation**: Cloud Monitoring for cost efficiency

## Assumptions Made (Validate During Implementation)

### Technical Assumptions
- Python 3.11 runtime available in target environment
- Docker build/run capability available
- Network access to CoinGecko API from Cloud Run
- BigQuery API enabled and accessible
- Looker Studio free tier sufficient for MVP dashboards

### Business Assumptions
- BTC and ETH sufficient for MVP demonstration
- Daily data refresh frequency acceptable (not real-time)
- CSV format adequate for normalized data interchange
- Standard SQL transformations sufficient (no UDFs needed)

### Operational Assumptions
- Manual deployment acceptable for MVP
- Basic logging sufficient (no structured logging required initially)
- No PII/sensitive data handling required
- Standard GCP security practices sufficient

## Implementation Decisions Made

### Configuration Management
- **Chosen**: .env + config.yml approach
- **Alternative**: All env vars or all config files
- **Rationale**: Hybrid provides security (secrets in .env) and structure (config.yml)

### Testing Strategy  
- **Chosen**: pytest with fixtures for API responses
- **Alternative**: Mock-heavy vs fixture-heavy testing
- **Rationale**: Fixtures provide realistic data for parsing/transform logic

### Code Organization
- **Chosen**: Single app/main.py with class-based design
- **Alternative**: Multiple modules/packages
- **Rationale**: Simplicity for 1-day MVP, can refactor later

### Data Format Standards
- **Chosen**: ISO timestamps, numeric precision to 8 decimals
- **Alternative**: Unix timestamps, varying precision
- **Rationale**: BigQuery compatibility and financial data standards

## Deferred Decisions (Future Phases)

### Advanced Features
- Real-time streaming capabilities
- Multi-exchange data aggregation  
- Advanced analytics (technical indicators)
- Data lineage tracking
- Great Expectations integration

### Infrastructure
- Terraform vs other IaC tools
- Multi-environment setup (dev/staging/prod)
- CI/CD deployment automation
- Disaster recovery planning

---
*Last Updated: 2025-08-10*
*Review Before: Implementation Phase*