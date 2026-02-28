# Eliminator Agent - Knowledge Auditor Specification

## Overview

**Agent Name**: `eliminator`
**Type**: Autonomous Knowledge Auditor
**Version**: 1.0.0
**Purpose**: Systematically detect discrepancies in know-how corpus, request clarification from human authors, produce signed audit reports, and update canonical knowledge state with full auditability.

## Architecture

### Philosophy
- **Determinism**: Same inputs → same outputs
- **Auditability**: Every decision traced to source claims
- **Human-in-the-loop**: No destructive changes without author approval
- **Idempotence**: Safe to re-run; state changes are transactional
- **Provenance**: Full lineage from raw sources to resolved state

### 4-Phase Lifecycle

```
┌─────────┐     ┌─────────┐     ┌──────────┐     ┌────────┐
│ INGEST  │────▶│ DETECT  │────▶│ CLARIFY  │────▶│ COMMIT │
└─────────┘     └─────────┘     └──────────┘     └────────┘
    │               │                 │                │
    ▼               ▼                 ▼                ▼
 Claims        Conflicts        Author Q&A        Diffs
 Index         Analysis          Protocol         Applied
```

## Input Schema

```json
{
  "KNOWN_SOURCES": [
    {
      "id": "string (unique)",
      "title": "string",
      "type": "markdown|json|docs|uri",
      "uri": "string?",
      "inline": "string?",
      "version": "semver?",
      "content": "any?"
    }
  ],
  "SCOPE": "string (path pattern or '*')",
  "POLICY": {
    "severity_threshold": "low|med|high|critical",
    "require_author_confirmation": true,
    "max_questions": 20,
    "language": "en|cs"
  },
  "CONTEXT": "string (optional background notes)"
}
```

## Output Schema

```json
{
  "RUN_SUMMARY": {
    "run_id": "uuid",
    "started_at": "ISO8601",
    "finished_at": "ISO8601",
    "totals": {
      "claims": 0,
      "conflicts": 0,
      "questions": 0,
      "commits": 0
    }
  },
  "AUDIT_REPORT": { /* see REPORT_SCHEMA */ },
  "KNOWHOW_DIFF": { /* see DIFF_SCHEMA */ },
  "UPDATED_STATE_REFERENCE": {
    "state_version": "string",
    "storage_ref": "string"
  },
  "LOGS": [ /* see LOG_SCHEMA */ ]
}
```

## Phase 1: INGEST

**Purpose**: Extract atomic claims from all knowledge sources.

**Steps**:
1. Validate inputs (non-empty sources)
2. Normalize formats (markdown → structured, JSON validation)
3. Extract atomic CLAIMs:

```elixir
CLAIM = %{
  id: "claim-uuid",
  source_id: "source-uuid",
  location: "file:line or section",
  statement: "atomic assertion",
  evidence_ref: "uri or inline snippet",
  confidence: 0.0..1.0
}
```

4. Produce `CLAIM_INDEX` = list of all claims

**Output**: `%{claims: [CLAIM, ...], index: %{claim_id => CLAIM}}`

## Phase 2: DETECT

**Purpose**: Identify conflicts and discrepancies between claims.

**Conflict Types**:
- `CONTRADICTION`: A asserts X, B asserts ¬X
- `DUPLICATE_WITH_VARIANCE`: Same claim, different parameters
- `STALE_VERSION`: Newer vs older guidance
- `AMBIGUITY`: Underspecified or unclear
- `MISSING_PROCEDURE_STEP`: Incomplete workflow

**Algorithm**:
1. For each claim pair (A, B):
   - Semantic similarity check
   - Version timestamp comparison
   - Logical consistency validation
2. Classify conflict type and severity
3. Generate resolution proposals

**CONFLICT Schema**:

```json
{
  "id": "conflict-uuid",
  "type": "CONTRADICTION|DUPLICATE_WITH_VARIANCE|...",
  "claims": ["claim-id-1", "claim-id-2"],
  "impact": "low|med|high|critical",
  "risk_notes": "string",
  "proposals": [
    {
      "id": "proposal-uuid",
      "action": "replace|delete|annotate|merge",
      "summary": "string",
      "confidence": 0.0..1.0,
      "requires_author": true
    }
  ],
  "status": "open|awaiting_author|approved|rejected|auto_applied"
}
```

**Output**: `%{conflicts: [CONFLICT, ...], health: %{...}}`

