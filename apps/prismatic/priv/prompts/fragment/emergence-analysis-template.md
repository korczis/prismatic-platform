+++
title = "Emergence Analysis Template"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "agent"]
source = ".claude/fragments"
source_file = ".claude/fragments/emergence-analysis-template.md"
provider = "any"
variables = ["company_name", "customization_notes", "domain_name", "integration_target", "ip_address", "person_name", "risk_threshold", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 2729
use_cases = ["Code snippet integration", "Reusable component", "Risk assessment", "Data visualization"]
related_prompts = ["propagation-report-template", "mycelial-pattern-template", "investigation-patterns", "investigation-methodology-detailed", "cross-pollination-matrix"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

**Category**: Emergence Detection & Analysis
**Version**: 1.0.0
**Domain**: Mycelial Network Intelligence

---

## Analysis Header

```yaml
emergence_analysis:
  id: "emergence-{timestamp}-{detection_id}"
  type: "emergence_analysis"
  generated_at: "{iso8601_timestamp}"
  generated_by: "{agent_id}"

  detection:
    id: "{detection_id}"
    detected_at: "{timestamp}"
    confirmed_at: "{timestamp}"
    confidence: {score}

  classification:
    type: "{emergence_type}"
    category: "{category}"
    significance: "critical | high | medium | low"
    novelty: "novel | variant | recurrence"
```

---

## Emergence Types Reference

### Type Classifications

| Type | Description | Participant Threshold | Impact Potential |
|------|-------------|----------------------|------------------|
| **collective_decision_making** | Multiple agents converging on common solution | >= 5 agents | High |
| **swarm_coordination** | Spontaneous coordinated behavior | >= 10 agents | Very High |
| **self_organization** | Structural reorganization without central control | >= 8 patterns | High |
| **phase_transition** | Qualitative shift in system behavior | >= 3 signals | Critical |
| **pattern_crystallization** | Spontaneous pattern stabilization | >= 5 patterns | Medium |
| **emergent_optimization** | System-wide efficiency improvement | >= 20% improvement | High |

---

## Detection Evidence Section

### Signal Analysis

```yaml
signals_detected:
  - signal_id: "{id}"
    type: "{signal_type}"
    source: "{source_domain}"
    timestamp: "{iso8601}"
    strength: {0.0-1.0}
    metadata:
      key1: value1
      key2: value2

  - signal_id: "{id}"
    type: "{signal_type}"
    source: "{source_domain}"
    timestamp: "{iso8601}"
    strength: {0.0-1.0}
```

### Correlation Matrix

```
            Signal_1  Signal_2  Signal_3  Signal_4
Signal_1      1.00      0.87      0.45      0.92
Signal_2      0.87      1.00      0.56      0.81
Signal_3      0.45      0.56      1.00      0.43
Signal_4      0.92      0.81      0.43      1.00

Clustering Coefficient: 0.78
Synchronization Index: 0.85
```

### Temporal Pattern

```
Time        Activity  Agents  Synchronization
T-10min     Baseline    15          0.23
T-8min      Rising      18          0.34
T-6min      Rising      24          0.52
T-4min      Peak        31          0.78
T-2min      Sustained   29          0.85
T-0         Detection   28          0.87
T+2min      Confirmed   27          0.89
```

---

## Participant Analysis Section

### Agent Participation

```yaml
participants:
  total_agents: {count}
  active_participants: {count}
  participation_rate: {percentage}

  agent_breakdown:
    - agent_type: "coordinator"
      count: {count}
      avg_contribution: {score}

    - agent_type: "specialist"
      count: {count}
      avg_contribution: {score}

    - agent_type: "observer"
      count: {count}
      avg_contribution: {score}

  key_contributors:
    - agent_id: "{id}"
      contribution_score: {score}
      role: "{role_in_emergence}"

    - agent_id: "{id}"
      contribution_score: {score}
      role: "{role_in_emergence}"
```

### Pattern Involvement

```yaml
patterns_involved:
  total_patterns: {count}
  new_patterns_emerged: {count}
  patterns_modified: {count}
  patterns_combined: {count}

  pattern_details:
    - pattern_id: "{id}"
      involvement_type: "initiator | participant | result"
      before_state: "{state}"
      after_state: "{state}"
      fitness_change: "{+/-}{delta}"
```

---

## Emergence Characteristics Section

### Behavioral Analysis

```yaml
emergence_characteristics:
  spontaneity:
    score: {0.0-1.0}
    evidence: "No central coordination detected"

  synchronization:
    score: {0.0-1.0}
    type: "temporal | spatial | functional"
    lag_ms: {average_lag}

  coordination_mechanism:
    type: "stigmergic | direct | hybrid"
    communication_channels: ["channel1", "channel2"]

  persistence:
    duration_so_far: "{duration}"
    stability_score: {0.0-1.0}
    projected_persistence: "{prediction}"

  amplification:
    initial_participants: {count}
    peak_participants: {count}
    amplification_factor: {factor}
```

### Network Topology Changes

```yaml
topology_changes:
  before:
    nodes: {count}
    edges: {count}
    clustering_coefficient: {score}
    average_path_length: {length}

  after:
    nodes: {count}
    edges: {count}
    clustering_coefficient: {score}
    average_path_length: {length}

  new_connections:
    - from: "{node_a}"
      to: "{node_b}"
      type: "emergence_induced"
      strength: {score}
```

---

## Impact Assessment Section

### Positive Impacts

```yaml
positive_impacts:
  - impact_id: "{id}"
    category: "efficiency | capability | resilience | quality"
    description: "{description}"
    magnitude: "significant | moderate | minor"
    measurable_change: "{metric}: {before} -> {after}"

  - impact_id: "{id}"
    category: "{category}"
    description: "{description}"
    magnitude: "{magnitude}"
    measurable_change: "{change}"
```

### Potential Risks

```yaml
potential_risks:
  - risk_id: "{id}"
    category: "stability | predictability | control | resource"
    description: "{description}"
    probability: {0.0-1.0}
    severity: "critical | high | medium | low"
    mitigation: "{mitigation_strategy}"

  - risk_id: "{id}"
    category: "{category}"
    description: "{description}"
    probability: {probability}
    severity: "{severity}"
    mitigation: "{mitigation}"
```

### Opportunity Analysis

```yaml
opportunities:
  - opportunity_id: "{id}"
    type: "amplification | replication | optimization"
    description: "{description}"
    potential_value: "high | medium | low"
    action_required: "{action}"
    timeline: "{timeline}"
```

---

## Classification Reasoning Section

### Evidence Supporting Classification

```yaml
classification_evidence:
  type_indicators:
    - indicator: "{indicator_name}"
      observed_value: {value}
      threshold: {threshold}
      match_strength: {0.0-1.0}

    - indicator: "{indicator_name}"
      observed_value: {value}
      threshold: {threshold}
      match_strength: {0.0-1.0}

  confidence_factors:
    signal_strength: {weight} * {score} = {contribution}
    participant_count: {weight} * {score} = {contribution}
    synchronization: {weight} * {score} = {contribution}
    persistence: {weight} * {score} = {contribution}

  overall_confidence: {weighted_sum}
```

### Alternative Interpretations

```yaml
alternative_interpretations:
  - interpretation: "{alternative_type}"
    probability: {0.0-1.0}
    evidence_for: ["{evidence_1}", "{evidence_2}"]
    evidence_against: ["{counter_1}", "{counter_2}"]

  - interpretation: "coincidental_correlation"
    probability: {0.0-1.0}
    evidence_for: ["{evidence}"]
    evidence_against: ["{counter}"]
```

---

## Recommendations Section

### Immediate Actions

```yaml
immediate_actions:
  - action_id: "{id}"
    priority: "P0 | P1 | P2"
    action: "{action_description}"
    responsible: "{agent_or_role}"
    deadline: "{timeframe}"
    expected_outcome: "{outcome}"

  - action_id: "{id}"
    priority: "{priority}"
    action: "{action}"
    responsible: "{responsible}"
    deadline: "{deadline}"
```

### Monitoring Recommendations

```yaml
monitoring:
  - metric: "{metric_name}"
    current_value: {value}
    threshold_warning: {threshold}
    threshold_critical: {threshold}
    check_frequency: "{frequency}"

  - metric: "{metric_name}"
    current_value: {value}
    threshold_warning: {threshold}
    threshold_critical: {threshold}
```

### Response Strategies

```yaml
response_strategies:
  amplification:
    applicable: true | false
    strategy: "{description}"
    expected_outcome: "{outcome}"

  stabilization:
    applicable: true | false
    strategy: "{description}"
    expected_outcome: "{outcome}"

  dampening:
    applicable: true | false
    strategy: "{description}"
    expected_outcome: "{outcome}"

  observation:
    applicable: true | false
    duration: "{duration}"
    checkpoints: ["{checkpoint_1}", "{checkpoint_2}"]
```

---

## Visualization Data Section

### Network Graph Data

```json
{
  "nodes": [
    {"id": "agent_1", "type": "coordinator", "participation": 0.95},
    {"id": "agent_2", "type": "specialist", "participation": 0.87},
    {"id": "pattern_1", "type": "pattern", "involvement": "initiator"}
  ],
  "edges": [
    {"source": "agent_1", "target": "agent_2", "type": "coordination", "strength": 0.82},
    {"source": "agent_1", "target": "pattern_1", "type": "contribution", "strength": 0.91}
  ]
}
```

### Timeline Data

```json
{
  "timeline": [
    {"time": "T-10min", "event": "baseline", "value": 0.23},
    {"time": "T-5min", "event": "rising", "value": 0.52},
    {"time": "T-0", "event": "detection", "value": 0.87},
    {"time": "T+5min", "event": "confirmed", "value": 0.89}
  ]
}
```

---

## Report Footer

```yaml
analysis_metadata:
  version: "1.0.0"
  schema: "emergence-analysis-v1"
  checksum: "sha256:{hash}"

  validation:
    peer_reviewed: false
    reviewer_id: null
    review_timestamp: null

  follow_up:
    scheduled_reanalysis: "{timestamp}"
    tracking_ticket: "{ticket_id}"

  storage:
    location: ".claude/reports/emergence/{date}/{analysis_id}.md"
    retention_days: 180
```

---

## Example Complete Analysis

```markdown
# Emergence Analysis: Collective Code Quality Optimization

## Summary
- **Type**: collective_decision_making
- **Confidence**: 0.92
- **Significance**: HIGH
- **Detected**: 2025-11-27T14:23:00Z

## Key Findings
1. 8 development agents spontaneously converged on zero-warning standard
2. Synchronization occurred over 12-minute window without central coordination
3. Pattern propagation success rate increased 15% following emergence
4. Network health improved from 91% to 96%

## Classification Evidence
- Participant threshold exceeded (8 agents, threshold: 5)
- Synchronization index: 0.87 (threshold: 0.7)
- No central coordinator involvement detected
- Persistent behavior observed (> 2 hours)

## Recommendations
1. **AMPLIFY**: Formalize emergent pattern as platform standard
2. **MONITOR**: Track stability over next 48 hours
3. **DOCUMENT**: Create case study for future reference

---
Analysis By: emergence-detector-specialist
Confidence: 92%
```

---

**Template Version**: 1.0.0
**Compatibility**: AIAD 1.0+, Mycelial Network 1.0+
**Last Updated**: 2025-11-27

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
