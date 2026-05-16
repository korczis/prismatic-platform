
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

**MANDATORY FIRST ACTION** (binding for `/presales-assess`):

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


# /presales-assess Command

Technical assessment - evaluates technical fit, complexity, and resource requirements.

## Command Specification

`command-spec yaml id: "presales-assess" name: "/presales-assess" version: "1.0.0" agent: "technical-assessor" category: "presales"`

## Usage

```bash
/presales-assess <opportunity> [options]

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Options

| Option | Description | Default | |--------|-------------|---------| | `--focus` | Focus areas
(comma-separated) | `all` | | `--depth` | Assessment depth: `full` or `quick` | `full` | |
`--include-estimate` | Include effort estimation | `true` |

## Focus Areas

- `architecture` - Solution architecture assessment - `technology` - Technology stack fit -
  `complexity` - Complexity scoring - `resources` - Team and resource planning - `risks` - Technical
  risk assessment - `all` - Complete assessment

## Examples

```bash
# Full technical assessment
/presales-assess "Enterprise Integration Project"

# Focus on architecture and risks
/presales-assess "Legacy Migration" --focus architecture,risks

# Quick technical scan
/presales-assess "Small Web App" --depth quick
```

## Output

Generates technical assessment including: - Technical fit score (0-100) - Complexity scoring -
Architecture recommendation - Resource estimation - Risk assessment - Team composition
recommendation

```yaml
command-spec:
  id: presales-assess
  version: 1.0.0
  agent: technical-assessor
  classification: P1-HIGH
  parameters:
    - name: opportunity
      type: string
      required: true
      description: Opportunity name or case ID
    - name: focus
      type: string
      default: all
      description: Comma-separated focus areas
    - name: depth
      type: enum
      values: [full, quick]
      default: full
    - name: include-estimate
      type: boolean
      default: true
  outputs:
    - technical-assessment
    - architecture-recommendation
    - resource-estimate
    - risk-matrix
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
