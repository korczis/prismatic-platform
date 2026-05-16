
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

**MANDATORY FIRST ACTION** (binding for `/session-compress`):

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


# /session-compress - Command Specification

**Command**: `/session-compress` **Agent**: `session-compressor-specialist` **Category**:
session-management **Priority**: P0

## Description

Advanced session context compression with multi-session pattern detection, predictive
recommendations, and knowledge graph integration. Designed specifically for compressing
`.claude/session-context/` files while preserving critical intelligence.

## Command Specification

`command-spec yaml command-spec: id: "session-compress" name: "/session-compress" version: "1.0.0" agent: "session-compressor-specialist" aiad_version: "1.0.0" invocation: prefix: "/" argument_hint: "[SESSION_FILE or PATTERN] [LEVEL: light|medium|heavy|extreme|intelligence|auto] [OPTIONS]" model: "claude-opus-4.5" tools: [Read, Write, Edit, Bash, Grep, Glob, Task] parameters: - name: "target" position: 1 required: true type: "string" description: "Session file path, glob pattern, or 'all' for all sessions" examples: - ".claude/session-context/2025-11-24-archer-supreme-session.md" - ".claude/session-context/*.md" - "all" - name: "level" position: 2 required: false type: "string" default: "auto" enum: ["light", "medium", "heavy", "extreme", "intelligence", "auto"] description: "Compression level (auto=determined by session age/importance)" - name: "--patterns" flag: true required: false type: "boolean" default: true description: "Enable cross-session pattern detection" - name: "--knowledge-graph" flag: true required: false type: "boolean" default: true description: "Enable knowledge graph integration" - name: "--batch" flag: true required: false type: "boolean" default: false description: "Enable batch processing for multiple files" - name: "--parallel" flag: true required: false type: "boolean" default: false description: "Enable parallel batch processing" - name: "--report" flag: true required: false type: "boolean" default: true description: "Generate compression report" - name: "--archive" flag: true required: false type: "boolean" default: false description: "Archive original after compression" - name: "--min-retention" flag: true required: false type: "integer" default: 85 description: "Minimum information retention percentage" - name: "--dry-run" flag: true required: false type: "boolean" default: false description: "Preview compression without executing" - name: "--intelligence-only" flag: true required: false type: "boolean" default: false description: "Extract intelligence without compressing" - name: "--older-than" flag: true required: false type: "integer" default: null description: "Only compress sessions older than N days" metadata: category: "session-management" priority: "P0" source: ".aiad/commands/session-compress.cmd.md" created_at: "2025-12-11T00:00:00Z" aiad_version: "1.0.0" self_referential: true capabilities: - "Multi-level session compression (light/medium/heavy/extreme/intelligence)" - "Automatic compression level selection based on session analysis" - "Cross-session pattern detection and extraction" - "Knowledge graph integration with session insights" - "Predictive compression recommendations" - "Batch compression with parallel processing" - "100% restoration capability preservation" - "Session intelligence extraction" quality_gates: - "Information retention >= min-retention threshold (85% default)" - "Processing time < 2000ms per session file" - "Compression ratio within 15% of target" - "100% restoration instruction integrity" - "Pattern detection accuracy >= 90%" - "Zero loss of key decisions and deliverables" success_criteria: - "Session compressed to target ratio" - "All quality gates passed" - "Restoration instructions complete and valid" - "Patterns detected and cataloged" - "Knowledge graph updated (if enabled)" - "Report generated (if enabled)" triggers: - "Manual invocation via /session-compress command" - "Scheduled daily compression of old sessions" - "Pre-deployment archive preparation" - "Knowledge extraction workflows" - "Context optimization operations" workflow: - "Identify target session(s) based on input" - "Analyze session structure and content" - "Determine optimal compression level (if auto)" - "Detect cross-session patterns" - "Execute intelligent compression" - "Validate retention and restoration" - "Integrate knowledge into platform systems" - "Generate compression report" - "Archive original (if enabled)"`

## Agent Association

This command invokes the **session-compressor-specialist** agent, which provides: - Session-aware
multi-level compression (5 levels including intelligence-optimized) - Cross-session pattern
detection and correlation - Knowledge graph integration with automatic insight extraction -
Predictive compression level recommendations - Batch processing with parallel execution support -
100% restoration capability preservation

## Parameters

### Required Parameters

- **$1** (target): Session file path, glob pattern, or directive - Single file:
`.claude/session-context/2025-11-24-session.md` - Pattern: `.claude/session-context/2025-11-*.md` -
All sessions: `all` - Specific date range: `--older-than 30`

