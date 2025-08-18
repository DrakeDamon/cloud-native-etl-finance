# Changelog

All notable changes to the Cloud-Native ETL Finance Pipeline will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Initial project setup with documentation framework
- Project overview, architecture plan, and GitHub issues
- Task breakdown and implementation roadmap

### Changed

### Deprecated

### Removed

### Fixed

### Security

---

## [0.1.0] - 2025-08-10

### Added
- Project initialization and planning phase
- `/docs/PROJECT_OVERVIEW.md` with scope, stack, milestones, and risks
- `/docs/PLAN.md` with detailed 1-day implementation breakdown  
- `/docs/DECISIONS_LOG.md` documenting key unknowns and assumptions
- `/docs/GITHUB_ISSUES.md` with 17 prioritized development tasks
- Empty project structure with `app/` and `docker/` directories

### Project Scope Defined
- **Data Source**: CoinGecko API for BTC and ETH cryptocurrency data
- **Pipeline**: Python extraction → GCS storage → BigQuery analytics → Looker Studio
- **Constraints**: Local development only, cloud deployment via documentation
- **Timeline**: 8-hour MVP implementation target
- **Architecture**: Containerized ETL with SQL-based transformations

---

## Template for Future Releases

### [X.Y.Z] - YYYY-MM-DD

### Added
- New features and capabilities

### Changed  
- Changes to existing functionality

### Deprecated
- Features that will be removed in future versions

### Removed
- Features removed in this version

### Fixed
- Bug fixes and corrections

### Security
- Security improvements and vulnerability fixes

---

## Release Notes Guidelines

### Version Numbers
- **Major (X.0.0)**: Breaking changes, major architecture updates
- **Minor (0.X.0)**: New features, significant enhancements, non-breaking changes  
- **Patch (0.0.X)**: Bug fixes, documentation updates, small improvements

### Categories
- **Added**: New features, endpoints, functionality
- **Changed**: Modifications to existing features
- **Deprecated**: Features being phased out (still functional)
- **Removed**: Features completely removed
- **Fixed**: Bug fixes and error corrections
- **Security**: Security patches and improvements

### Entry Format
- Start with verb in past tense (Added, Fixed, Changed, etc.)
- Be specific about what changed
- Include issue/PR references where applicable: `(#123)`
- Group related changes together
- Most important changes first within each category

### Examples
```markdown
### Added
- CoinGecko API integration with rate limiting and retry logic (#5)
- Data normalization engine converting JSON to CSV format (#6) 
- Docker containerization for Cloud Run deployment (#10)
- BigQuery SQL scripts for dimensional data model (#13)

### Fixed
- Timestamp parsing errors for non-UTC timezone data (#23)
- Memory leak in large dataset processing (#24)
- Configuration validation for required environment variables (#25)

### Changed
- Improved error handling with structured logging (#15)
- Updated Docker base image to Python 3.11 slim (#18)
- Refactored API client to use connection pooling (#19)
```

---

*Changelog maintained since: 2025-08-10*  
*Last updated: 2025-08-10*