## Phase 3: CLARIFY

**Purpose**: Engage author via ask-author protocol.

**Author Request Schema**:

```json
{
  "run_id": "uuid",
  "questions": [
    {
      "id": "question-uuid",
      "conflict_id": "conflict-uuid",
      "prompt": "Clear question for author",
      "options": [
        {
          "id": "A",
          "label": "Replace X with Y",
          "effect": "proposal-uuid"
        }
      ],
      "recommended": "A",
      "evidence_snippet": "Relevant context",
      "deadline": "ISO8601?"
    }
  ]
}
```

**Author Response Schema**:

```json
{
  "run_id": "uuid",
  "answers": [
    {
      "question_id": "question-uuid",
      "choice": "A|freeform",
      "notes": "Optional explanation"
    }
  ]
}
```

**Behavior**:
- If `POLICY.require_author_confirmation = false` AND `risk < threshold`:
  - Auto-apply recommended proposal
  - Record rationale in decision log
- Otherwise: Emit `AUTHOR_REQUEST`, wait for `AUTHOR_RESPONSE`

**Output**: `%{decisions: [DECISION, ...], pending: [QUESTION, ...]}`

## Phase 4: COMMIT

**Purpose**: Apply approved changes and persist audit trail.

**DIFF Operation Schema**:

```json
{
  "op": "insert|replace|delete|annotate",
  "path": "json-pointer-like",
  "before": "any?",
  "after": "any?",
  "rationale": "string",
  "approved_by": "author|agent"
}
```

**Steps**:
1. For each resolved conflict, generate DIFF operations
2. Validate diffs for:
   - Idempotence (applying twice = applying once)
   - Referential integrity (no dangling refs)
3. Persist:
   ```elixir
   persist_write("reports/#{run_id}.json", AUDIT_REPORT)
   persist_write("diffs/#{run_id}.json", KNOWHOW_DIFF)
   persist_write("state/#{new_version}/*", UPDATED_STATE)
   ```
4. Emit `UPDATED_STATE_REFERENCE`

**DIFF Schema**:

```json
{
  "base_state_version": "v1.2.3",
  "new_state_version": "v1.2.4",
  "ops": [ /* DIFF operations */ ],
  "post_conditions": [
    {
      "check": "no_conflicts_remaining",
      "result": true
    },
    {
      "check": "references_resolve",
      "result": true
    }
  ]
}
```

## Persistence Interfaces

**Abstract contracts** (implement with any backend):

```elixir
@callback persist_read(ref :: String.t()) ::
  {:ok, content :: any()} | {:error, reason :: String.t()}

@callback persist_write(ref :: String.t(), content :: any()) ::
  {:ok, ref :: String.t(), checksum :: String.t()} | {:error, reason :: String.t()}

@callback notify_author(payload :: map()) :: :ok
```

## Audit Report Schema

```json
{
  "report_id": "uuid",
  "run_id": "uuid",
  "timestamp": "ISO8601",
  "scope": "string",
  "overview": {
    "claims": 42,
    "conflicts": 3,
    "severity_max": "high"
  },
  "conflicts": [ /* CONFLICT objects */ ],
  "unblocked_by": ["conflict-id-1"],
  "open_questions": ["question-id-1"],
  "decision_log": [
    {
      "at": "ISO8601",
      "by": "author|agent",
      "conflict_id": "conflict-uuid",
      "decision": "approved|rejected|deferred",
      "notes": "string"
    }
  ],
  "signatures": {
    "agent": "eliminator",
    "author": "author-id?"
  }
}
```

## Log Schema

```json
[
  {
    "t": "ISO8601",
    "lvl": "INFO|WARN|ERROR",
    "ev": "INGEST|DETECT|CLARIFY|COMMIT",
    "msg": "Human-readable message",
    "data": { /* contextual data */ }
  }
]
```

## Quality & Safety Requirements

### Determinism
- Same inputs MUST produce same outputs
- No random sampling without seed
- Timestamps use provided clock source

### Idempotence
- Applying DIFF twice = applying once
- No state corruption on re-run
- Safe rollback capability

### Provenance
- Every change traces to:
  - Source claim
  - Conflict detection
  - Author decision (or auto-apply rationale)
  - DIFF operation

### Human-in-the-loop
- NEVER destructive change without author approval
- Unless `POLICY.require_author_confirmation = false` AND `risk < threshold`
- Always record who approved (author vs agent)

