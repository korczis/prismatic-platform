# CLAUDE.md - Prismatic Claude Integration

## Overview

`prismatic_claude` provides integration with Claude AI assistants, including session context management, AIAD ecosystem coordination, MCP server integration, and analytics for AI-assisted development workflows.

## Purpose

- **Session Context** - Track and persist conversation context across sessions
- **Auto-Session Sync** - Automatic session context synchronization with 30-minute intervals
- **AIAD Integration** - AI-Assisted Development standard implementation
- **MCP Coordination** - Model Context Protocol server management
- **Analytics** - Track AI interaction patterns and effectiveness
- **Hot Reload** - Live AIAD component updates without restart

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticClaude` | Main API |
| `PrismaticClaude.ResourceRegistry` | Dynamic resource loading with ETS storage |
| `PrismaticClaude.ResourceRegistry.Loader` | File system resource scanning and loading |
| `PrismaticClaude.ResourceRegistry.Parser` | Metadata parsing for YAML/JSON/Markdown |
| `PrismaticClaude.SessionSync` | Auto-session context sync daemon |
| `PrismaticClaude.SessionContextGenerator` | Session context markdown generator |
| `PrismaticClaude.SessionContext` | Session state management |
| `PrismaticClaude.SessionContext.AnalyticsEngine` | Interaction analytics |
| `PrismaticClaude.AIAD.Loader` | AIAD component loading |
| `PrismaticClaude.AIAD.HotReload` | Live component updates |
| `PrismaticClaude.MCP.*` | MCP server coordination |
| `PrismaticClaude.Mendel` | Genetic algorithm integration |

## ResourceRegistry - Dynamic Resource Loading (NEW)

Complete dynamic loading system for .claude/.aiad directories with ETS-backed storage and hot-reload capabilities.

### Architecture Overview

The ResourceRegistry provides a unified, high-performance interface to all AIAD and Claude ecosystem resources:
- **Dynamic Discovery**: Boot-time scanning of .aiad/ and .claude/ directories
- **ETS Storage**: O(1) lookup performance with 6 specialized tables
- **Hot Reload**: Live resource updates without application restart
- **Type System**: Strong typing with comprehensive metadata parsing
- **Docker Integration**: Resources packaged into releases for production deployment

### Core Capabilities

| Feature | Description | Performance |
|---------|-------------|-------------|
| **Auto-Discovery** | Scans .aiad/ and .claude/ directories recursively | < 500ms for 1000+ resources |
| **ETS Caching** | In-memory storage with read concurrency | O(1) lookups |
| **Metadata Parsing** | YAML frontmatter, JSON, and Markdown extraction | Robust error handling |
| **Hot Reload** | Update resources without restart | < 100ms rescan |
| **Type Detection** | Automatic resource type identification | 6 resource types |
| **Search** | Content and metadata search with filtering | Fuzzy matching |

### Resource Types

The registry handles 6 core resource types:

| Type | Source | Location | Extensions | Description |
|------|--------|----------|------------|-------------|
| **Agent** | AIAD | `.aiad/agents/` | `.md` | AIAD agents with metadata |
| **Command** | AIAD | `.aiad/commands/` | `.md` | Command definitions and usage |
| **Policy** | AIAD | `.aiad/policies/` | `.md` | Governance and enforcement policies |
| **Workflow** | AIAD | `.aiad/workflows/` | `.md`, `.yaml`, `.yml` | Multi-step automation workflows |
| **Session** | Claude | `.claude/session-context/` | `.md` | Session context files |
| **Metadata** | Both | Various | `.json`, `.yaml`, `.yml` | Configuration and metadata files |

### API Usage

#### Client API

```elixir
# Look up specific resources
{:ok, agent} = ResourceRegistry.lookup(:agent, "archer-supreme")
{:ok, command} = ResourceRegistry.lookup(:command, "orchestrate")

# List resources by type
agents = ResourceRegistry.list(:agent, limit: 10)
commands = ResourceRegistry.list(:command, filter: &match_domain?/1)

# Search across all resources
results = ResourceRegistry.search("orchestration", types: [:agent, :command], limit: 20)
results = ResourceRegistry.search("osint", metadata: %{"domain" => "intelligence"})

