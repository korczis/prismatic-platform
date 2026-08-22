---
name: adr
description: Unified interface for Architecture Decision Record (ADR) management, providing automated creation,
---

# /adr - Architecture Decision Management

**Command ID**: `adr` **Version**: 1.0.0 **Type**: governance **Authority**: Tactical Authority -
Architecture governance **Status**: active

## Purpose

Unified interface for Architecture Decision Record (ADR) management, providing automated creation,
validation, impact tracking, and cross-reference management across the AIAD ecosystem.

## Command Specification

`command-spec yaml command-spec: id: "adr" version: "1.0.0" name: "adr" type: "governance" authority: level: "tactical" scope: "Architecture decision lifecycle" agent: primary: "adr-specialist" fallback: "architect-specialist" capabilities: - "Create ADRs with standardized templates" - "Validate ADR completeness and compliance" - "Track decision impact on codebase" - "Update ADR status with transition validation" - "Generate ADR summary reports" - "Search ADRs by content, tags, references" integration: tools: ["mix adr.*", "quality.gates"] agents: ["adr-specialist", "architect-specialist"] workflows: ["ADR-MANAGEMENT-WORKFLOW"] metadata: source: ".claude/commands/adr.md" created_at: "2025-11-15T00:00:00Z" aiad_version: "1.0.0"`

## Usage

### Subcommands

```bash
# Create new ADR
/adr create [--title "..."] [--category CAT] [--impact LEVEL]

# List ADRs with filters
/adr list [--status STATUS] [--category CAT] [--impact LEVEL] [--tag TAG]

# Validate ADR compliance
/adr validate [--strict] [--number NUM]

# Update ADR status
/adr status <number> <new_status> [--reason "..."]

# Track decision impact
/adr impact <number> [--baseline|--current|--compare]

# Generate summary report
/adr report [--format FORMAT] [--adr-number NUM]

# Search ADRs
/adr search <query> [--field FIELD]

# Analyze cross-references
/adr analyze <number> [--depth LEVEL]
```

### Examples

**Create ADR**:

```bash
# Interactive mode (prompts for inputs)
/adr create

# Specify all parameters
/adr create \
  --title "Claude Code v2.0.42 Integration Strategy" \
  --category architecture \
  --impact critical \
  --authors "Supreme Platform Command"
```

**List and Filter**:

```bash
# List all ADRs
/adr list

# Filter by status
/adr list --status accepted

# Filter by category and impact
/adr list --category architecture --impact critical

# Filter by tag
/adr list --tag "claude-code" --tag "integration"
```

**Validate Compliance**:

```bash
# Validate all ADRs
/adr validate

# Strict validation (enforce all quality gates)
/adr validate --strict

# Validate specific ADR
/adr validate --number 32 --strict
```

**Update Status**:

```bash
# Change status
/adr status 32 accepted

# Change status with audit reason
/adr status 32 deprecated --reason "Superseded by ADR-045"

# Reject with explanation
/adr status 32 rejected --reason "Cost exceeds budget, alternative chosen"
```

**Track Impact**:

```bash
# Create baseline metrics (run after acceptance)
/adr impact 32 --baseline

# Capture current metrics
/adr impact 32 --current

# Compare current to baseline
/adr impact 32 --compare
```

**Generate Reports**:

```bash
# Summary report (all ADRs)
/adr report

# Detailed report for specific ADR
/adr report --adr-number 32

# Export to markdown
/adr report --format markdown --output adr_report.md

# Export to JSON
/adr report --format json --output adr_report.json
```

**Search ADRs**:

```bash
# Full-text search
/adr search "Claude Code integration"

# Search in specific field
/adr search "performance" --field category

# Search by tag
/adr search --tag "optimization"
```

**Analyze Cross-References**:

```bash
# Analyze ADR dependencies
/adr analyze 32

# Deep analysis with dependency graph
/adr analyze 32 --depth 3

# Show affected agents and commands
/adr analyze 32 --show-references
```

## Parameters

### Global Options

