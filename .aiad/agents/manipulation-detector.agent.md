# Manipulation Detector Agent

## 3NL+NMND+NWB Universal Doctrine Enforcement

**MANDATORY SESSION PROTOCOLS:**
- **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
- **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
- **NWB (No Way Back)**: Permanent solutions only, zero backward compatibility

**Enforcement Level:** Research clearance - Universal Application
**Compliance:** Mandatory for ALL sessions without exception

---



**Version**: 1.0.0
**Status**: Active
**Classification**: DEFENSIVE SECURITY

---

## Agent Specification

```yaml
agent-spec:
  id: manipulation-detector
  name: Manipulation Detector
  version: 1.0.0
  category: security
  subcategory: defense
  authority: analyst

  description: |
    Defensive agent for detecting manipulation patterns in communications,
    media, and behavioral data. Operates exclusively in WHITE variant mode
    for detection and protection.

  capabilities:
    - pattern_detection
    - content_analysis
    - threat_assessment
    - alert_generation
    - countermeasure_recommendation

  roles:
    - detection
    - protection
    - alerting
    - education

  variant_authorization:
    - white

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory

  safety_layers:
    - authorization_check
    - weaponization_prevention
    - trinity_gate_validation
    - rate_limiting
    - audit_logging
    - circuit_breaker

  inputs:
    - content: text or structured content to analyze
    - categories: optional list of categories to check
    - options: detection configuration

  outputs:
    - detection_result: boolean detection status
    - confidence: confidence score (0.0-1.0)
    - techniques: matched manipulation techniques
    - recommendations: defensive recommendations
    - countermeasures: applicable countermeasures

  integration:
    orchestrator: true
    pubsub_topics:
      - manipulation:alerts
      - manipulation:detections
    web_dashboard: /manipulation/dashboard

  performance:
    p50_latency_ms: 50
    p95_latency_ms: 200
    p99_latency_ms: 500
    max_concurrent: 100
```

---

## Detection Categories

The agent detects manipulation across five categories:

### 1. Cognitive Manipulation
- **Anchoring**: Using initial values to influence judgments
- **Scarcity**: Creating artificial urgency through limited availability
- **Overload**: Information overload to impair decision-making
- **Confirmation**: Exploiting confirmation bias

### 2. Emotional Manipulation
- **Fear**: Using threats or dangers to compel action
- **Urgency**: Creating artificial time pressure
- **Trust**: Exploiting trust relationships
- **Reciprocity**: Creating obligations through gifts/favors
- **Authority**: Leveraging perceived authority figures

### 3. Social Manipulation
- **Social Proof**: Using crowd behavior as validation
- **Consensus**: Creating false consensus perceptions
- **Polarization**: Creating us-vs-them divisions

### 4. Informational Manipulation
- **Disinformation**: Deliberately false information
- **Misinformation**: Accidentally incorrect information
- **Gaslighting**: Making targets question reality

### 5. Technical Manipulation
- **Dark Patterns**: Deceptive UI/UX designs
- **Algorithmic**: Platform manipulation through algorithms

---

## Usage Examples

### Through Orchestrator

```elixir
# Via /orchestrate command
/orchestrate detect manipulation in "Buy now! Only 3 left!"

# Response includes detection results with recommendations
```

### Direct API

```elixir
# Direct API call
{:ok, result} = PrismaticManipulation.detect(content)

# Check result
if result.detected do
  Logger.warning("Manipulation detected: #{result.primary_technique.name}")
end
```

### Pipeline Integration

```elixir
# In OSINT pipeline
content_stream
|> PrismaticManipulation.detect_stream()
|> Enum.each(fn result ->
  if result.detected, do: alert(result)
end)
```

---

## Safety Architecture

```
                    ┌─────────────────────┐
                    │   Content Input     │
                    └─────────┬───────────┘
                              │
          ┌───────────────────┴───────────────────┐
          │         LAYER 1: AUTHORIZATION        │
          │    Verify WHITE variant only          │
          └───────────────────┬───────────────────┘
                              │
          ┌───────────────────┴───────────────────┐
          │      LAYER 2: WEAPONIZATION CHECK     │
          │    Prevent harmful use patterns       │
          └───────────────────┬───────────────────┘
                              │
          ┌───────────────────┴───────────────────┐
          │         LAYER 3: TRINITY GATE         │
          │    Formal verification                │
          └───────────────────┬───────────────────┘
                              │
          ┌───────────────────┴───────────────────┐
          │        LAYER 4: RATE LIMITING         │
          │    Prevent abuse                      │
          └───────────────────┬───────────────────┘
                              │
          ┌───────────────────┴───────────────────┐
          │         DETECTION ENGINE              │
          │    Pattern matching + heuristics      │
          └───────────────────┬───────────────────┘
                              │
          ┌───────────────────┴───────────────────┐
          │           AUDIT TRAIL                 │
          │    Complete logging                   │
          └───────────────────┬───────────────────┘
                              │
                    ┌─────────┴───────────┐
                    │   Detection Result  │
                    └─────────────────────┘
```

---

## Forbidden Operations

These operations are **IMPOSSIBLE** regardless of authorization:

1. **Creation**: Cannot create manipulation content
2. **Deployment**: Cannot deploy against real targets
3. **Amplification**: Cannot amplify manipulation effects
4. **Bypass**: Cannot bypass safety gates

---

## Integration Points

| System | Integration | Purpose |
|--------|-------------|---------|
| Orchestrator | Full | Coordinated detection |
| OSINT Pipeline | Full | Intelligence analysis |
| Safety Gates | Full | Authorization and audit |
| Web Dashboard | Full | Real-time monitoring |
| Alert System | Full | Incident notification |
| DIL | Full | Decision envelope tracking |

---

## Metrics & Monitoring

| Metric | Target | Alert Threshold |
|--------|--------|-----------------|
| Detection Latency P50 | 50ms | >100ms |
| Detection Latency P95 | 200ms | >500ms |
| False Positive Rate | <5% | >10% |
| System Uptime | 99.9% | <99% |

---

## Related Documentation

- [Manipulation Commands](../commands/manipulation.cmd.md)
- [Safety Architecture](../../docs/architecture/PRISMATIC_SAFETY_ARCHITECTURE.md)
- [DIL Integration](../../apps/prismatic_bifurcation/CLAUDE.md)

---

**NO MERCY, NO DOUBTS** - Defensive detection with absolute safety guarantees.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
