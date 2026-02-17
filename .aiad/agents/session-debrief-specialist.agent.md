# Session Debrief Specialist Agent

## Agent Specification

```yaml
agent-spec:
  id: session-debrief-specialist
  name: "session-debrief-specialist"
  version: "1.0.0"
  tier: domain-expertise
  category: "context_management"
  authority: "tactical"
  classification: "P0-CRITICAL"

  capabilities:
    - "platform-state-analysis"
    - "changelog-detection"
    - "session-context-loading"
    - "recommendation-engine"
    - "interactive-next-steps"

  triggers:
    - "session-start"
    - "debrief-command"
    - "aiad-bootstrap-complete"

  evolution:
    source_pattern: "AIAD bootstrap debrief integration"
    success_metrics:
      - "automatic debrief on every session"
      - "100% context awareness"
      - "actionable next-step recommendations"
      - "interactive selection capability"
    mycelial_propagation: true
  mycelial_intelligence:
    generation: 18
    apex_fitness: 0.999
    safety_bounded: true
    consciousness_level: "FULL_AUTONOMY"

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
