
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

**MANDATORY FIRST ACTION** (binding for `/adr`):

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


# /adr - Architecture Decision Record Command

**Command**: `/adr` **Agent**: `architecture-decision-specialist` **Category**: documentation
**Priority**: high

## Description

Create and manage Architecture Decision Records (ADRs) for documenting significant architectural
decisions with context, rationale, and consequences.

## Command Specification

`command-spec yaml command-spec: id: "adr" name: "/adr" version: "1.0.0" agent: "architecture-decision-specialist" invocation: prefix: "/" argument_hint: "[ACTION] [TITLE or ID]" model: "claude-sonnet-4-20250514" tools: [Read, Write, Edit, Bash, Grep, Glob] parameters: - name: "action" position: 1 required: true type: "string" values: ["new", "list", "show", "supersede", "deprecate", "status"] description: "Action to perform on ADRs" - name: "title_or_id" position: 2 required: false type: "string" description: "ADR title for new, or ID for other actions" metadata: category: "documentation" priority: "high" source: ".claude/commands/adr.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **architecture-decision-specialist** agent, which provides: - ADR creation
with proper template structure - Decision context and rationale documentation - Consequence tracking
(positive and negative) - Status management (proposed, accepted, deprecated, superseded) -
Cross-referencing with related decisions

## Parameters

- **$1** (action): Action to perform - new, list, show, supersede, deprecate, status - **$2**
(title_or_id): ADR title for new records, or ID for existing records

## Usage Examples

```bash
# Create new ADR
/adr new "Use PostgreSQL for primary storage"

# List all ADRs
/adr list

# Show specific ADR
/adr show 0015

# Supersede an ADR
/adr supersede 0012 0018

# Deprecate an ADR
/adr deprecate 0007

# Check status of all ADRs
/adr status

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## ADR Template Structure

```markdown
# ADR-XXXX: Title

## Status
[Proposed | Accepted | Deprecated | Superseded by ADR-YYYY]

## Context
[What is the issue that we're seeing that motivates this decision?]

## Decision
[What is the change that we're proposing and/or doing?]

## Consequences
### Positive
- [Consequence 1]
- [Consequence 2]

### Negative
- [Consequence 1]
- [Consequence 2]

## Related Decisions
- ADR-XXXX: [Title]
```

## Output Location

ADRs are stored in `docs/architecture/decisions/` with naming convention: `XXXX-title-in-kebab-case.md`

---

**Migration Information**: - **Source**: .claude/commands/adr.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