# Registry health and statistics
stats = ResourceRegistry.stats()
# => %{agents_count: 530, commands_count: 214, total_resources: 922, status: :healthy}

# Hot reload
:ok = ResourceRegistry.rescan()
{:ok, %{loaded: 922, errors: 0}} = ResourceRegistry.rescan_sync()

# Health check
:ok = ResourceRegistry.health()
```

#### Mix Task Interface

Complete CLI interface for resource management:

```bash
# Show statistics
mix resource_registry stats
mix resource_registry stats --json --verbose

# List resources
mix resource_registry list agent --limit 10
mix resource_registry list command --verbose

# Search resources
mix resource_registry search "orchestration"
mix resource_registry search "osint" --json

# Get specific resource
mix resource_registry get agent "archer-supreme" --verbose
mix resource_registry get command "investigate" --json

# Manual scan trigger
mix resource_registry scan --verbose

# Health check
mix resource_registry health --json
```

### ETS Storage Architecture

Six specialized ETS tables with optimized access patterns:

```elixir
# Table Structure
@agents_table    :prismatic_claude_agents      # Agent definitions
@commands_table  :prismatic_claude_commands    # Command specifications
@policies_table  :prismatic_claude_policies    # Policy documents
@workflows_table :prismatic_claude_workflows   # Workflow definitions
@sessions_table  :prismatic_claude_sessions    # Session contexts
@metadata_table  :prismatic_claude_metadata    # Configuration files

# All tables: [:set, :named_table, :public, read_concurrency: true]
# Key format: {resource_id, resource_entry}
```

### Resource Entry Structure

Each resource follows a standardized entry format:

```elixir
@type resource_entry :: %{
  id: String.t(),                    # Generated from filename
  type: resource_type(),             # :agent | :command | :policy | :workflow | :session | :metadata
  name: String.t(),                  # Human-readable name
  path: String.t(),                  # Absolute file path
  source: :aiad | :claude,           # Source directory
  content: String.t(),               # Full file content
  metadata: map(),                   # File metadata (size, lines, extension)
  parsed_metadata: map(),            # Parsed YAML/JSON frontmatter
  hash: String.t(),                  # SHA256 content hash
  loaded_at: DateTime.t(),           # Load timestamp
  file_modified_at: DateTime.t()     # File modification time
}
```

### Metadata Parsing

Robust parsing for multiple formats:

**YAML Frontmatter (Markdown)**:
```markdown
---
domain: intelligence
version: "1.0.0"
tags: [osint, investigation]
---
# Agent Content
```

**JSON Files**:
```json
{
  "domain": "security",
  "capabilities": ["analysis", "reporting"]
}
```

**YAML Files**:
```yaml
name: workflow-name
steps:
  - action: scan
    params: {target: "*.ex"}
```

### Docker Integration

Resources are now packaged into Docker releases:

```dockerfile
# Multi-stage build includes .claude/.aiad directories
COPY .claude ./.claude
COPY .aiad ./.aiad