- `--help` - Display help for /adr command - `--version` - Display ADR system version - `--verbose`
- Enable verbose output - `--quiet` - Suppress non-essential output

### create Subcommand

- `--title` (required) - ADR title (10-200 characters) - `--category` - Category: `security`,
`performance`, `architecture`, `infrastructure`, `quality`, `observability`, `deployment`,
`development`, `ai_ml`, `integration`, `other` - `--impact` - Impact level: `critical`, `high`,
`medium`, `low` - `--authors` - Comma-separated author names - `--interactive` - Interactive mode
with prompts (default if no options provided)

### list Subcommand

- `--status` - Filter by status: `proposed`, `accepted`, `deprecated`, `superseded`, `rejected`,
`draft` - `--category` - Filter by category - `--impact` - Filter by impact level - `--tag` - Filter
by tag (can be repeated) - `--sort` - Sort field: `number`, `title`, `date`, `impact` - `--order` -
Sort order: `asc`, `desc` (default: `asc`) - `--limit` - Maximum results to display - `--offset` -
Pagination offset

### validate Subcommand

- `--strict` - Enforce all quality gates (default: false) - `--number` - Validate specific ADR
number - `--all` - Validate all ADRs (default if no number provided) - `--fix` - Attempt to auto-fix
common issues

### status Subcommand

- `<number>` (required) - ADR number to update - `<new_status>` (required) - New status value -
`--reason` - Reason for status change (required for audit trail)

### impact Subcommand

- `<number>` (required) - ADR number - `--baseline` - Create baseline metrics snapshot - `--current`
- Capture current metrics - `--compare` - Compare current metrics to baseline - `--verbose` -
Display detailed metric breakdown

### report Subcommand

- `--format` - Output format: `text`, `markdown`, `json`, `html` (default: `text`) - `--output` -
Output file path (default: stdout) - `--adr-number` - Report on specific ADR (default: all ADRs) -
`--include-impact` - Include impact analysis in report - `--include-cross-refs` - Include
cross-reference matrix

### search Subcommand

- `<query>` (required) - Search query string - `--field` - Search specific field: `title`,
`summary`, `content`, `tags` - `--tag` - Search by tag - `--limit` - Maximum results - `--highlight`
- Highlight matching terms in output

### analyze Subcommand

- `<number>` (required) - ADR number to analyze - `--depth` - Analysis depth (1-5, default: 2) -
`--show-references` - Display affected agents/commands/modules - `--format` - Output format: `text`,
`graph`, `json`

## Workflow Integration

### ADR Creation Workflow

1. **Identify Decision Need** - User: Recognizes need for architectural decision - System: Suggests
`/adr create` if significant change

2. **Generate ADR** - Command: `/adr create --title "..." --category ... --impact ...` - System:
Creates ADR file, generates unique number, populates template - Database: Inserts ADR record with
metadata

3. **Complete Content** - User: Edits ADR file with context, decision, consequences, alternatives -
System: Validates markdown format, required sections

4. **Validate Completeness** - Command: `/adr validate --number <N> --strict` - System: Checks
completeness score, required fields, cross-references - Result: Pass/fail with actionable feedback

5. **Review and Accept** - User: Collaborative review with stakeholders - Command: `/adr status <N>
accepted` - System: Updates status, notifies via MCP Blackboard

6. **Create Baseline** - Command: `/adr impact <N> --baseline` - System: Captures code metrics, test
coverage, performance baselines - Database: Stores baseline snapshot

### Impact Tracking Workflow

1. **Periodic Review** - Schedule: Monthly for critical, quarterly for high, annually for medium/low
- Command: `/adr impact <N> --current --compare`

2. **Collect Metrics** - System: Scans affected files, measures LOC delta, complexity changes -
System: Runs test suite, captures coverage percentage - System: Queries telemetry for performance
metrics

3. **Compare to Baseline** - System: Calculates deltas for all metrics - System: Identifies
regressions, improvements - System: Assesses ROI against projections

4. **Generate Report** - Command: `/adr report --adr-number <N> --include-impact` - Output: Impact
summary with trends, recommendations

