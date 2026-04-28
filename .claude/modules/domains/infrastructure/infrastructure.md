# Modul Infrastruktura (Infrastructure Module)

## 🇨🇿 Manažerské shrnutí

Modul **Infrastructure** popisuje provozní páteř platformy Prismatic — architekturu umbrella aplikace, deployment pipeline, CI/CD, observability a storage backendy. Načítá se při všech infrastrukturních úkolech: nasazení do produkce, debugování supervision tree, ladění výkonu storage vrstvy, integrace nových umbrella aplikací nebo úprava CI/CD gates.

Platforma je postavena jako Elixir/OTP umbrella s **142 aplikacemi** v adresáři `apps/`. Hlavní web server běží na portu 4000 (Phoenix LiveView), REST API gateway na portu 4004 (`PrismaticAPI` s automatickou OpenAPI introspection). Storage architektura je vícevrstvá: **PostgreSQL/Ecto** jako primární persistence, **ETS** pro vysokovýkonný in-memory cache, **Meilisearch** pro full-text search, **KuzuDB** jako graphová databáze pro relace mezi entitami a **Horde** pro distribuovaný registry v produkci. OTP supervision je orchestrována přes `PrismaticSupervisor`, který koordinuje boot order napříč všemi umbrella aplikacemi.

Deployment cílí na **Fly.io** a řídí se třífázovou production-validation-doctrine: Phase 1 (`just pre-deploy-validate`) spouští quality gates a doktrinální kontrolu, Phase 2 (`just deploy-production`) provádí samotný release, Phase 3 (`just post-deploy-validate`) ověří health, smoke testy a performance. Pro nouzové situace existuje `just production-recover` pro rollback. CI/CD běží přes **GitLab CI** s povinnými quality gates a **GitHub Actions** pro promo site. Pre-commit hooky vynucují všech 15 doctrine pillars přes `just validate-doctrine`.

Observabilita: **OTEL telemetry** je povinná napříč všemi GenServers (pilíř OTEL doktríny), health endpointy běží na `/api/health`, **LiveDashboard** na `/dashboard`. Návaznost: spolupracuje s [Security](../security/security.md) (deployment hardening), [Quality](../quality.md) (gates) a [Evolution](../evolution/evolution.md) (auto-healing baseline).

## Original English content

## Architecture
- 142 umbrella apps under `apps/`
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
