
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/dd-seed`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /dd-seed - Command Specification

**Command**: `/dd-seed` **Agent**: `czech-entity-seed-commander` **Category**: due-diligence
**Priority**: high **Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with
absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

## Description

Bulk Czech entity seeding command for populating the Due Diligence pipeline and PowerGraph knowledge graph with ~50,000 strategically relevant Czech entities across 10 entity groups.

## Command Specification

```command-spec yaml
command-spec:
  id: "dd-seed"
  name: "/dd-seed"
  version: "1.0.0"
  agent: "czech-entity-seed-commander"
  invocation:
    prefix: "/"
    argument_hint: "<subcommand> [OPTIONS]"
    model: "claude-opus-4-6"
    tools: [Read, Write, Edit, Bash, Grep, Glob]
  parameters:
    - name: "subcommand"
      position: 1
      required: true
      type: "string"
      description: "Subcommand: all, sanctions, forbes, parliament, senate, local_gov, pep, top_firms, ares_sweep, isir, court_parties, status"
    - name: "options"
      position: 2
      required: false
      type: "string"
      description: "Command options (--dry-run, --limit N, --resume, etc.)"
  metadata:
    category: "due-diligence"
    priority: "high"
    source: ".aiad/commands/dd-seed.cmd.md"
    aiad_version: "1.0.0"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Agent Association

This command invokes the **czech-entity-seed-commander** agent (L3 Strategic Command), which provides:
- Bulk entity orchestration across 10 entity groups
- Checkpoint-resumable processing with crash recovery
- Parallel group execution with dependency-aware scheduling
- Cross-source deduplication (ICO exact match + fuzzy name matching)
- Sanctions screening against EU, OFAC, UN, and OpenSanctions lists
- PowerGraph node and edge population
- PageRank influence scoring across the entity network

## Subcommands

### `/dd-seed all [OPTIONS]`

Run the complete entity seeding pipeline across all 10 groups with dependency-aware scheduling.

**Execution Flow**:

```
Wave 1 (parallel): sanctions, forbes, parliament, senate, local_gov,
                    top_firms, ares_sweep, isir, court_parties
    |
    v
Wave 2 (after parliament + senate + local_gov): pep
    |
    v
Wave 3 (after all groups): PageRank computation, final deduplication
```

**Mix Task**: `mix dd.seed.all`

### `/dd-seed <group> [OPTIONS]`

Run a single entity group. Valid group names:

| Group | Description | Estimated Count | Mix Task |
|-------|-------------|----------------|----------|
| `sanctions` | EU/OFAC/UN sanctioned entities with Czech nexus | ~500 | `mix dd.seed.sanctions` |
| `forbes` | Forbes Czech rich list individuals and companies | ~200 | `mix dd.seed.forbes` |
| `parliament` | Czech Parliament members (Poslanecka snemovna) | ~200 | `mix dd.seed.parliament` |
| `senate` | Czech Senate members | ~81 | `mix dd.seed.senate` |
| `local_gov` | Mayors, governors, regional council heads | ~7,000 | `mix dd.seed.local_gov` |
| `pep` | Politically exposed persons (aggregated) | ~10,000 | `mix dd.seed.pep` |
| `top_firms` | Top Czech companies by revenue/employees | ~5,000 | `mix dd.seed.top_firms` |
| `ares_sweep` | Broad ARES entity sweep (active companies) | ~20,000 | `mix dd.seed.ares_sweep` |
| `isir` | Entities in insolvency proceedings | ~5,000 | `mix dd.seed.isir` |
| `court_parties` | Parties to significant court cases | ~3,000 | `mix dd.seed.court_parties` |

### `/dd-seed status [OPTIONS]`

Display current seeding progress, checkpoint state, and entity counts.

**Mix Task**: `mix dd.seed.status`

## Options

| Option | Short | Type | Default | Description |
|--------|-------|------|---------|-------------|
| `--dry-run` | `-d` | flag | false | Show what would be processed without writing any data |
| `--limit N` | `-l` | integer | unlimited | Process at most N entities per group |
| `--skip-osint` | | flag | false | Skip OSINT enrichment step (faster, local data only) |
| `--skip-sanctions` | | flag | false | Skip sanctions screening step |
| `--resume` | `-r` | flag | false | Resume from last checkpoint instead of starting fresh |
| `--concurrency N` | `-c` | integer | 4 | Number of concurrent group processors (for `all`) or entity processors (for individual groups) |
| `--skip-pagerank` | | flag | false | Skip PageRank computation after seeding completes |
| `--groups LIST` | `-g` | string | all | Comma-separated list of groups to run (with `all` subcommand only) |
| `--group NAME` | | string | all | Filter status display to a specific group (with `status` subcommand only) |
| `--json` | | flag | false | Output status as JSON (with `status` subcommand only) |
| `--clear` | | flag | false | Clear checkpoint state (with `status` subcommand only) |

