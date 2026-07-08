# OSINT Hypothesis MVP Documentation

## Overview

The Prismatic Weak Signal Engine is a hypothesis-driven OSINT system that resists belief and embraces uncertainty. It does NOT output truths - it outputs epistemic states.

## Philosophy

> **"You are NOT building an OSINT tool. You are building a machine that resists belief."**

### Core Principles

1. **Tool outputs are WEAK SIGNALS** with trust ≈ 0
2. **Contradictions are GOOD** - they reveal uncertainty
3. **Death of a hypothesis is SUCCESS** - falsification is valuable
4. **Trinity Gate NEVER approves** - only: hold | drop | escalate
5. **No conclusions** - only epistemic states

## Quick Start

```bash
# 1. Setup tools
direnv allow
./scripts/bootstrap_osint_tools.sh

# 2. Run investigation
mix prismatic.osint.mvp --tenant t1 --case c42 --target domain#example.com --verbose

# 3. Interpret results (epistemic uncertainty, not truth)
```

## Hypothesis Types

| Type | Description | Example |
|------|-------------|---------|
| `:existence` | Does this entity exist? | "Does domain#example.com resolve?" |
| `:identity` | Is this entity who they claim? | "Who owns domain#example.com?" |
| `:relation` | Relationship between entities | "Is A related to B?" |
| `:control` | Control relationship | "Does A control B?" |
| `:behavior` | Behavioral pattern | "Does entity exhibit behavior X?" |
| `:risk` | Risk assessment | "Is there a risk associated with X?" |

## Hypothesis DSL

### Format

```
H{id=H-001,type=existence,subject=domain#example.com}:
  resolves(domain#example.com)?
  "Is this domain alive now?"
  @tenant=t1,case=c42,ttl=7d
```

### Components

- **Header** `H{...}:` - Hypothesis metadata
  - `id` - Unique identifier (auto-generated if omitted)
  - `type` - Hypothesis type (existence, identity, etc.)
  - `subject` - Entity reference (format: `type#value`)

- **Predicate** - Testable claim ending with `?`

- **Description** - Human-readable explanation in quotes

- **Annotations** `@key=value,...` - Metadata
  - `tenant` - Tenant identifier (required)
  - `case` - Case identifier (required)
  - `ttl` - Time-to-live (e.g., `7d`, `24h`, `30m`)

## Evidence Model

### Format

```
E{for=H-001,source=httpx,ts=2025-12-16T10:00:00Z}: http_ok(domain#example.com) !parsed
```

### Fields

- `for` - Reference to hypothesis
- `source` - Tool that produced this data
- `ts` - Timestamp
- `!parsed` / `!raw` / `!failed` - Parse status

### Key Concept

Every piece of evidence has:
- `trust ≈ 0` - Never fully trust tool output
- `supports` - Boolean or nil (supports/refutes/unknown)
- `parse_status` - raw | parsed | failed

## Conflict Model

### Format

```
C{for=H-001}: contradicts(E-101,E-102)
```

### Conflict Types

- `:direct` - Direct contradiction
- `:temporal` - Time-based conflict
- `:source` - Source disagreement
- `:logical` - Logical inconsistency

### Why Conflicts are Good

Conflicts reveal uncertainty. A hypothesis with no conflicts is suspicious - it may indicate insufficient evidence, not truth.

## Trinity Gate

### Philosophy

The Trinity Gate NEVER outputs:
- "approved"
- "true"
- "validated"
- "confirmed"

ONLY:
- `:hold` - Needs more investigation
- `:drop` - Falsified (SUCCESS!)
- `:escalate` - Requires human review

### Layers

| Layer | Purpose | Implementation |
|-------|---------|----------------|
| **Kuzu** | Structural constraints | Graph-based validation |
| **Prolog** | Logical constraints | Rule-based inference |
| **Lean** | Formal constraints | Proof-based verification |

### Gate Result Format

```
G{for=H-001,layer=prolog}: hold(reason="inconsistent ownership rules")
```

## Epistemic States

### State Machine

```
seeded → accumulating → conflicted → held → escalated
                    ↘           ↘         ↘         ↘
                      dropped     dropped   dropped   dropped
                      archived    archived  archived  archived
```

### States

| State | Description |
|-------|-------------|
| `:seeded` | Hypothesis created, no evidence |
| `:accumulating` | Evidence being gathered |
| `:conflicted` | Contradictory evidence exists |
| `:held` | Trinity Gate put on hold |
| `:escalated` | Requires human review |
| `:dropped` | Falsified (SUCCESS!) |
| `:archived` | TTL expired or closed |

### Terminal States

`:dropped` and `:archived` are terminal - no further transitions.

## Tool Integration

### Tool Availability

Tools may be unavailable. This is NOT a failure - it's a valid epistemic signal.

