# Infrastructure Module

## Architecture
- 141 umbrella apps under `apps/`
- Phoenix web server on port 4000
- PrismaticAPI REST gateway on port 4004
- PostgreSQL + ETS + Meilisearch + KuzuDB storage backends
- OTP supervision trees with PrismaticSupervisor orchestration

## Deployment (Fly.io)
```bash
just pre-deploy-validate         # Phase 1: Quality gates + doctrine
just deploy-validate staging     # Deploy + validate (staging)
just deploy-production           # Deploy + validate (production)
just post-deploy-validate prod   # Phase 3: Health checks
just smoke-test production       # Quick 4-endpoint smoke test
just production-status           # Current health
just production-recover          # Emergency recovery to previous release
```

## CI/CD
- Pre-commit hooks enforce all 15 doctrine pillars
- GitLab CI pipeline with quality gates
- GitHub Actions for promo site deployment
- `just validate-doctrine` in CI

## Storage Architecture
- **ETS**: High-performance in-memory cache (dev/test)
- **PostgreSQL/Ecto**: Primary persistence
- **Meilisearch**: Full-text search
- **KuzuDB**: Graph database for relationships
- **Horde**: Distributed registry (production)

## Monitoring
- OTEL telemetry enforcement across all GenServers
- Health check endpoints at `/api/health`
- LiveDashboard at `/dashboard`