## Command Workflow

```
USER INPUT (/dd-seed <subcommand> [OPTIONS])
    |
    v
PHASE 1: OPTION PARSING AND VALIDATION
    |-- Parse subcommand (all, <group>, status)
    |-- Validate group name against known groups
    |-- Parse and validate all options
    |-- Check for conflicting options
    v
PHASE 2: PRE-FLIGHT CHECKS
    |-- Verify source adapter connectivity (unless --dry-run)
    |-- Verify PowerGraph is initialized and writable
    |-- Verify checkpoint directory exists and is writable
    |-- Load existing checkpoint state (if --resume)
    |-- Display pre-flight summary
    v
PHASE 3: EXECUTION
    |-- For 'all': Schedule groups in dependency order with concurrency limit
    |-- For '<group>': Process single group directly
    |-- For 'status': Read checkpoint state and display
    |-- Each entity goes through: extract -> normalize -> dedup -> enrich -> screen -> insert
    |-- Checkpoint saved every 500 entities or 5 minutes
    v
PHASE 4: POST-PROCESSING
    |-- Run final cross-group deduplication pass (unless --dry-run)
    |-- Compute PageRank influence scores (unless --skip-pagerank or --dry-run)
    |-- Generate comprehensive seeding report
    v
PHASE 5: REPORTING
    |-- Display final statistics (entities, nodes, edges, duplicates, failures)
    |-- Display top-10 entities by influence score
    |-- Save report to priv/dd_seed/manifests/
    |-- Display elapsed time and throughput metrics
```

## Usage Examples

### Example 1: Full Initial Seeding

```bash
/dd-seed all

# Equivalent mix task:
mix dd.seed.all

# Output:
DD ENTITY SEED - FULL RUN
==========================
Pre-flight checks: PASSED
Groups scheduled: 10 (Wave 1: 9 parallel, Wave 2: 1 dependent)
Concurrency: 4

[14:00:01] Starting Wave 1...
[14:00:01] [sanctions]     Starting extraction (OpenSanctions)...
[14:00:01] [forbes]        Starting extraction (ForbesCz)...
[14:00:01] [parliament]    Starting extraction (PSP.cz)...
[14:00:01] [senate]        Starting extraction (Senat.cz)...
[14:02:15] [senate]        COMPLETE: 81 entities (81 ok, 0 failed, 0 dupes)
[14:02:30] [parliament]    COMPLETE: 200 entities (200 ok, 0 failed, 0 dupes)
[14:02:30] [local_gov]     Starting extraction (MV CR)...
[14:03:45] [sanctions]     COMPLETE: 487 entities (485 ok, 2 failed, 14 dupes)
[14:03:45] [top_firms]     Starting extraction (HlidacStatu)...
[14:04:10] [forbes]        COMPLETE: 198 entities (198 ok, 0 failed, 3 dupes)
[14:04:10] [ares_sweep]    Starting extraction (ARES API)...
...
[14:45:00] [ares_sweep]    COMPLETE: 20,000 entities (19,847 ok, 153 failed, 1,203 dupes)
[14:45:01] Starting Wave 2 (pep depends on parliament + senate + local_gov)...
[14:45:01] [pep]           Starting aggregation...
[14:55:00] [pep]           COMPLETE: 10,000 entities (9,892 ok, 108 failed, 2,341 dupes)
[14:55:01] Starting Wave 3 (PageRank computation)...
[14:57:30] PageRank COMPLETE: 48,231 nodes scored

SEED REPORT
===========
Total entities processed: 51,099
  Succeeded: 49,831
  Failed: 468
  Duplicates removed: 4,189
PowerGraph nodes: 48,231
PowerGraph edges: 112,847
PageRank computed: YES
Top entity by influence: Andrej Babis (0.0847)
Duration: 57m 30s
Throughput: 14.8 entities/second
```

### Example 2: Quick Test Run

