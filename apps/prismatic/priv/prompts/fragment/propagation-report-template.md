+++
title = "Propagation Report Template"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "agent"]
source = ".claude/fragments"
source_file = ".claude/fragments/propagation-report-template.md"
provider = "any"
variables = ["customization_notes", "domain_name", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 2147
use_cases = ["Code snippet integration", "Reusable component", "Test pattern reference"]
related_prompts = ["emergence-analysis-template", "mycelial-pattern-template", "investigation-patterns", "investigation-methodology-detailed", "cross-pollination-matrix"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

**Category**: Reporting
**Version**: 1.0.0
**Domain**: Mycelial Network Operations

---

## Report Header

```yaml
propagation_report:
  id: "report-{timestamp}-{session_id}"
  type: "propagation"
  generated_at: "{iso8601_timestamp}"
  generated_by: "{agent_id}"

  session:
    id: "{session_id}"
    started_at: "{start_timestamp}"
    completed_at: "{end_timestamp}"
    duration_ms: {duration}

  summary:
    status: "success | partial | failed"
    patterns_propagated: {count}
    patterns_failed: {count}
    domains_reached: {count}
    overall_success_rate: {percentage}
```

---

## Propagation Summary Section

### Overall Metrics

| Metric | Value | Threshold | Status |
|--------|-------|-----------|--------|
| Total Patterns | {total} | - | - |
| Successful | {success_count} | - | - |
| Failed | {failed_count} | 0 | {pass/fail} |
| Success Rate | {rate}% | >= 90% | {pass/fail} |
| Average Latency | {latency}ms | < 500ms | {pass/fail} |
| Conflicts Resolved | {conflicts} | - | - |

### Execution Timeline

```
{start_time} [INIT] Session started
{time_1}     [DISC] Pattern discovery: {count} patterns found
{time_2}     [VALD] Validation complete: {valid}/{total} passed
{time_3}     [ADPT] Adaptation complete: {adapted} patterns adapted
{time_4}     [PROP] Propagation started to {n} domains
{time_5}     [PROP] Domain {domain_1}: {status}
{time_6}     [PROP] Domain {domain_2}: {status}
{time_7}     [VERF] Verification complete
{end_time}   [DONE] Session complete: {status}
```

---

## Pattern Details Section

### Successfully Propagated Patterns

```yaml
successful_patterns:
  - pattern_id: "{id}"
    name: "{name}"
    source_domain: "{source}"
    target_domains:
      - domain: "{target_1}"
        status: "accepted"
        adaptation_required: false
        latency_ms: {latency}
      - domain: "{target_2}"
        status: "accepted"
        adaptation_required: true
        adaptation_changes: ["change1", "change2"]
        latency_ms: {latency}
    metrics:
      confidence_before: {before}
      confidence_after: {after}
      propagation_time_ms: {time}
```

### Failed Patterns

```yaml
failed_patterns:
  - pattern_id: "{id}"
    name: "{name}"
    source_domain: "{source}"
    failure_details:
      phase: "validation | adaptation | propagation | verification"
      error_code: "{code}"
      error_message: "{message}"
      failed_domains:
        - domain: "{domain}"
          reason: "{reason}"
      rollback_status: "completed | pending | failed"
      recovery_suggestion: "{suggestion}"
```

---

## Domain Impact Section

### Domain Status Summary

| Domain | Patterns Received | Accepted | Rejected | Health Before | Health After |
|--------|-------------------|----------|----------|---------------|--------------|
| {domain_1} | {received} | {accepted} | {rejected} | {before}% | {after}% |
| {domain_2} | {received} | {accepted} | {rejected} | {before}% | {after}% |
| {domain_3} | {received} | {accepted} | {rejected} | {before}% | {after}% |

### Domain-Specific Details

```yaml
domain_impacts:
  - domain: "{domain_name}"
    patterns_received: {count}
    patterns_accepted: {count}
    patterns_rejected: {count}

    acceptance_details:
      - pattern_id: "{id}"
        status: "accepted"
        integration_method: "direct | adapted | merged"

    rejection_details:
      - pattern_id: "{id}"
        reason: "incompatible | conflict | quality_gate_failed"
        details: "{explanation}"

    health_metrics:
      before:
        overall: {score}
        connectivity: {score}
        performance: {score}
      after:
        overall: {score}
        connectivity: {score}
        performance: {score}
      delta: "{+/-}{change}"
```

---

## Conflict Resolution Section

```yaml
conflicts_resolved:
  total: {count}
  auto_resolved: {count}
  manual_required: {count}

  details:
    - conflict_id: "{id}"
      type: "version | content | structural"
      patterns_involved:
        - pattern_id: "{id_1}"
          source: "{source_1}"
        - pattern_id: "{id_2}"
          source: "{source_2}"
      resolution:
        strategy: "latest_wins | merge | manual"
        result: "{description}"
        timestamp: "{iso8601}"
```

---

## Quality Metrics Section

### Pre-Propagation Gates

| Gate | Result | Details |
|------|--------|---------|
| Pattern Confidence | {pass/fail} | All patterns >= 0.7 confidence |
| Validation | {pass/fail} | {valid}/{total} patterns validated |
| Regression Check | {pass/fail} | {clean/warnings/failures} |
| Network Health | {pass/fail} | Network health at {score}% |

### Post-Propagation Gates

| Gate | Result | Details |
|------|--------|---------|
| Propagation Success | {pass/fail} | {rate}% success (threshold: 90%) |
| Target Acceptance | {pass/fail} | {accepted}/{total} targets accepted |
| Health Maintained | {pass/fail} | Health {before}% -> {after}% |
| Zero Regressions | {pass/fail} | {count} regressions detected |

---

## Network Health Section

### Before vs After Comparison

```yaml
network_health:
  before:
    overall_score: {score}
    active_nodes: {count}
    active_connections: {count}
    pattern_count: {count}
    average_latency_ms: {latency}

  after:
    overall_score: {score}
    active_nodes: {count}
    active_connections: {count}
    pattern_count: {count}
    average_latency_ms: {latency}

  changes:
    health_delta: "{+/-}{delta}"
    new_patterns: {count}
    updated_patterns: {count}
    new_connections: {count}
```

---

## Telemetry Events Section

```yaml
telemetry_events:
  - event: "mycelial.propagation.started"
    timestamp: "{iso8601}"
    metadata:
      session_id: "{session_id}"
      pattern_count: {count}

  - event: "mycelial.pattern.propagated"
    timestamp: "{iso8601}"
    metadata:
      pattern_id: "{pattern_id}"
      target_domain: "{domain}"
      latency_ms: {latency}

  - event: "mycelial.propagation.completed"
    timestamp: "{iso8601}"
    metadata:
      session_id: "{session_id}"
      success_rate: {rate}
      duration_ms: {duration}
```

---

## Recommendations Section

### Immediate Actions

1. **{action_1}**: {description}
   - Priority: {high/medium/low}
   - Impact: {description}

2. **{action_2}**: {description}
   - Priority: {high/medium/low}
   - Impact: {description}

### Future Improvements

1. **{improvement_1}**: {description}
2. **{improvement_2}**: {description}

### Patterns to Watch

```yaml
patterns_to_watch:
  - pattern_id: "{id}"
    reason: "Low confidence after propagation"
    current_confidence: {score}
    recommendation: "Monitor for 24h, consider rollback if degradation"

  - pattern_id: "{id}"
    reason: "High adaptation rate"
    adaptations_required: {count}
    recommendation: "Review original pattern design"
```

---

## Report Footer

```yaml
report_metadata:
  version: "1.0.0"
  schema: "propagation-report-v1"
  checksum: "sha256:{hash}"

  audit_trail:
    generated_by: "{agent_id}"
    generated_at: "{iso8601}"
    approved_by: null
    approved_at: null

  related_reports:
    - type: "health_check"
      id: "{related_id}"
    - type: "emergence_detection"
      id: "{related_id}"

  storage:
    location: ".claude/reports/mycelial/{date}/{report_id}.md"
    retention_days: 90
```

---

## Example Complete Report

```markdown
# Propagation Report: 2025-11-27-session-abc123

## Summary
- **Status**: SUCCESS
- **Duration**: 2.3 seconds
- **Patterns Propagated**: 12/12 (100%)
- **Domains Reached**: 5/5 (100%)
- **Network Health**: 94% -> 96% (+2%)

## Highlights
- Zero failures
- Average latency: 187ms
- 3 patterns adapted automatically
- 1 conflict resolved (version merge)

## Quality Gates
- All pre-propagation gates: PASSED
- All post-propagation gates: PASSED

## Next Steps
1. Schedule evolution cycle for 3 mature patterns
2. Monitor adapted patterns for 24h
3. Consider expansion to 2 additional domains

---
Generated: 2025-11-27T15:30:00Z
Agent: mycelial-network-coordinator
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