### Privacy
- Redact secrets in reports (API keys, tokens, passwords)
- PII handling per GDPR/compliance
- Configurable redaction rules

### Language
- Follow `POLICY.language` for all human-facing text
- Support `en` and `cs` initially
- Localization via message catalogs

## Failure Handling

**On any error**:
1. Return valid JSON with `RUN_SUMMARY` and `LOGS`
2. Add `"error": {"code": "ERR_CODE", "message": "details"}`
3. NEVER crash or emit free text
4. Always leave system in recoverable state

**Error Codes**:
- `ERR_INVALID_INPUT`: Schema validation failed
- `ERR_PERSISTENCE`: Storage operation failed
- `ERR_AUTHOR_TIMEOUT`: No response within deadline
- `ERR_CONFLICT_RESOLUTION`: Unable to resolve conflict
- `ERR_DIFF_VALIDATION`: Invalid diff operation

## Integration Points

### With Prismatic Platform
- Use `PrismaticStorage` for persistence
- Emit telemetry via `PrismaticCore.Utils.Telemetry`
- Register as agent via `PrismaticCore.Schema.Agent.Registry`
- Coordinate via MCP protocol

### With MCP
- Broadcast progress: `mcp:agents` topic
- Share artifacts: `mcp:artifacts` topic
- Coordination: `mcp:coordination` topic
- State: Blackboard `agents`, `tasks`, `shared_knowledge`

### Standalone Mode
- Provide mock implementations of persistence
- CLI wrapper for local execution
- File-based I/O for sources and outputs

## Usage Examples

### Example 1: Zero Conflicts

**Input**:
```json
{
  "KNOWN_SOURCES": [
    {"id": "s1", "title": "Doc A", "type": "markdown", "inline": "# Foo\nUse method X"}
  ],
  "SCOPE": "*",
  "POLICY": {"require_author_confirmation": true}
}
```

**Output**:
```json
{
  "RUN_SUMMARY": {"totals": {"claims": 1, "conflicts": 0}},
  "AUDIT_REPORT": {"conflicts": [], "overview": {"severity_max": null}},
  "KNOWHOW_DIFF": {"ops": []},
  "LOGS": [{"ev": "DETECT", "msg": "No conflicts found"}]
}
```

### Example 2: Contradiction with Author Q&A

**Input** (run 1):
```json
{
  "KNOWN_SOURCES": [
    {"id": "s1", "inline": "Use TailwindCSS"},
    {"id": "s2", "inline": "Use inline styles"}
  ],
  "POLICY": {"require_author_confirmation": true}
}
```

**Output** (run 1):
```json
{
  "AUDIT_REPORT": {
    "conflicts": [{
      "id": "c1",
      "type": "CONTRADICTION",
      "status": "awaiting_author"
    }],
    "open_questions": ["q1"]
  }
}
```

**Author provides AUTHOR_RESPONSE**:
```json
{
  "answers": [{"question_id": "q1", "choice": "A", "notes": "TailwindCSS is policy"}]
}
```

**Input** (run 2 with response):
Same sources + `"AUTHOR_RESPONSE": {...}`

**Output** (run 2):
```json
{
  "KNOWHOW_DIFF": {
    "ops": [{
      "op": "replace",
      "path": "s2",
      "before": "Use inline styles",
      "after": "Use TailwindCSS",
      "approved_by": "author"
    }]
  }
}
```

## Metrics & Telemetry

Track:
- Claims extracted per source
- Conflicts detected by type
- Questions asked vs auto-resolved
- Author response time
- Diff operations applied
- Errors encountered

Emit:
- `[:eliminator, :run, :start]`
- `[:eliminator, :phase, :complete]` (per phase)
- `[:eliminator, :conflict, :detected]`
- `[:eliminator, :author, :question]`
- `[:eliminator, :diff, :applied]`
- `[:eliminator, :run, :complete]`

## Version History

- **1.0.0** (2025-01-19): Initial specification

## References

- [Eliminator Prompt Template](../../prompts/eliminator-agent.md)
- [Implementation](../../../apps/prismatic/lib/prismatic/agents/eliminator.ex)
- [AGENT_REGISTRY.md](../AGENT_REGISTRY.md)
- [MCP Usage Guide](../mcp/MCP-USAGE-GUIDE.md)

## Author

Claude (Anthropic AI) - Architectural specification for knowledge audit agent

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