```bash
/dd-seed all --limit 10 --skip-osint --dry-run

# Equivalent mix task:
mix dd.seed.all --limit 10 --skip-osint --dry-run

# Output:
DD ENTITY SEED - DRY RUN (no data written)
============================================
Limit: 10 entities per group
OSINT enrichment: SKIPPED
Sanctions screening: ACTIVE

[sanctions]     Would process 10 of ~500 entities
[forbes]        Would process 10 of ~200 entities
[parliament]    Would process 10 of ~200 entities
[senate]        Would process 10 of ~81 entities
[local_gov]     Would process 10 of ~7,000 entities
[pep]           Would process 10 of ~10,000 entities
[top_firms]     Would process 10 of ~5,000 entities
[ares_sweep]    Would process 10 of ~20,000 entities
[isir]          Would process 10 of ~5,000 entities
[court_parties] Would process 10 of ~3,000 entities

Total: 100 entities would be processed (dry run, nothing written)
```

### Example 3: Single Group with Resume

```bash
/dd-seed ares_sweep --resume --concurrency 2

# Equivalent mix task:
mix dd.seed.ares_sweep --resume --concurrency 2

# Output:
DD ENTITY SEED - ares_sweep (RESUME)
======================================
Checkpoint found: 12,847 / ~20,000 (64.2%)
Resuming from offset 12,847...
Concurrency: 2 entity processors

[15:00:01] Resuming ares_sweep from entity #12,848...
[15:00:01] Processing batch 129/200 (100 entities)...
...
[15:22:45] COMPLETE: 20,000 entities (19,847 ok, 153 failed, 1,203 dupes)

Duration (this run): 22m 45s
Duration (total): 67m 12s
```

### Example 4: Check Seeding Status

```bash
/dd-seed status

# Equivalent mix task:
mix dd.seed.status

# Output:
DD ENTITY SEED STATUS
=====================

Group           Status       Processed  Succeeded  Failed  Duplicates  Last Updated
--------------- ------------ ---------- --------- ------- ----------- ----------------
sanctions       completed         487       485        2          14  2026-02-18 14:32
forbes          completed         198       198        0           3  2026-02-18 14:35
parliament      completed         200       200        0           0  2026-02-18 14:28
senate          completed          81        81        0           0  2026-02-18 14:27
local_gov       in_progress     4,231     4,198       33         187  2026-02-18 15:01
pep             pending             0         0        0           0  --
top_firms       completed       5,000     4,987       13         342  2026-02-18 14:55
ares_sweep      in_progress    12,847    12,801       46       1,203  2026-02-18 15:02
isir            completed       4,892     4,890        2          67  2026-02-18 14:50
court_parties   completed       2,941     2,937        4         156  2026-02-18 14:48

TOTAL: 30,877 / ~51,000 (60.5%)
PowerGraph nodes: 28,904 | Edges: 67,231
PageRank: pending (runs after all groups complete)
```

### Example 5: Status as JSON (for CI/monitoring)

```bash
/dd-seed status --json

# Equivalent mix task:
mix dd.seed.status --json

# Output:
{
  "total_processed": 30877,
  "total_estimated": 51000,
  "completion_pct": 60.5,
  "powergraph_nodes": 28904,
  "powergraph_edges": 67231,
  "pagerank_status": "pending",
  "groups": {
    "sanctions": {"status": "completed", "processed": 487, "succeeded": 485, "failed": 2, "duplicates": 14},
    "forbes": {"status": "completed", "processed": 198, "succeeded": 198, "failed": 0, "duplicates": 3},
    "parliament": {"status": "completed", "processed": 200, "succeeded": 200, "failed": 0, "duplicates": 0},
    "senate": {"status": "completed", "processed": 81, "succeeded": 81, "failed": 0, "duplicates": 0},
    "local_gov": {"status": "in_progress", "processed": 4231, "succeeded": 4198, "failed": 33, "duplicates": 187},
    "pep": {"status": "pending", "processed": 0, "succeeded": 0, "failed": 0, "duplicates": 0},
    "top_firms": {"status": "completed", "processed": 5000, "succeeded": 4987, "failed": 13, "duplicates": 342},
    "ares_sweep": {"status": "in_progress", "processed": 12847, "succeeded": 12801, "failed": 46, "duplicates": 1203},
    "isir": {"status": "completed", "processed": 4892, "succeeded": 4890, "failed": 2, "duplicates": 67},
    "court_parties": {"status": "completed", "processed": 2941, "succeeded": 2937, "failed": 4, "duplicates": 156}
  }
}
```

### Example 6: Targeted Group Subset

