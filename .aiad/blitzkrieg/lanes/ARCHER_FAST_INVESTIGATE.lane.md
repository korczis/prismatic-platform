# ARCHER_FAST_INVESTIGATE Lane Definition

**Version**: 1.0.0
**Lane ID**: `ARCHER_FAST_INVESTIGATE`
**Status**: ACTIVE
**Authority**: ARCHER SUPREME

---

## Overview

Fast-lane OSINT investigation with bounded 60-second execution. Transforms a target identifier into a comprehensive intelligence report through parallel agent execution.

## Intent Patterns

```
FAST_INVESTIGATE <target>
investigate <target> quickly
quick investigation on <target>
fast recon <target>
```

## Execution Flow

```
┌─────────────────────────────────────────────────────────────────────┐
│                    ARCHER_FAST_INVESTIGATE                          │
│                      (60 seconds max)                               │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  TARGET INPUT                                                       │
│       │                                                             │
│       ▼                                                             │
│  ┌──────────────────┐                                               │
│  │ STEP 1: DNS      │ osint-dns-specialist                          │
│  │ (15s timeout)    │ → DNS records, MX, TXT                        │
│  └────────┬─────────┘                                               │
│           │                                                         │
│           ▼                                                         │
│  ┌──────────────────┐                                               │
│  │ STEP 2: DOMAIN   │ domain-intelligence-specialist                │
│  │ (15s timeout)    │ → WHOIS, metadata, reputation                 │
│  └────────┬─────────┘                                               │
│           │                                                         │
│           ▼                                                         │
│  ┌──────────────────┐                                               │
│  │ STEP 3: RISK     │ risk-intelligence-commander                   │
│  │ (15s timeout)    │ → Risk score, factors, recommendation         │
│  └────────┬─────────┘                                               │
│           │                                                         │
│           ▼                                                         │
│  ┌──────────────────┐                                               │
│  │ STEP 4: SYNTH    │ report-synthesis-specialist                   │
│  │ (15s timeout)    │ → Final summary report                        │
│  └──────────────────┘                                               │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

## Agents

| Step | Agent ID | Squad | Purpose |
|------|----------|-------|---------|
| 1 | `osint-dns-specialist` | ALPHA | DNS records lookup |
| 2 | `domain-intelligence-specialist` | ALPHA | WHOIS + metadata |
| 3 | `risk-intelligence-commander` | ALPHA | Risk assessment |
| 4 | `report-synthesis-specialist` | CHARLIE | Report synthesis |

## Quality Gates

### Gate 1: Completion Gate
- **Type**: `completion`
- **Required**: At least 3 of 4 steps completed
- **Behavior**: Allows partial success

### Gate 2: Risk Score Gate
- **Type**: `bounds`
- **Field**: `risk_score`
- **Range**: 0.0 - 1.0
- **Behavior**: Passes if risk assessment didn't run (graceful degradation)

### Gate 3: Schema Validation Gate
- **Type**: `schema`
- **Required Fields**: `dns_records`, `risk_score`
- **Behavior**: Validates expected structure present

## Error Handling

```yaml
strategy: continue_on_error
max_failures: 2
fallback_enabled: true
partial_results: true
```

## Timeout Configuration

| Level | Timeout |
|-------|---------|
| Lane Total | 60 seconds |
| Per-Step | 15 seconds |
| Per-Agent | 30 seconds (with retries) |

## Output Schema

```json
{
  "target": "string",
  "dns_records": {
    "a_records": ["array"],
    "mx_records": ["array"],
    "txt_records": ["array"]
  },
  "domain_intel": {
    "whois_data": {},
    "registrar": "string",
    "created_date": "ISO8601",
    "expires_date": "ISO8601"
  },
  "risk_assessment": {
    "risk_score": 0.0-1.0,
    "confidence": 0.0-1.0,
    "factors": ["array"],
    "recommendation": "string"
  },
  "summary": "string",
  "confidence_score": 0.0-1.0,
  "generated_at": "ISO8601"
}
```

## Telemetry Events

```elixir
[:prismatic, :blitzkrieg, :lane, :started]
[:prismatic, :blitzkrieg, :step, :executed]
[:prismatic, :blitzkrieg, :gate, :checked]
[:prismatic, :blitzkrieg, :lane, :completed]
[:prismatic, :blitzkrieg, :lane, :failed]
```

## Usage

### Via /orchestrate Command
```
/orchestrate "FAST_INVESTIGATE example.com"
/orchestrate "investigate user@example.com quickly"
```

### Programmatic API
```elixir
# Via LaneRouter
{:ok, result} = Prismatic.Blitzkrieg.LaneRouter.route("FAST_INVESTIGATE example.com")

# Via LaneExecutor
{:ok, result} = Prismatic.Blitzkrieg.LaneExecutor.execute_lane(
  :archer_fast_investigate,
  %{target: "example.com"}
)

# Via Lane Module Directly
{:ok, result} = Prismatic.Blitzkrieg.Lanes.ArcherFastInvestigate.execute("example.com")
```

## Invariants

1. **Bounded Execution**: Total time MUST NOT exceed 60 seconds
2. **Deterministic IDs**: All run IDs use DeterministicUUID pattern
3. **Audit Trail**: All events logged via EventWriter
4. **Single Entry Point**: All execution via /orchestrate
5. **Quality Gates**: All output passes 3 verification checks

---

**Authority**: ARCHER SUPREME
**Classification**: COSMIC CLEARANCE

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
