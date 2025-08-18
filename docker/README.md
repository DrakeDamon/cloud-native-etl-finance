# Agent B: Docker Containerization

## 🎯 Scope & Responsibilities

**AGENT B OWNS THIS DIRECTORY** - Focus on container optimization and Cloud Run compatibility.

### Primary Tasks:
1. **Dockerfile Optimization**
   - Multi-stage build for minimal image size
   - Python 3.11 slim base image
   - Efficient layer caching
   - Security hardening (non-root user)

2. **Cloud Run Compatibility**
   - Container port configuration
   - Health check endpoint
   - Resource limits and requests
   - Environment variable handling

3. **Production Readiness**
   - Pinned package versions
   - Security scanning compliance
   - Minimal attack surface
   - Fast startup time

### Do NOT Modify:
- Python application code (Agent A scope)
- SQL files (Agent C scope)
- Testing code (Agent G scope)
- Documentation (Agent E scope)

### Key Files:
- `Dockerfile` - Container definition and build instructions

### Integration Points:
- **App Code**: Copy from `app/` directory
- **Dependencies**: Use `requirements.txt` from root
- **Config**: Support `.env` file mounting
- **Data**: Volume mounts for local development

### Success Criteria:
- [ ] `docker build -t crypto-etl .` completes successfully
- [ ] Final image size under 500MB
- [ ] Container runs `python app/main.py` without errors
- [ ] Non-root user for security
- [ ] Health check responds correctly
- [ ] No security vulnerabilities in base image
- [ ] Fast build times with proper layer caching

### Docker Best Practices:
- Use `.dockerignore` to exclude unnecessary files
- Multi-stage builds for development vs production
- Cache package installations separately from app code
- Set appropriate USER directive
- Use COPY instead of ADD where possible
- Pin base image versions with SHA digests

### Cloud Run Requirements:
- Listen on port defined by `$PORT` environment variable
- Handle SIGTERM gracefully
- Start up quickly (under 30 seconds)
- Support horizontal scaling

**Ready for Agent B implementation!**