```bash
/dd-seed all --groups sanctions,forbes,parliament --skip-pagerank

# Equivalent mix task:
mix dd.seed.all --groups sanctions,forbes,parliament --skip-pagerank

# Output:
DD ENTITY SEED - TARGETED RUN
===============================
Groups: sanctions, forbes, parliament (3 of 10)
PageRank: SKIPPED

[14:00:01] [sanctions]     Starting extraction...
[14:00:01] [forbes]        Starting extraction...
[14:00:01] [parliament]    Starting extraction...
[14:02:30] [parliament]    COMPLETE: 200 entities (200 ok, 0 failed, 0 dupes)
[14:03:45] [sanctions]     COMPLETE: 487 entities (485 ok, 2 failed, 14 dupes)
[14:04:10] [forbes]        COMPLETE: 198 entities (198 ok, 0 failed, 3 dupes)

SEED REPORT (PARTIAL - 3 groups)
=================================
Total entities processed: 885
  Succeeded: 883
  Failed: 2
  Duplicates removed: 17
PowerGraph nodes created: 866
PowerGraph edges created: 2,341
PageRank: SKIPPED (--skip-pagerank)
Duration: 4m 10s
```

### Example 7: Forbes Only with Full Enrichment

```bash
/dd-seed forbes

# Equivalent mix task:
mix dd.seed.forbes

# Output:
DD ENTITY SEED - forbes
========================
Source: ForbesCz rich list
Estimated entities: ~200
OSINT enrichment: ACTIVE
Sanctions screening: ACTIVE

[14:00:01] Extracting Forbes CZ rich list...
[14:00:05] Found 198 individuals
[14:00:05] Processing batch 1/2 (100 entities)...
[14:02:30] Processing batch 2/2 (98 entities)...
[14:04:45] COMPLETE

Group Report: forbes
  Processed: 198
  Succeeded: 198
  Failed: 0
  Duplicates: 3 (already existed from other groups)
  Sanctions matches: 0
  PowerGraph nodes: 195 new + 412 edges
  Top by net worth: Petr Kellner, Karel Komarek, Daniel Kretinsky
Duration: 4m 45s
```

### Example 8: Clear Checkpoints and Start Fresh

```bash
/dd-seed status --clear

# Equivalent mix task:
mix dd.seed.status --clear

# Output:
DD ENTITY SEED - CLEAR CHECKPOINTS
====================================
WARNING: This will delete all checkpoint state.
         Next run will process ALL entities from scratch.

Cleared: sanctions.checkpoint
Cleared: forbes.checkpoint
Cleared: parliament.checkpoint
Cleared: senate.checkpoint
Cleared: local_gov.checkpoint
Cleared: pep.checkpoint
Cleared: top_firms.checkpoint
Cleared: ares_sweep.checkpoint
Cleared: isir.checkpoint
Cleared: court_parties.checkpoint

All checkpoints cleared. Next run will start fresh.
```

## Option Interactions

### Valid Combinations

| Subcommand | --dry-run | --limit | --skip-osint | --skip-sanctions | --resume | --concurrency | --skip-pagerank | --groups | --group | --json | --clear |
|------------|-----------|---------|--------------|------------------|----------|---------------|-----------------|----------|---------|--------|---------|
| `all` | Y | Y | Y | Y | Y | Y | Y | Y | - | - | - |
| `<group>` | Y | Y | Y | Y | Y | Y | - | - | - | - | - |
| `status` | - | - | - | - | - | - | - | - | Y | Y | Y |

### Conflicting Options

| Conflict | Resolution |
|----------|------------|
| `--dry-run` + `--resume` | Error: cannot resume a dry run (no checkpoint written) |
| `--skip-sanctions` on `sanctions` group | Warning: sanctions group without screening produces incomplete data |
| `--groups` with `<group>` subcommand | Error: `--groups` is only valid with `all` subcommand |
| `--clear` + `--json` | Both applied: clear checkpoints, then output empty status as JSON |

## Error Handling