# Resources available at runtime in production
```

### Performance Characteristics

| Operation | Performance | Concurrency |
|-----------|-------------|-------------|
| Startup Scan | < 500ms (1000+ files) | Single-threaded |
| Resource Lookup | O(1) - sub-millisecond | Read concurrent |
| Hot Reload | < 100ms incremental | Lock-free ETS |
| Search | O(n) with early termination | Parallel filtering |
| Health Check | < 1ms (ETS table check) | Read concurrent |

### Telemetry Integration

Complete observability with structured events:

```elixir
# Event: [:prismatic_claude, :resource_registry, :scan_complete]
%{
  duration_ms: 234,
  total_loaded: 922,
  total_errors: 0,
  agents_count: 530,
  commands_count: 214,
  policies_count: 45,
  workflows_count: 89,
  sessions_count: 12,
  metadata_count: 32
}
```

### Error Handling

Comprehensive error handling with graceful degradation:

- **File Read Errors**: Individual file failures don't stop scan
- **Parse Errors**: Invalid metadata doesn't prevent resource loading
- **ETS Failures**: Health checks detect and report table issues
- **Directory Missing**: Graceful handling of missing .aiad/.claude directories

---

## Incremental Persistent Cache (Fast Boot)

> 🇨🇿 **Princip**: Startup neparsuje prompt/resource svět od nuly. Naběhne z perzistentního
> snapshotu, obsluhuje lookupy hned, a změny dopočítá asynchronně podle fingerprintů souborů.

### Architektura — tři vrstvy

```
ETS    → hot runtime O(1) lookup (beze změny)
DETS   → persistent local snapshot + fingerprint manifest (rebuildable, přežije restart)
Cachex → volitelně jen pro derived query/search cache (zatím nezapojeno)
```

**Žádný Redis, žádná distribuovaná Mnesia.** DETS je OTP-native (zero new deps), bez schema,
bez `wait_for_tables`, bez CWD pollution. Backend je za behaviourem
`PrismaticClaude.ResourceRegistry.Store` — swappable (DETS dnes; Mnesia/Memento/Cachex později)
přes `config :prismatic_claude, PrismaticClaude.ResourceRegistry, store_adapter: ...`.

### Boot flow

```
init/1:
  1. vytvoř ETS tabulky
  2. otevři DETS snapshot (Store)
  3. načti snapshot → ETS (serve hned)
  4. {:ok, state} — NEBLOKUJE supervisor
  5. async incremental reconcile (Task.Supervisor)

reconcile (incremental):
  stat-only → porovnej fingerprint (size+mtime+parser_v+schema_v)
  unchanged → skip File.read    | changed/new → read+parse+update ETS+DETS
  deleted   → odeber z ETS+DETS  | NIKDY global ETS wipe (jen force_rebuild)
```

**Fingerprint gate** používá `size + mtime + parser_version + schema_version`. `inode`/`ctime`
jsou jen diagnostické — záměrně mimo gate (fresh checkout/container rebuild je mění u všech
souborů a zničil by warm boot). SHA-256 se počítá jen při změně.

### Stavy (`status/0`)

`:cold` (prázdný snapshot) · `:warm` (snapshot načten) · `:warming` (reconcile běží) ·
`:ready` (konzistentní) · `:degraded` (store nedostupný, ETS-only).

### Konfigurace

```elixir
config :prismatic_claude, PrismaticClaude.ResourceRegistry,
  persistent_cache?: true,            # false → legacy plný async scan
  reconcile_on_start?: true,
  snapshot_dir: ".cache/prismatic_claude/resource_registry",
  parser_version: 1,
  schema_version: 1,
  store_adapter: PrismaticClaude.ResourceRegistry.Store.Dets
```

### Diagnostika / Troubleshooting

```elixir
ResourceRegistry.status()         # :cold | :warm | :warming | :ready | :degraded
ResourceRegistry.warm?()          # serve-ready?
ResourceRegistry.stats()          # counts + status + last_reconcile + files_read/parsed
ResourceRegistry.cache_stats()    # store_initialized, snapshot_entries, DETS counts
ResourceRegistry.reconcile()      # async incremental reconcile
ResourceRegistry.reconcile_sync() # synchronní, vrací stats
ResourceRegistry.force_rebuild()  # vyčistí DETS+ETS a postaví znovu (jediný wipe)
```

| Symptom | Příčina | Řešení |
|---------|---------|--------|
| Cache vypadá zastarale | reconcile neproběhl / běží | `reconcile_sync()`; zkontroluj `status()` |
| `:degraded` po bootu | DETS adresář read-only / nedostupný | oprav práva na `snapshot_dir`; jinak běží ETS-only |
| Vše se re-parsuje na warm boot | `parser_version`/`schema_version` bump | očekávané (invalidace); jinak ověř mtime stabilitu |
| Smazaný resource přežívá | reconcile neviděl smazání | spusť `reconcile_sync()` (detekce přes path diff) |
| Force clean rebuild | korupce / ruční reset | `force_rebuild()` nebo smaž `snapshot_dir` |

### Telemetry

```
[:prismatic_claude, :resource_registry, :startup_snapshot_load]   %{entries}
[:prismatic_claude, :resource_registry, :reconcile, :start | :stop | :exception]
[:prismatic_claude, :resource_registry, :file, :changed]          %{size}
```

`reconcile :stop` metrics: `files_seen, files_unchanged, files_changed, files_new,
files_deleted, files_skipped, files_read, files_parsed, errors, duration_ms`.

### Benchmark (400 souborů, Apple M4 Pro)

| Operace | Čas | Paměť |
|---------|-----|-------|
| incremental warm reconcile (no changes) | 0.13 s | 2.5 MB |
| full legacy scan (read+parse all) | 1.98 s | 40 MB |
| **výhra** | **15.7× rychlejší** | **16.4× méně paměti** |

`mix run apps/prismatic_claude/test/benchmarks/resource_registry_incremental_benchmark.exs`

---

## Auto-Session Sync (LEGACY)

Automated session context management that eliminates 2,190+ manual session changes:

### Features

- **Auto-saves** every 30 minutes during active work
- **Detects changes** (file modifications, git commits) and triggers saves
- **Manages symlink** - LATEST_SESSION.md always points to current session
- **Parallel safe** - Lock files prevent collisions between Claude sessions
- **Compresses old** - Sessions >7 days automatically compressed

### Mix Task Usage

```bash
# Start auto-sync daemon
mix session.sync start

