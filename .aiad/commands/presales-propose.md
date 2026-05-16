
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

**MANDATORY FIRST ACTION** (binding for `/presales-propose`):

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


# /presales-propose Command

Proposal generation - creates client-ready proposals and documents.

## Command Specification

`command-spec yaml id: "presales-propose" name: "/presales-propose" version: "1.0.0" agent: "proposal-writer" category: "presales"`

## Usage

```bash
/presales-propose <opportunity> [options]

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Options

| Option | Description | Default | |--------|-------------|---------| | `--type` | Document type |
`proposal` | | `--tone` | Writing tone | `formal` | | `--format` | Output format | `md` | |
`--template` | Template to use | Auto-select |

## Document Types

- `proposal` - Full proposal document - `summary` - Executive summary (1-2 pages) - `technical` -
  Technical proposal - `deck` - Presentation deck content - `email` - Follow-up email templates

## Examples

```bash
# Generate full proposal
/presales-propose "Enterprise CRM"

# Executive summary only
/presales-propose "Web Portal" --type summary

# Technical proposal in PDF
/presales-propose "AI Integration" --type technical --format pdf

# Presentation deck content
/presales-propose "Mobile App" --type deck
```

## Output

Generates documents including: - Complete proposal with all sections - Executive summary - Technical
approach - Timeline and milestones - Investment details - Next steps - Review checklist

```yaml
command-spec:
  id: presales-propose
  version: 1.0.0
  agent: proposal-writer
  classification: P1-HIGH
  parameters:
    - name: opportunity
      type: string
      required: true
      description: Opportunity name or case ID
    - name: type
      type: enum
      values: [proposal, summary, technical, deck, email]
      default: proposal
    - name: tone
      type: enum
      values: [formal, conversational]
      default: formal
    - name: format
      type: enum
      values: [md, pdf, docx, html]
      default: md
    - name: template
      type: string
      required: false
      description: Custom template to use
  outputs:
    - proposal-document
    - executive-summary
    - review-checklist
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
