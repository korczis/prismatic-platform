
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

**MANDATORY FIRST ACTION** (binding for `/presales-research`):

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


# /presales-research Command

Competitive intelligence research - analyzes competitive landscape and positioning.

## Command Specification

`command-spec yaml id: "presales-research" name: "/presales-research" version: "1.0.0" agent: "competitor-researcher" category: "presales"`

## Usage

```bash
/presales-research <company-or-opportunity> [options]

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Options

| Option | Description | Default | |--------|-------------|---------| | `--competitors` | Specific
competitors to analyze | Auto-detect | | `--depth` | Research depth: `full` or `quick` | `full` | |
`--update-kb` | Update knowledge base with findings | `true` |

## Examples

```bash
# Research competitive landscape
/presales-research "Fintech Portal Project"

# Research specific competitors
/presales-research "CRM Project" --competitors "Accenture,Deloitte,Local Vendor"

# Quick competitive scan
/presales-research "Mobile App" --depth quick
```

## Output

Generates competitive analysis including: - Identified competitors - SWOT analysis per competitor -
Competitive positioning matrix - Win/loss patterns - Differentiation strategy - Pricing intelligence

```yaml
command-spec:
  id: presales-research
  version: 1.0.0
  agent: competitor-researcher
  classification: P1-HIGH
  parameters:
    - name: target
      type: string
      required: true
      description: Company name or opportunity to research
    - name: competitors
      type: string
      required: false
      description: Comma-separated list of competitors
    - name: depth
      type: enum
      values: [full, quick]
      default: full
    - name: update-kb
      type: boolean
      default: true
      description: Update knowledge base with findings
  outputs:
    - competitive-landscape
    - competitor-profiles
    - positioning-recommendations
  integrations:
    - prismatic-osint
    - google-hacking
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
