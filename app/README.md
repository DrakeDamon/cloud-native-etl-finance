# Agent A: Python Extractor

## 🎯 Scope & Responsibilities

**AGENT A OWNS THIS DIRECTORY** - Focus on Python extraction and processing logic only.

### Primary Tasks:
1. **CoinGecko API Integration**
   - HTTP client with rate limiting and retry logic
   - Error handling for API failures
   - Response parsing and validation

2. **Data Normalization** 
   - JSON to structured CSV transformation
   - Timestamp standardization (ISO format)
   - Asset name mapping and validation

3. **File Management**
   - Local directory structure (`data/raw/`, `data/normalized/`)
   - GCS upload interface (stub implementation only)
   - File naming conventions and organization

4. **Configuration & CLI**
   - `.env` and `config.yml` loading
   - Command-line argument parsing
   - Logging and progress reporting

### Do NOT Modify:
- Docker files (Agent B scope)
- SQL files (Agent C scope)  
- Scripts directory (Agent D scope)
- Tests (Agent G scope)
- Documentation (Agent E scope)
- CI workflow (Agent H scope)

### Key Files:
- `main.py` - Main application entry point
- `config.yml` - Application configuration
- `__init__.py` - Package initialization

### Integration Points:
- **Config**: Use `config.yml` + `.env` for all settings
- **Output**: Write to `data/raw/` and `data/normalized/` directories
- **Logging**: Structured logs for debugging and monitoring
- **GCS**: Implement upload interface but keep as stub (no actual uploads)

### Success Criteria:
- [ ] `python app/main.py --help` shows usage
- [ ] `python app/main.py --assets BTC,ETH` fetches data successfully
- [ ] Raw JSON files created in `data/raw/coingecko/<asset>/`
- [ ] Normalized CSV files created in `data/normalized/coingecko/<asset>/`
- [ ] Error handling prevents crashes on API failures
- [ ] Configuration loading works for both `.env` and `config.yml`
- [ ] Logging provides clear processing status and metrics

### Implementation Notes:
- Pin exact package versions in requirements.txt
- Use type hints where appropriate
- Follow PEP 8 style guidelines
- Keep functions focused and testable
- Avoid hardcoded values - use configuration

**Ready for Agent A implementation!**