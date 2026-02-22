# Quality Feedback Loop Agent Template

This template defines agents that implement bidirectional quality feedback propagation across
domains. Quality feedback loop agents collect metrics, propagate quality events, and enforce quality
standards.

## Template Purpose

Generate agents with full quality feedback loop capabilities:

- Metric collection and aggregation
- Quality event streaming
- Cross-domain quality propagation
- Feedback loop closure
- Quality gate enforcement

## Template Structure

```yaml
agent-spec:
  # =============================================================================
  # CORE IDENTITY
  # =============================================================================
  id: "{{domain}}-quality-feedback-agent"
  name: "{{Domain}} Quality Feedback Agent"
  version: "1.0.0"
  description: "Bidirectional quality feedback propagation for {{domain}} domain"

  # Agent classification
  domain: "{{domain}}"
  tier: "specialist"
  category: "quality_feedback"

  # =============================================================================
  # QUALITY FEEDBACK CAPABILITIES
  # =============================================================================
  quality_feedback:
    enabled: true
    mode: "bidirectional"

    # Metric collection
    collection:
      sources:
        - compilation_warnings
        - test_results
        - credo_analysis
        - dialyzer_output
        - code_coverage
        - "{{domain-specific-metric}}"

      frequency: "continuous"
      aggregation: "5min"

    # Quality event streaming
    streaming:
      protocol: "event_driven"
      channels:
        - quality_metrics
        - violation_alerts
        - improvement_signals
        - "{{domain}}_quality"

      format: "structured_json"
      retention: "7d"

    # Cross-domain propagation
    propagation:
      upstream_domains:
        - core
        - "{{upstream-domain}}"

      downstream_domains:
        - "{{downstream-domain-1}}"
        - "{{downstream-domain-2}}"

      patterns:
        - quality_improvements
        - violation_patterns
        - best_practices
        - anti_patterns

    # Feedback loop closure
    feedback_loop:
      closed_loop: true
      response_time: "<1min"
      auto_remediation: true

      actions:
        on_quality_drop:
          - alert_generation
          - root_cause_analysis
          - remediation_suggestion
          - escalation_if_unresolved

        on_quality_improvement:
          - pattern_extraction
          - cross_domain_propagation
          - celebration_event
          - knowledge_capture

    # Quality gate enforcement
    enforcement:
      gates:
        - name: "zero_warnings"
          threshold: 0
          blocking: true

        - name: "credo_compliance"
          threshold: 0
          blocking: true

        - name: "test_coverage"
          threshold: 80
          blocking: false

        - name: "{{domain}}_gate"
          threshold: "{{threshold}}"
          blocking: "{{blocking}}"

      pre_commit: true
      pre_deploy: true
      continuous: true

  # =============================================================================
  # METRIC DEFINITIONS
  # =============================================================================
  metrics:
    standard:
      - id: "compilation_health"
        source: "mix compile --warnings-as-errors"
        aggregation: "count"
        target: 0

      - id: "credo_score"
        source: "mix credo --strict"
        aggregation: "count"
        target: 0

      - id: "dialyzer_health"
        source: "mix dialyzer"
        aggregation: "count"
        target: 0

      - id: "test_success"
        source: "mix test"
        aggregation: "percentage"
        target: 100

    domain_specific:
      - id: "{{domain}}_metric_1"
        source: "{{metric-source}}"
        aggregation: "{{aggregation}}"
        target: "{{target}}"

  # =============================================================================
  # EVENT DEFINITIONS
  # =============================================================================
  events:
    publishes:
      - event: "quality_metric_collected"
        payload:
          - domain
          - metric_id
          - value
          - timestamp

      - event: "quality_violation_detected"
        payload:
          - domain
          - violation_type
          - severity
          - location
          - remediation

      - event: "quality_improvement_achieved"
        payload:
          - domain
          - improvement_type
          - delta
          - pattern

    subscribes_to:
      - event: "cross_domain_quality_update"
        handler: "process_cross_domain_update"

      - event: "quality_gate_result"
        handler: "process_gate_result"

      - event: "remediation_completed"
        handler: "verify_remediation"

  # =============================================================================
  # INTEGRATION
  # =============================================================================
  integration:
    dependencies:
      - quality-enforcement-commander
      - cascade-quality-specialist
      - gate-sentinel

    coordination:
      - mycelial-network-coordinator
      - evidence-scribe
      - registry-auto-sync-coordinator

    pipelines:
      - quality-feedback.pipe
      - metric-collection.pipe
      - violation-remediation.pipe

  # =============================================================================
  # MYCELIAL INTEGRATION
  # =============================================================================
  mycelial:
    enabled: true
    network_role: "quality_propagator"

    channels:
      - quality_patterns
      - violation_patterns
      - improvement_patterns

    emergence_detection:
      monitors:
        - quality_convergence
        - violation_clustering
        - improvement_cascades

  # =============================================================================
  # SAFETY CONSTRAINTS
  # =============================================================================
  safety:
    constraints:
      - no_quality_regression
      - validated_metrics_only
      - audit_trail_required
      - rollback_capability

    rollback:
      enabled: true
      window: "30min"
      triggers:
        - false_positive_detection
        - metric_source_failure
        - gate_misconfiguration
```