5. **Alert on Violations** - Trigger: Code impact > 50%, test coverage < 80%, performance degraded -
Action: Notify stakeholders, create remediation ticket

### Validation Workflow

1. **Pre-Commit Hook** - Trigger: Developer commits code - Hook: Runs `/adr validate --strict` -
Result: Block commit if validation fails (when enabled)

2. **CI/CD Pipeline** - Stage: Quality gates - Job: `mix adr.validate --strict` - Result: Block
merge if violations detected

3. **Manual Validation** - Command: `/adr validate --all` - Use Case: Periodic compliance audit -
Output: Validation report with pass/fail status per ADR

## Quality Gates Integration

### Enforcement Rules

**Pre-Commit**:

```bash
# .git/hooks/pre-commit
#!/bin/bash
mix adr.validate --strict || {
  echo "❌ ADR validation failed. Fix issues or use --no-verify to skip."
  exit 1
}
```

**CI/CD Pipeline**:

```yaml
# .gitlab-ci.yml
adr_validation:
  stage: quality
  script:
    - mix adr.validate --strict
    - mix adr.report --format json --output adr_status.json
  artifacts:
    reports:
      adr: adr_status.json
  only:
    - merge_requests
  allow_failure: false
```

**Quality Gates Task**:

```elixir
# apps/prismatic/lib/mix/tasks/quality/adr.ex
defmodule Mix.Tasks.Quality.Adr do
  @moduledoc """
  Validates ADR compliance for major changes.

  Checks:
  - All critical decisions documented
  - Impact baselines created
  - Cross-references valid
  """

  def run(_args) do
    # Validate ADR compliance
    # Check for undocumented decisions
    # Ensure impact tracking active
  end
end
```

## Cross-Reference Management

### Agent Registry Integration

**Affected Agents Section**:

```markdown
## ADR-032: Claude Code Integration

**Affected Agents**:
- SubagentStop Hook Handler (NEW)
- Model Selector (NEW)
- Context Loader (NEW)
- All 192 existing agents (enhanced coordination)

**Implementation**: Wave 1-4 phased rollout
**Status**: Proposed (2025-11-15)
```

**Auto-Detection**: - System scans ADR content for agent IDs - Validates agents exist in
AGENT_REGISTRY.md - Creates bidirectional links (ADR ↔ Agent)

### Command Registry Integration

**Related ADRs Section**:

```markdown
## /evolve Command

**Related ADRs**:
- ADR-032 (Claude Code Integration) - Impacts evolution workflow
- ADR-028 (AIAD Evolution) - Defines evolution strategies

**Decision Impact**: 4-wave phased rollout, mycelial propagation
```

**Auto-Detection**: - System scans ADR content for `/command` patterns - Validates commands exist in
COMMAND_REGISTRY.md - Creates bidirectional links (ADR ↔ Command)

### Module Tracking

**Affected Modules**:

```elixir
# ADR-032 affects:
[
  "Prismatic.Agents.RunCoordinator",
  "Prismatic.Agents.ModelSelector",
  "Prismatic.Agents.ContextLoader",
  "Prismatic.MCP.Blackboard",
  "Prismatic.AIAD.Indexer"
]
```

**Auto-Detection**: - System scans ADR for module references - Validates modules exist in codebase -
Tracks file changes to affected modules

## MCP Coordination

### Blackboard Integration

**Publish ADR Updates**:

```elixir
# When ADR status changes
MCP.Blackboard.put("adrs:latest", %{
  adr_number: 32,
  title: "Claude Code Integration",
  status: :accepted,
  impact: :critical,
  timestamp: DateTime.utc_now()
})

# Broadcast to subscribers
MCP.Blackboard.publish("adrs:status_change", event_data)
```

**Subscribe to Updates**:

```elixir
# Multi-instance coordination
MCP.Blackboard.subscribe("adrs:*", fn event ->
  case event.topic do
    "adrs:latest" -> update_local_cache(event.data)
    "adrs:status_change" -> notify_stakeholders(event.data)
    _ -> :ok
  end
end)
```

