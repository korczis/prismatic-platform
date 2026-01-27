# Sparkline Umbrella App

## Phase 1: Migration Scaffolding (Current)

This is a temporary scaffold for the Sparkline Phoenix app migration from `/sparkline` into the umbrella structure.

**Current Status**: Scaffolding only - no actual code has been moved yet.

## Migration Approach

### Phase 1: Move As-Is (Planned)
- Move entire `/sparkline` directory contents to `apps/sparkline/` using `git mv`
- Keep as single monolithic Phoenix app (no splitting)
- Update all references from `path: "../../sparkline"` to `in_umbrella: true`
- Ensure compilation works from umbrella root

### Phase 2: Future Refactoring (Not in MVP)
- Consider splitting into multiple apps if needed
- Extract shared components to separate umbrella apps
- Improve module boundaries and dependencies

## Known Couplings & Dependencies

### Core Infrastructure
- **Repo**: Uses own Sparkline.Repo (PostgreSQL)
- **Endpoint**: SparklineWeb.Endpoint on port 4000
- **PubSub**: Uses own Sparkline.PubSub
- **Registry**: May share with main platform

### Background Jobs
- **Oban**: Own job queue configuration
- Workers in `lib/sparkline/workers/`

### Environment Variables
- `PRISMATIC_MODE`: Determines runtime behavior
- Database configs: `DATABASE_URL`
- API keys for various services

### Shared Resources with Main Platform
- May access Prismatic.* modules for some functionality
- Shares authentication/authorization infrastructure
- Common OSINT sources and agents

## Directory Structure (After Migration)

```
apps/sparkline/
├── lib/
│   ├── sparkline/          # Business logic
│   └── sparkline_web/      # Phoenix web layer
├── priv/
│   ├── repo/              # Migrations and seeds
│   └── static/            # Static assets
├── assets/                # Frontend assets
├── config/                # App-specific configs
└── test/                  # Tests
```

## Migration Commands

Phase 1 migration will use:
```bash
# From umbrella root
git mv sparkline/lib apps/sparkline/
git mv sparkline/priv apps/sparkline/
git mv sparkline/assets apps/sparkline/
git mv sparkline/config apps/sparkline/
git mv sparkline/test apps/sparkline/

# Update mix.exs paths and dependencies
# Test compilation
mix deps.get
mix compile
```

## Notes

- This is Phase 1 scaffolding only
- No code splitting or refactoring in Phase 1
- Focus is on getting it working within umbrella with minimal changes
- All optimizations and refactoring deferred to Phase 2