# Start with description
mix session.sync start --description "Feature implementation"

# Check status
mix session.sync status

# Force immediate save
mix session.sync save --description "Checkpoint"

# List recent sessions
mix session.sync list --limit 20

# Compress old sessions
mix session.sync compress

# Stop daemon
mix session.sync stop
```

### Programmatic Usage

```elixir
# Start the sync daemon
{:ok, pid} = PrismaticClaude.SessionSync.start_link()

# Force an immediate save
{:ok, file_path} = PrismaticClaude.SessionSync.force_save("checkpoint")

# Record file changes (for custom integrations)
:ok = PrismaticClaude.SessionSync.record_file_change("lib/my_module.ex")

# Record git commits
:ok = PrismaticClaude.SessionSync.record_git_commit("abc123")

# Check status
status = PrismaticClaude.SessionSync.status()

# List recent sessions
{:ok, sessions} = PrismaticClaude.SessionSync.list_sessions(limit: 10)

# Stop gracefully (performs final save)
:ok = PrismaticClaude.SessionSync.stop()
```

### Session File Format

Generated files follow the pattern: `YYYY-MM-DD-{description}-session.md`

Contents include:
- Session metadata (ID, timestamps, previous session link)
- Executive summary with activity metrics
- Current objectives (auto-detected)
- Modified files list (grouped by directory for large changesets)
- Git activity (commits with messages)
- Platform status (compilation, quality score)
- Key actions (inferred from changes)
- Next steps (auto-generated recommendations)

### File Locations

- Sessions: `.claude/session-context/YYYY-MM-DD-{description}-session.md`
- Latest: `.claude/session-context/LATEST_SESSION.md` (symlink)
- Lock: `.claude/session-context/.session.lock`
- PID: `.claude/session-context/.session.pid`

## Legacy Usage

```elixir
# Load session context
{:ok, context} = PrismaticClaude.load_session_context()

# Save session
:ok = PrismaticClaude.save_session_context(context, "session-description")

# Get analytics
analytics = PrismaticClaude.SessionContext.AnalyticsEngine.get_metrics()

# Hot reload AIAD components
:ok = PrismaticClaude.AIAD.HotReload.reload_all()
```

## AIAD Integration

The module provides full AIAD standard compliance:
- **Agents** - Load and manage 333+ agents
- **Commands** - 160+ slash commands
- **Workflows** - 101 automation workflows
- **Pipelines** - Multi-step processing

## Dependencies

- `prismatic_core` - Core utilities
- `prismatic_agents` - Agent runtime
- `jason` - JSON encoding
- `phoenix_pubsub` - Event broadcasting

## Testing

```bash
cd apps/prismatic_claude
mix test
```

## Configuration

```elixir
config :prismatic_claude,
  session_dir: ".claude/session-context",
  auto_save_interval: 1800,
  aiad_path: ".aiad",
  # SessionSync configuration
  session_sync: [
    interval_ms: 1_800_000,        # 30 minutes auto-save interval
    session_dir: ".claude/session-context",
    compress_after_days: 7,        # Compress sessions older than 7 days
    enable_git_monitoring: true    # Monitor git for new commits
  ]
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