### Optional Parameters

- **$2** (level): Compression level (optional, default: auto) - `light` - 2:1 ratio, 95% retention,
recent sessions - `medium` - 5:1 ratio, 90% retention, standard archival - `heavy` - 10:1 ratio, 85%
retention, older sessions - `extreme` - 20:1 ratio, 80% retention, maximum compression -
`intelligence` - 8:1 ratio, 92% retention, pattern-preserving - `auto` - Automatically determined
based on analysis

### Flag Options

| Flag | Default | Description | |------|---------|-------------| | `--patterns` | true | Enable
cross-session pattern detection | | `--knowledge-graph` | true | Enable knowledge graph integration
| | `--batch` | false | Enable batch processing for multiple files | | `--parallel` | false | Enable
parallel batch processing | | `--report` | true | Generate compression report | | `--archive` |
false | Archive original after compression | | `--min-retention` | 85 | Minimum information
retention percentage | | `--dry-run` | false | Preview compression without executing | |
`--intelligence-only` | false | Extract intelligence without compressing | | `--older-than` | null |
Only compress sessions older than N days |

## Compression Levels Explained

| Level | Ratio | Retention | Speed | Use Case | |-------|-------|-----------|-------|----------| |
**light** | 2:1 | ~95% | Fast | Recent active sessions, preserve full detail | | **medium** | 5:1 |
~90% | Fast | Standard archival, balanced approach | | **heavy** | 10:1 | ~85% | Moderate | Older
sessions, key concepts only | | **extreme** | 20:1 | ~80% | Moderate | Maximum compression, archival
| | **intelligence** | 8:1 | ~92% | Moderate | Pattern-preserving, knowledge-focused | | **auto** |
varies | varies | Variable | AI-determined optimal level |

## Usage Examples

### Example 1: Compress single session with default settings

