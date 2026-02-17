# Prismatic Platform Context

## Platform Statistics
- **Apps**: 44 umbrella applications
- **Agents**: 233 (203 AIAD + 30 Claude-native)
- **Commands**: 70 slash commands
- **LOC**: ~1.46M lines
- **Files**: 6,159 Elixir files
- **Tests**: 121 cross-domain tests

## Quality State
- **Score**: 98/100
- **Warnings**: 2 (99.3% reduction from 306)
- **Tests**: All passing

## Architecture

### Storage Layer
```
prismatic_storage_core/    # Traits, protocols
prismatic_storage_ets/     # In-memory cache
prismatic_storage_ecto/    # PostgreSQL
prismatic_storage_meilisearch/  # Full-text search
prismatic_storage_kuzudb/  # Graph database
```

### Application Layer
```
prismatic/          # Main coordination
prismatic_web/      # Phoenix LiveView
prismatic_agents/   # AI agent runtime
prismatic_claude/   # Claude integration
```

## Key Patterns

### Unified Storage API
```elixir
PrismaticStorage.put(:cache, key, value)
PrismaticStorage.put(:database, key, value)
PrismaticStorage.migrate(:old, :new, {:all})
```

### Event Processing
```elixir
# Broadway pipeline
Broadway.start_link(MyPipeline,
  name: __MODULE__,
  producer: [module: {Producer, []}],
  processors: [default: [concurrency: 10]]
)
```

## Recent Achievements
- ARCHER SUPREME CASCADE: 306→2 warnings
- Cross-domain testing: 121 tests
- Orchestrator system: 23,376 LOC
- MCP integration: 27 production tools

## Active Development
- Orchestrator system enhancement
- Pattern streaming propagation
- Workflow automation
- Quality gate optimization

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