```elixir
case Resolver.resolve("httpx") do
  {:ok, path} ->
    # Tool available, run it

  {:tool_unavailable, signal} ->
    # Create evidence about tool unavailability
    Evidence.tool_unavailable(hypothesis_id, "httpx", "1.6.9", signal.hint)
end
```

### Tool Status Signal

```json
{
  "type": "tool_unavailable",
  "tool": "httpx",
  "required_version": "1.6.9",
  "hint": "Run ./scripts/bootstrap_osint_tools.sh"
}
```

## Storage & Replay

### Deterministic Replay

All operations are logged for deterministic replay:

1. Hypothesis creation
2. Evidence collection (with timestamps)
3. Conflict detection
4. Gate evaluations
5. State transitions

### Tables (Ecto)

- `hypotheses` - Hypothesis records
- `evidence` - Evidence items
- `conflicts` - Conflict records
- `gate_results` - Trinity Gate outputs
- `state_transitions` - State change log

## API Reference

### Hypothesis

```elixir
# Create
Hypothesis.new(:existence, "domain#example.com",
  tenant_id: "t1",
  case_id: "c42",
  predicate: "resolves(domain#example.com)?",
  ttl_days: 7
)

# Transition
Hypothesis.transition(hypothesis, :accumulating)

# Check expiration
Hypothesis.expired?(hypothesis)
```

### Evidence

```elixir
# Create from tool output
Evidence.new(hypothesis_id, "httpx", raw_output,
  parsed_data: %{status: 200},
  supports: true,
  trust: 0.1
)

# Tool unavailable
Evidence.tool_unavailable(hypothesis_id, "amass", "4.2.0", "run bootstrap")
```

### Trinity Gate

```elixir
# Evaluate
Gate.evaluate(%{
  hypothesis: hypothesis,
  evidence: evidence_list,
  conflicts: conflict_list
})
# => %{kuzu: result, prolog: result, lean: result, aggregate: :hold}
```

### Lifecycle Engine

```elixir
# Process evidence
Lifecycle.process_evidence(hypothesis, evidence, conflicts)

# Evaluate gate
Lifecycle.evaluate_gate(hypothesis, evidence, conflicts)

# Drop hypothesis
Lifecycle.drop(hypothesis, "Falsified by evidence")
```

## CLI Usage

```bash
# Basic investigation
mix prismatic.osint.mvp --tenant t1 --case c42 --target domain#example.com

# Verbose output
mix prismatic.osint.mvp -t t1 -c c42 --target domain#example.com --verbose

# Different target types
mix prismatic.osint.mvp -t t1 -c c42 --target email#john@example.com
mix prismatic.osint.mvp -t t1 -c c42 --target ip#192.168.1.1
mix prismatic.osint.mvp -t t1 -c c42 --target username#johndoe
```

## Output Interpretation

### Sample Output

```
============================================================
PRISMATIC OSINT MVP RUNNER
============================================================
Tenant: t1
Case: c42
Target: domain#example.com
------------------------------------------------------------

📦 TOOL AVAILABILITY
----------------------------------------
  ✅ httpx
  ✅ jq
  ❌ theHarvester

  Available: 15/25
  Unavailable: 10/25

🎯 HYPOTHESIS GENERATION
----------------------------------------
  📌 H-abc123 [existence] domain#example.com
     "Does this domain resolve to an IP?"
  📌 H-def456 [existence] http#example.com
     "Does this domain respond to HTTP?"

🔍 EVIDENCE COLLECTION
----------------------------------------
  ✓ httpx: http_responds(domain#example.com)
  ⚠ theHarvester: unavailable

🚪 TRINITY GATE EVALUATION
----------------------------------------
  H-abc123:
    Kuzu: hold
    Prolog: hold
    Lean: hold
    → Aggregate: hold

============================================================
📊 EPISTEMIC SUMMARY
============================================================

Hypotheses: 3
Evidence items: 8
Conflicts: 0

State distribution:
  held: 3

Gate decisions:
  hold: 3

⚠️  Remember: This is EPISTEMIC UNCERTAINTY, not truth.
============================================================
```

### What This Means

- **Hold** = We don't know yet. More investigation needed.
- **Drop** = Hypothesis falsified. This is SUCCESS.
- **Escalate** = Too complex for automation. Human required.

### What This Does NOT Mean

- "The domain exists" - We only know our tools detected something
- "The domain is safe" - We only know our tools didn't detect threats
- "The investigation is complete" - It's never complete, only paused

## Best Practices

1. **Never trust a single tool** - Cross-reference with multiple sources
2. **Welcome conflicts** - They indicate you're actually investigating
3. **Be suspicious of certainty** - High confidence often means insufficient data
4. **Document assumptions** - Future you will thank you
5. **Respect TTL** - Stale hypotheses decay for a reason

## Related Documentation

- [Tool Installation Guide](osint_tools_install.md)
- [Trinity Gate Architecture](architecture/trinity_gate.md)
- [Nabla Philosophy](../apps/prismatic/priv/prompts/general/nabla.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