```bash
/session-compress .claude/session-context/2025-11-24-archer-supreme-session.md

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### Example 2: Heavy compression of specific session

```bash
/session-compress .claude/session-context/2025-10-31-session.md heavy
```

### Example 3: Intelligence-focused compression for pattern extraction

```bash
/session-compress .claude/session-context/2025-11-24-archer-supreme-session.md intelligence --patterns --knowledge-graph
```

### Example 4: Batch compress all sessions older than 30 days

```bash
/session-compress all auto --batch --older-than 30 --archive
```

### Example 5: Dry run preview of compression

```bash
/session-compress .claude/session-context/*.md medium --dry-run
```

### Example 6: Extract intelligence only without compression

```bash
/session-compress .claude/session-context/2025-11-*.md --intelligence-only
```

### Example 7: Parallel batch compression with report

```bash
/session-compress .claude/session-context/*.md auto --batch --parallel --report
```

### Example 8: Custom retention threshold

```bash
/session-compress .claude/session-context/2025-11-24-session.md heavy --min-retention 90
```

## Output Format

The command produces a comprehensive session compression report:

```markdown
================================================================================
                   SESSION COMPRESSION REPORT
================================================================================

TARGET: .claude/session-context/2025-11-24-archer-supreme-session.md

--------------------------------------------------------------------------------
ANALYSIS
--------------------------------------------------------------------------------
Session Age: 17 days
Mission Type: ARCHER SUPREME - Quality Evolution
Content Density: High (technical documentation)
Knowledge Value: 9.2/10
Reference Count: 3 (referenced by other sessions)
Recommended Level: intelligence (auto-selected)

--------------------------------------------------------------------------------
COMPRESSION METRICS
--------------------------------------------------------------------------------
Level: intelligence (8:1 target ratio)
Original Size: 45,678 bytes
Compressed Size: 5,710 bytes
Actual Ratio: 8.0:1
Retention: 92.3%
Duration: 1,234ms

--------------------------------------------------------------------------------
PATTERN DETECTION
--------------------------------------------------------------------------------
Patterns Detected: 7
- [SUCCESS] Squad coordination deployment pattern
- [SUCCESS] Quality debt elimination cascade
- [SUCCESS] Zero-warning compilation achievement
- [TECHNIQUE] Parallel agent deployment
- [DECISION] Architecture decision: KuzuDB integration
- [INSIGHT] Mycelial network propagation effectiveness
- [QUALITY] Credo compliance automation

Pattern Library Contributions: 4 new patterns

--------------------------------------------------------------------------------
KNOWLEDGE GRAPH INTEGRATION
--------------------------------------------------------------------------------
Decisions Extracted: 3
  - ADR-047: KuzuDB as primary graph database
  - ADR-048: Mycelial pattern propagation architecture
  - Decision: Squad deployment ordering strategy

Achievements Cataloged: 5
  - Zero-warning compilation achieved
  - 100% quality gate compliance
  - 45 warnings eliminated
  - Pattern library expanded
  - Knowledge graph enriched

Cross-References Created: 8
  - Links to 3 related sessions
  - Links to 5 affected modules

--------------------------------------------------------------------------------
RESTORATION CAPABILITY
--------------------------------------------------------------------------------
Restoration Instructions: COMPLETE
Decision Preservation: COMPLETE
Deliverable Catalog: COMPLETE
Next Steps Preserved: COMPLETE
Cross-Reference Validity: 100%

--------------------------------------------------------------------------------
VALIDATION RESULTS
--------------------------------------------------------------------------------
[PASS] Information Retention: 92.3% >= 85%
[PASS] Compression Ratio: 8.0:1 (target: 8:1)
[PASS] Processing Time: 1,234ms < 2,000ms
[PASS] Restoration Integrity: 100%
[PASS] Pattern Extraction: 7 patterns detected
[PASS] Knowledge Integration: 3 decisions, 5 achievements

--------------------------------------------------------------------------------
COMPRESSED DOCUMENT PREVIEW (first 500 chars)
--------------------------------------------------------------------------------
# Session Summary: 2025-11-24 ARCHER SUPREME Quality Evolution

**Mission**: Quality debt elimination through squad coordination
**Result**: 45 warnings eliminated, zero-warning compilation achieved
**Duration**: 4.5 hours
**Agents**: ECHO Squad, QA Squad, Performance Squad

## Key Decisions
1. KuzuDB integration for graph storage
2. Mycelial pattern propagation architecture
3. Squad deployment ordering: Quality -> Testing -> Performance
...

--------------------------------------------------------------------------------
OUTPUT LOCATIONS
--------------------------------------------------------------------------------
Compressed: .claude/compressed/sessions/2025-11-24-archer-supreme-compressed.md
Report: .claude/reports/session-compression/2025-11-24-compression-report.md
Patterns: .claude/pattern-library/extracted/2025-11-24-patterns.yaml
Original: [archived at .claude/archive/sessions/2025-11-24-original.md.gz]

================================================================================
                          COMPRESSION COMPLETE
================================================================================
```

## Integration with Platform

### MCP Blackboard Integration

The session-compressor-specialist uses MCP Blackboard for: - Session status tracking - Compression
progress broadcasting - Multi-instance coordination - Pattern sharing across instances - Knowledge
graph updates

### Quality Gates Integration

```yaml
quality_gates:
  pre_compression:
    - "Session file exists and is readable"
    - "No active references to session"
    - "Sufficient disk space for operation"

  compression:
    - "Retention >= minimum threshold"
    - "Processing time within budget"
    - "Compression ratio within tolerance"

  post_compression:
    - "Restoration instructions complete"
    - "Pattern extraction valid"
    - "Knowledge integration successful"
```

### Coordination with Existing Commands

| Related Command | Integration | |-----------------|-------------| | `/compress` | Base compression
capabilities | | `/context-preserve` | Pre-compression coordination | | `/evolve` | Evolution cycle
integration | | `/orchestrate` | Workflow orchestration | | `/chronic` | Long-term documentation
sync |

## Automatic Level Selection (auto mode)

When level is set to `auto`, the system analyzes:

```yaml
auto_level_factors:
  session_age:
    weight: 0.30
    rules:
      - "< 7 days: light"
      - "7-30 days: medium"
      - "30-90 days: heavy"
      - "> 90 days: extreme"

  knowledge_value:
    weight: 0.25
    rules:
      - "> 8.0: intelligence"
      - "> 6.0: medium"
      - "> 4.0: heavy"
      - "<= 4.0: extreme"

  reference_count:
    weight: 0.20
    rules:
      - "> 5: light"
      - "> 2: medium"
      - "> 0: heavy"
      - "0: extreme"

  content_density:
    weight: 0.25
    rules:
      - "high: lower compression"
      - "medium: standard compression"
      - "low: higher compression"
```

## Batch Processing

### Parallel Batch Architecture

```
Session Files ─┬─► Worker 1 ─┬─► Compressed 1
               ├─► Worker 2 ─┼─► Compressed 2
               ├─► Worker 3 ─┼─► Compressed 3
               └─► Worker N ─┴─► Compressed N
                                    │
                                    ▼
                            Aggregated Report
                            Pattern Summary
                            Knowledge Merge
```

### Batch Configuration

```yaml
batch_config:
  max_workers: 4
  chunk_size: 10
  error_handling: "continue-on-failure"
  report_aggregation: true
  pattern_deduplication: true
```

## Intelligence Extraction Mode

When using `--intelligence-only`:

1. **No Compression** - Original file unchanged 2. **Full Analysis** - Complete session analysis 3.
**Pattern Extraction** - All patterns detected 4. **Knowledge Graph** - Full integration 5. **Report
Generation** - Intelligence report only

### Intelligence Report Output

```markdown
# Session Intelligence Report

## Session: 2025-11-24-archer-supreme-session.md

### Extracted Patterns (7)
1. **Squad Coordination Pattern** (Success Rate: 94%)
   - ECHO Squad → QA Squad → Performance Squad
   - Quality-first deployment ordering
   - Context handoff preservation

2. **Quality Debt Elimination Cascade** (Impact: High)
   - Warning identification
   - Systematic elimination
   - Zero-regression validation

...

### Knowledge Graph Contributions
- 3 ADR decisions documented
- 5 technical achievements cataloged
- 8 cross-references established
- 4 patterns added to library

### Recommended Actions
1. Propagate squad coordination pattern to other missions
2. Document cascade elimination as reusable workflow
3. Cross-reference with related quality sessions
```

## Advanced Features

### Incremental Compression

For large sessions that need partial compression:

```bash
/session-compress .claude/session-context/massive-session.md --incremental
```

### Deduplication Mode

Identify and consolidate duplicate content:

```bash
/session-compress all --deduplicate --report
```

### Archive Preparation

Prepare for cold storage with maximum compression:

```bash
/session-compress --older-than 90 extreme --archive --batch
```

### Custom Retention Threshold

Override default 85% retention:

```bash
/session-compress session.md heavy --min-retention 90
```

## Related Commands

- `/compress` - Base document compression - `/context-preserve` - Context preservation management -
`/evolve` - Platform evolution with session compression integration - `/chronic` - Long-term
documentation synchronization - `/orchestrate` - Workflow orchestration

## Related Agents

- **session-compressor-specialist** - Primary agent - **compressor** - Base compression capabilities
- **context-preservation-specialist** - Context management - **session-pattern-analyzer** - Pattern
analysis support - **doc-specialist** - Documentation generation

## Elixir API Integration

```elixir
# Single session compression
{:ok, result} = SessionCompressor.compress(session_path, :medium)

# Batch compression
{:ok, results} = SessionCompressor.batch_compress(patterns, :auto)

# Intelligence extraction
{:ok, intelligence} = SessionCompressor.extract_intelligence(session_path)

# Pattern detection
{:ok, patterns} = SessionCompressor.detect_patterns([session_path1, session_path2])

# Knowledge graph integration
{:ok, contributions} = SessionCompressor.integrate_knowledge(result)
```

## Error Handling

The command handles: - **File not found**: Returns detailed error with suggestions - **Invalid
session format**: Reports parsing issues - **Low retention**: Adjusts level or fails with
explanation - **Pattern detection failure**: Continues compression without patterns - **Knowledge
integration failure**: Logs error, continues operation - **Batch failures**: Individual error
tracking with recovery

## Monitoring and Metrics

### Tracked Metrics

| Metric | Description | Target | |--------|-------------|--------| | `sessions_compressed` | Total
sessions processed | Tracked | | `compression_ratio_avg` | Average compression achieved |
Level-dependent | | `retention_avg` | Average retention percentage | >=85% | | `patterns_detected` |
Patterns found | Tracked | | `knowledge_contributions` | KG updates | Tracked | |
`processing_time_avg` | Average processing time | <2000ms |

### Telemetry Events

```elixir
telemetry_events = [
  "[:prismatic, :session_compress, :started]",
  "[:prismatic, :session_compress, :completed]",
  "[:prismatic, :session_compress, :pattern_detected]",
  "[:prismatic, :session_compress, :knowledge_integrated]",
  "[:prismatic, :session_compress, :batch_progress]",
  "[:prismatic, :session_compress, :error]"
]
```

---

**SESSION COMPRESSOR NOTE**: This command provides intelligent session context compression
specifically designed for the Prismatic Platform's session management infrastructure. It goes beyond
basic document compression by understanding session structure, detecting cross-session patterns, and
contributing to the platform's knowledge graph. The auto-level selection ensures optimal compression
based on session characteristics.

---

**Metadata**: - **Created**: 2025-12-11 - **AIAD Version**: 1.0.0 - **Status**: Production Ready -
**Self-Referential**: Yes (can compress own command specification) - **Integration**: Full AIAD
ecosystem integration

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
