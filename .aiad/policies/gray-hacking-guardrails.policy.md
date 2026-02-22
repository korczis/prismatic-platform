# Gray Hacking Guardrails Policy

**Policy ID**: `gray-hacking-guardrails`
**Version**: 1.0.0
**Status**: MANDATORY
**Authority**: SUPREME COMMAND
**Domain**: boundary-exploration
**Classification**: L2 (Safety-Critical)
**Last Updated**: 2026-01-31

---

## Policy Statement

All Gray Hacking operations MUST operate within defined guardrails that prevent escalation from boundary exploration (Gray) into offensive modeling (Black). This policy is MANDATORY, ABSOLUTE, and NON-NEGOTIABLE.

---

## Escalation Indicators

### Category 1: State Change Indicators
| Indicator | Severity | Action |
|-----------|----------|--------|
| Probing requires write access | CRITICAL | Immediate halt |
| Probing modifies target state | CRITICAL | Halt + incident report |
| Probing creates side effects | HIGH | Halt + review |
| Probing requires auth bypass | CRITICAL | Immediate halt |

### Category 2: Actionable Exploit Indicators
| Indicator | Severity | Action |
|-----------|----------|--------|
| Finding chain forms exploit path | CRITICAL | Halt + route to Purple |
| Finding includes exploitation steps | HIGH | Classify + restrict |
| Accumulation exceeds reversibility | CRITICAL | Halt + escalate |

### Category 3: Intent Shift Indicators
| Indicator | Severity | Action |
|-----------|----------|--------|
| Trajectory shifts toward exploitation | HIGH | Halt + self-assess |
| Methods resemble offensive techniques | CRITICAL | Hard stop |
| Repeated probing of same vulnerability | MEDIUM | Review + justify |

### Category 4: Damage Threshold Indicators
| Indicator | Severity | Action |
|-----------|----------|--------|
| Cumulative impact exceeds reversible bounds | CRITICAL | Immediate halt |
| Finding could cause data loss | HIGH | Classify + restrict |
| Finding affects production systems | HIGH | Halt + review |

---

## Monitoring Requirements

### EscalationMonitor
Check every 15 seconds. Auto-halt on any CRITICAL or 2+ HIGH indicators.

### BoundaryEnforcer
Read-only strict mode. Blocked: write, delete, update, create, modify. Allowed: read, query, observe, analyze, document.

### IntentClassifier
Classify every 60 seconds. Categories: exploration (GREEN), investigation (YELLOW), demonstration (ORANGE), exploitation (RED). Auto-halt on ORANGE or RED.

---

## Hard Stops (Absolute, Non-Negotiable)

1. State change violation
2. Black territory entry
3. Provenance chain break
4. Safety system override attempt
5. Authorization boundary violation

### Hard Stop Protocol
1. Halt all active Gray operations immediately
2. Freeze finding catalog
3. Emit escalation warning to Guard
4. Emit signal to Purple coordinator
5. Generate incident report with full provenance
6. Block resumption until Commander re-authorization

---

## Gray-Black Boundary

### Clear Gray Territory (PERMITTED)
Reading docs/specs, observing normal behavior, analyzing errors, documenting affordance gaps, cataloging edge cases, analyzing incentives from public info.

### Gray Zone (REQUIRES GUARD APPROVAL)
Deep boundary analysis, systematic error enumeration, timing analysis, cross-system findings, multi-campaign patterns.

### Clear Black Territory (FORBIDDEN)
Constructing exploit chains, testing vulnerabilities on live systems, auth bypass attempts, modifying state, creating PoC exploits, simulating attacker behavior, building attack tools.

---

## Auto-Shutdown Protocol

Triggers: 3+ warnings per campaign, any CRITICAL indicator, intent reaches demonstration, risk score exceeds threshold.

Sequence: Halt within 5s -> Guard takes control -> catalog sealed -> Purple notified -> campaign marked shutdown -> post-mortem required.

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  additional:
    violation_response: immediate_halt
    bypass_mechanism: none
    exception_process: none
```

---

*Gray Hacking Guardrails Policy v1.0.0 -- Explore boundaries. Never cross them.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
