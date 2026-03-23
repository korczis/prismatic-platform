# Platform Navigation Skill

Quick reference for navigating the Prismatic Platform codebase.

## Project Root Structure

```
prismatic-platform/
├── apps/                    # 141 umbrella applications
├── config/                  # Shared configuration
├── priv/                    # Static assets and data
├── sites/promo/             # Zola promotional website
├── scripts/                 # Shell scripts and utilities
├── docs/                    # Documentation
├── .claude/                 # Claude Code configuration
│   ├── commands/            # Slash commands (192)
│   ├── skills/              # Skills (this directory)
│   ├── agents/              # Agent definitions
│   ├── session-context/     # Session state
│   ├── quality-dna/         # Quality tracking
│   └── workflows/           # Workflow definitions
├── .aiad/                   # AIAD standard definitions
│   ├── agents/              # Agent specs (434)
│   ├── commands/            # Command specs (213)
│   ├── policies/            # Enforcement policies
│   ├── doctrine/            # Core doctrines
│   └── guides/              # Integration guides
├── .githooks/               # Git hooks (pre-commit, etc.)
├── CLAUDE.md                # Main platform instructions
├── AGENTS.md                # Agent overview
└── mix.exs                  # Root umbrella mix project
```

## Key Applications

| App | Purpose | Port |
|-----|---------|------|
| prismatic_web | LiveView dashboards | 4000 |
| prismatic_api | Auto-introspecting REST API | 4004 |
| prismatic | Main coordination, mix tasks | - |
| prismatic_storage_core | Storage traits and protocols | - |
| prismatic_storage_ets | ETS storage adapter | - |
| prismatic_storage_ecto | Ecto/PostgreSQL adapter | - |
| prismatic_agents | 370 agents runtime | - |
| prismatic_perimeter | EASM security ratings | - |
| prismatic_osint_core | OSINT core traits | - |
| prismatic_osint_czech | Czech registry adapters | - |
| prismatic_osint_global | Global OSINT adapters | - |
| prismatic_claude | Claude integration, session lifecycle | - |
| prismatic_supervisor | Compositional supervision | - |
| prismatic_safety | Quality floor guardian | - |

## Fast File Finding

```bash
# Git trees (fastest - ~80ms)
./scripts/git-trees.sh find "pattern"
./scripts/git-trees.sh apps

# Mix tasks
mix git_trees find "pattern"
mix git_trees apps
```

## Key Configuration Files

- `config/config.exs` - Shared config
- `config/dev.exs` - Development config
- `config/prod.exs` - Production config
- `config/runtime.exs` - Runtime config (env vars)

## Database

- PostgreSQL as primary database
- ETS for in-memory caching
- Redis for session/pub-sub
- Meilisearch for full-text search
- KuzuDB for graph queries

## Deployment

- CI/CD: GitLab CI
- Hosting: Fly.io
- Staging: prismatic-staging.fly.dev
- Production: prismatic-prod.fly.dev