| Error | User Message | Exit Code |
|-------|-------------|-----------|
| Invalid group name | `Unknown group: <name>. Valid groups: sanctions, forbes, parliament, senate, local_gov, pep, top_firms, ares_sweep, isir, court_parties` | 1 |
| Source adapter unreachable | `Source adapter for <group> is unreachable after 3 retries. Use --resume to retry later.` | 1 |
| PowerGraph not initialized | `PowerGraph is not initialized. Run 'mix power_graph.init' first.` | 1 |
| Checkpoint directory not writable | `Cannot write to priv/dd_seed/checkpoints/. Check permissions.` | 1 |
| PEP group without dependencies | `PEP group requires parliament, senate, and local_gov to complete first. Run 'dd-seed all' or seed those groups individually.` | 1 |
| Rate limit exceeded | `Rate limit hit for <source>. Backing off for <N>s. Will resume automatically.` | 0 (auto-recovery) |
| Partial group failure | `Group <name> completed with <N> failures. See error log in checkpoint.` | 0 (warning) |

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticDd.Bulk.Orchestrator` | Master orchestrator with dependency-aware group scheduling |
| `PrismaticDd.Bulk.GroupProcessor` | Generic group processing pipeline (extract -> normalize -> dedup -> enrich -> insert) |
| `PrismaticDd.Bulk.CheckpointStore` | Persistent checkpoint management with disk-backed state |
| `PrismaticDd.Bulk.PowerGraphBridge` | PowerGraph node/edge insertion bridge with batch support |
| `PrismaticDd.Bulk.InfluenceScorer` | PageRank, eigenvector centrality, and betweenness centrality computation |
| `PrismaticDd.Bulk.Deduplicator` | Multi-layer deduplication (ICO exact + fuzzy name + cross-group) |
| `PrismaticDd.Bulk.NormalizedEntity` | Canonical entity struct for cross-source normalization |
| `PrismaticDd.Bulk.SeedReport` | Seeding report generation and formatting |

## Source Adapters

| Adapter | Source | Rate Limit |
|---------|--------|-----------|
| `PrismaticDd.Bulk.Sources.OpenSanctions` | OpenSanctions consolidated dataset | Bulk download (no limit) |
| `PrismaticDd.Bulk.Sources.ForbesCz` | Forbes CZ rich list | 1 req/s |
| `PrismaticDd.Bulk.Sources.Parliament` | PSP.cz open data | 5 req/s |
| `PrismaticDd.Bulk.Sources.Senate` | Senat.cz member list | 5 req/s |
| `PrismaticDd.Bulk.Sources.LocalGovernment` | MV CR + CZSO | 2 req/s |
| `PrismaticDd.Bulk.Sources.PepAggregator` | Internal aggregation | N/A (local) |
| `PrismaticDd.Bulk.Sources.HlidacStatu` | HlidacStatu API | 1 req/s |
| `PrismaticOsintSources.Adapters.Czech.Ares` | ARES API | 5 req/s, 10k/day |
| `PrismaticOsintSources.Adapters.Czech.Isir` | ISIR API | 2 req/s |
| `PrismaticOsintSources.Adapters.Czech.CourtCases` | Justice.cz | 2 req/s |

## Checkpoint Storage

**Location**: `priv/dd_seed/checkpoints/`

**Format**: Erlang binary term format (`:erlang.term_to_binary/1`)

**Per-Group Checkpoint State**:

```elixir
%{
  group: :sanctions,
  status: :in_progress,
  total_entities: 487,
  processed: 312,
  succeeded: 310,
  failed: 2,
  skipped_duplicates: 14,
  last_processed_id: "Q7244904",
  last_batch_offset: 300,
  started_at: ~U[2026-02-18 14:00:01Z],
  updated_at: ~U[2026-02-18 14:15:30Z],
  error_log: [
    %{entity_id: "Q9983211", error: "ARES timeout after 30s", timestamp: ~U[2026-02-18 14:08:12Z]},
    %{entity_id: "Q1122334", error: "Invalid ICO format", timestamp: ~U[2026-02-18 14:12:45Z]}
  ],
  options: [skip_osint: false, skip_sanctions: false, limit: nil]
}
```

**Checkpoint Persistence Rules**:
- Saved after every completed batch (100 entities)
- Saved at minimum every 5 minutes during processing
- Saved on group completion (status -> :completed)
- Saved on group failure (status -> :failed, with error details)
- Atomic write: write to temp file, then rename (no partial state)

## Performance Characteristics

| Metric | Value | Notes |
|--------|-------|-------|
| Throughput (with OSINT) | ~5 entities/sec | Rate-limited by source APIs |
| Throughput (local only) | ~50 entities/sec | --skip-osint mode |
| Throughput (dry run) | ~500 entities/sec | No writes, extraction only |
| Memory per group | < 200MB | 100-entity batch size |
| Checkpoint size | < 1MB per group | Binary term format |
| Full run duration | ~60-90 minutes | All 10 groups, ~50k entities |
| PageRank computation | ~2-5 minutes | 50k nodes, 100k+ edges |

## Related Documentation

**Agent**:
- [Czech Entity Seed Commander](../agents/czech-entity-seed-commander.agent.md)

**Applications**:
- [PowerGraph](../../apps/prismatic_power_graph/CLAUDE.md)
- [DD Application](../../apps/prismatic_dd/CLAUDE.md)
- [OSINT Sources](../../apps/prismatic_osint_sources/CLAUDE.md)

**Registries**:
- [Agent Registry](../../.claude/AGENT_REGISTRY.md)
- [Command Registry](../../.claude/COMMAND_REGISTRY.md)

---

**Migration Information**:
- **Source**: New command (not migrated)
- **Created**: 2026-02-18
- **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