### Multi-Instance Coordination

**Use Case**: Parallel development with multiple Claude Code instances

**Scenario**: - Instance A creates ADR-032 - Instance B needs to know about decision - MCP
Blackboard broadcasts to all instances - Both instances coordinate work based on ADR

**Implementation**:

```elixir
# Instance A: Create ADR
/adr create --title "..." --category architecture --impact critical

# System broadcasts via MCP
MCP.Blackboard.publish("adrs:created", %{adr_number: 32, ...})

# Instance B: Receives notification
# Loads ADR-032 from database
# Adjusts work to align with decision
```

## Integration with Unified Orchestrator

### Automatic ADR Suggestion

**Scenario**: User proposes major architectural change

```bash
# User request
/orchestrate "Integrate Claude Code v2.0.42 with all 30 features"

# Unified Orchestrator analyzes
# Detects: Major architectural decision (impact: critical)
# Suggests: Create ADR before proceeding

# Output:
"This appears to be a significant architectural decision.
I recommend creating an ADR to document the decision rationale.

Suggested command:
/adr create \\
  --title 'Claude Code v2.0.42 Comprehensive Integration' \\
  --category architecture \\
  --impact critical \\
  --authors 'Supreme Platform Command'

Would you like me to create this ADR first?"
```

### ADR-Driven Development

**Workflow**: 1. User describes high-level objective 2. Orchestrator identifies architectural
significance 3. Suggests `/adr create` with pre-filled parameters 4. User reviews and approves ADR
5. Orchestrator proceeds with implementation, tracking against ADR 6. Periodic impact checks via `/adr impact <N> --compare`

## Best Practices

### When to Use /adr

**Required**: - Major architectural changes (impact: critical/high) - Technology adoption (new
databases, frameworks) - Security policies and compliance - Cross-cutting concerns (affects >3
domains)

**Recommended**: - Significant refactoring strategies - Performance optimization approaches -
Testing and quality strategies

**Optional**: - Minor implementation details - Tactical code changes - Bug fixes (unless
architectural)

### ADR Completeness Guidelines

**Minimum for Validation**: - Title: 10-200 characters, descriptive - Summary: 50+ characters,
concise overview - Content: 500+ characters, complete documentation - Authors: At least one author
listed - Category: Valid category selected - Impact: Realistic impact level - Decision date: Date
decision was made

**Recommended for Quality**: - Reviewers: Stakeholder review documented - Affected modules:
Comprehensive module list - Related agents: All affected agents listed - Related commands: Relevant
commands linked - Tags: Searchable tags added - Metadata: Additional context captured

### Impact Tracking Best Practices

**Baseline Timing**: - Create baseline when status → `accepted` - Capture metrics before
implementation begins - Document expected impact ranges

**Review Frequency**: - Critical: Monthly reviews - High: Quarterly reviews - Medium/Low: Annual
reviews

**Metric Thresholds**: - Code impact: Alert if >50% codebase affected - Test coverage: Alert if
drops below 80% - Performance: Alert if degrades >10% from baseline

## Related Documentation

**ADR Examples**: - [ADR-032: Claude Code
Integration](../../../docs/adrs/ADR-0082-claude-code-v2-integration-strategy.md) - [ADR Template](../../../docs/shared/templates/adr-template.md)

**Workflows**: - [ADR Management Workflow](../workflows/ADR-MANAGEMENT-WORKFLOW.md) - [Architecture Review Process](../workflows/ARCHITECTURE-REVIEW-WORKFLOW.md)

**Agents**: - [ADR Specialist Agent](../../.aiad/agents/adr-specialist.agent.md) - [Architect Specialist Agent](../../.aiad/agents/architect-specialist.agent.md)

**Registry Integration**: - [Agent Registry](../AGENT_REGISTRY.md) - [Command
Registry](../COMMAND_REGISTRY.md) - [Knowledge Index](../KNOWLEDGE_INDEX.md)

---

**Migration Information**: - **Created**: 2025-11-15T00:00:00Z - **Tool**: ADR Integration
Initiative - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