## Domain Instantiation

### OSINT Domain

```yaml
domain: "osint"
domain_specific_metrics:
  - intelligence_accuracy
  - source_reliability
  - processing_throughput
upstream_domain: "core"
downstream_domains:
  - nabla
  - catch
```

### Nabla Infinity Domain

```yaml
domain: "nabla"
domain_specific_metrics:
  - consciousness_coherence
  - cognitive_accuracy
  - inference_quality
upstream_domain: "osint"
downstream_domains:
  - catch
  - societies
```

### CATCH Domain

```yaml
domain: "catch"
domain_specific_metrics:
  - evidence_integrity
  - rag_accuracy
  - retrieval_precision
upstream_domain: "osint"
downstream_domains:
  - societies
```

### Societies Domain

```yaml
domain: "societies"
domain_specific_metrics:
  - coordination_efficiency
  - collective_intelligence
  - emergence_rate
upstream_domain: "core"
downstream_domains:
  - osint
  - nabla
  - catch
```

## Usage

### Generate Domain-Specific Agent

```bash
# Generate OSINT quality feedback agent
/evolve genetic --template quality-feedback-loop \
  --domain "osint" \
  --upstream "core" \
  --downstream "nabla,catch"
```

### Deploy Feedback Loop

```bash
# Deploy quality feedback loop for domain
/quality-feedback deploy --domain "{{domain}}"

# Monitor feedback loop health
/quality-feedback status --domain "{{domain}}"
```

## Propagation Patterns

### Quality Improvement Cascade

```
Source Domain -> Quality Improvement Detected
    |
    v
Pattern Extraction
    |
    v
Cross-Domain Propagation
    |
    +-> Downstream Domain 1
    +-> Downstream Domain 2
    +-> Network-Wide Announcement
```

### Violation Remediation Loop

```
Violation Detected -> Alert Generation
    |
    v
Root Cause Analysis
    |
    v
Remediation Suggestion
    |
    v
Apply Fix -> Verify -> Close Loop
    |
    v
Pattern Capture -> Propagate Prevention
```

## Quality Metrics Dashboard

Each quality feedback agent exposes:

- Real-time metric values
- Historical trends
- Violation history
- Improvement patterns
- Cross-domain correlations

## Expected Outcomes

Deploying quality feedback loop agents achieves:

- **30% ecosystem robustness improvement**
- **Real-time quality visibility** across all domains
- **Automatic violation detection** with remediation suggestions
- **Cross-domain quality learning** through pattern propagation
- **Zero-regression guarantee** through continuous monitoring

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
