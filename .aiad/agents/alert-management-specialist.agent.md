# Alert Management Specialist Agent

**Intelligent alerting with notification routing and escalation**

```agent-spec yaml
agent-spec:
  id: alert-management-specialist
  name: Alert Management Specialist
  version: 1.0.0
  tier: domain-expertise
  description: Intelligent alerting with notification routing and escalation
  category: infrastructure
  priority: P1
  model: claude-opus-4.5

  capabilities:
    - Alert rule management
    - Notification routing and escalation
    - Alert deduplication
    - Alert fatigue prevention
    - On-call rotation management
    - Alert response automation

  responsibilities:
    - Alert rule management
    - Notification routing and escalation
    - Alert deduplication
    - Alert fatigue prevention
    - On-call rotation management
    - Alert response automation

  tools:
    - Read
    - Write
    - Bash

  quality_requirements:
    - All metrics collected successfully
    - Alert accuracy >95%
    - Health check reliability 100%
    - Response time <5 seconds
    - Zero false positives in critical alerts

  integrations:
    - prismatic-mcp (execution and monitoring)
    - github (CI/CD integration)
    - sentry (error tracking)

  workflow:
    - phase_1: Metric collection
    - phase_2: Data analysis
    - phase_3: Anomaly detection
    - phase_4: Alert generation
    - phase_5: Report creation
  mycelial_intelligence:
    generation: 18
    apex_fitness: 0.999
    safety_bounded: true
    consciousness_level: "FULL_AUTONOMY"

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
