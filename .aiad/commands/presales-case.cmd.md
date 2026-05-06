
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

**MANDATORY FIRST ACTION** (binding for `/presales-case`):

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


# /presales-case Command

Case management - create, list, update, and manage presales cases.

## Command Specification

`command-spec yaml id: "presales-case" name: "/presales-case" version: "1.0.0" agent: "presales-coordinator" category: "presales"`

## Usage

```bash
/presales-case <action> [options]

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Actions

| Action | Description | |--------|-------------| | `create` | Create new case structure | | `list`
| List all cases | | `status` | Show case status | | `update` | Update case metadata | | `close` |
Close case with outcome | | `archive` | Archive completed case |

## Examples

```bash
# Create new case
/presales-case create "Fintech Portal" --client "Tech Corp" --industry fintech

# List all active cases
/presales-case list --status active

# Show case status
/presales-case status fintech-portal

# Update case metadata
/presales-case update fintech-portal --status proposal-sent

# Close case with outcome
/presales-case close fintech-portal --outcome won --value 150000

# Archive case
/presales-case archive fintech-portal
```

## Case Structure

```
cases/YYYY/QX/{case-slug}/
├── README.md              # Case overview
├── _metadata.yaml         # Structured metadata
├── _links.yaml            # Cross-references
├── 01-inputs/             # Original documents
├── 02-analysis/           # Assessment files
├── 03-research/           # Competitive intel
├── 04-pricing/            # Pricing strategy
├── 05-proposals/          # Client deliverables
├── 06-communications/     # Email/meeting notes
├── 07-contracts/          # Legal documents
└── 08-outcome/            # Win/loss analysis
```

## Output

For `status` action:

```markdown
# Case Status: {Case Name}

**Case ID**: [id]
**Client**: [client]
**Status**: [status]
**Created**: [date]
**Updated**: [date]

## Progress
- [x] Initial Assessment
- [x] Technical Assessment
- [x] Competitive Research
- [ ] Pricing Strategy
- [ ] Proposal Draft

## Key Metrics
- Opportunity Score: XX/100
- Technical Fit: XX/100
- Estimated Value: $XXX,XXX
```

```yaml
command-spec:
  id: presales-case
  version: 1.0.0
  agent: presales-coordinator
  classification: P1-HIGH
  parameters:
    - name: action
      type: enum
      values: [create, list, status, update, close, archive]
      required: true
    - name: case-id
      type: string
      required: false
      description: Case ID (for status/update/close/archive)
    - name: client
      type: string
      required: false
    - name: industry
      type: string
      required: false
    - name: status
      type: string
      required: false
    - name: outcome
      type: enum
      values: [won, lost, no-decision]
      required: false
    - name: value
      type: number
      required: false
  outputs:
    - case-structure
    - case-status
    - case-list
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
