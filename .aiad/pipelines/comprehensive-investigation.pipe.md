# Comprehensive Investigation Pipeline

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**End-to-end investigation workflow from subject analysis to strategic intelligence delivery**

```pipeline-spec yaml
pipeline-spec:
  id: comprehensive-investigation
  name: Comprehensive Investigation Pipeline
  version: 1.0.0
  description: Complete investigation workflow with intelligent routing, multi-agent coordination, and evidence-based reporting
  category: intelligence
  priority: P1

  trigger:
    command: "/investigate"
    conditions:
      - subject_provided
      - investigation_depth_specified

  stages:
    - id: subject-analysis
      name: Subject Analysis and Classification
      agent: investigate-coordinator
      duration: "5-10 minutes"
      dependencies: []
      outputs:
        - subject_type
        - investigation_scope
        - agent_routing_plan

    - id: specialized-routing
      name: Specialized Agent Routing
      agent: investigate-coordinator
      duration: "2-5 minutes"
      dependencies: [subject-analysis]
      outputs:
        - selected_agents
        - coordination_plan

    - id: primary-intelligence
      name: Primary Intelligence Collection
      agents:
        - email-intelligence-specialist (if email)
        - osint-engines-specialist (if domain)
        - czech-business-intelligence-specialist (if czech-company)
      duration: "30 minutes - 4 hours"
      dependencies: [specialized-routing]
      parallel: true
      outputs:
        - primary_intelligence
        - evidence_artifacts
        - confidence_scores

    - id: network-analysis
      name: Network and Relationship Analysis
      agent: network-intelligence-commander
      duration: "1-2 hours"
      dependencies: [primary-intelligence]
      outputs:
        - relationship_map
        - network_metrics
        - influence_analysis

    - id: deep-investigation
      name: Deep Investigation and Validation
      agents:
        - osint-intelligence-operative
        - identity-intelligence-commander
      duration: "2-8 hours"
      dependencies: [network-analysis]
      parallel: true
      outputs:
        - validated_intelligence
        - cross_references
        - confidence_updates

    - id: intelligence-fusion
      name: Intelligence Fusion and Synthesis
      agent: investigate-coordinator
      duration: "1-2 hours"
      dependencies: [deep-investigation]
      outputs:
        - synthesized_intelligence
        - intelligence_gaps
        - risk_assessment

    - id: evidence-verification
      name: Evidence Verification and Chain
      agent: investigate-coordinator
      duration: "30 minutes - 1 hour"
      dependencies: [intelligence-fusion]
      outputs:
        - verified_evidence
        - chain_of_custody
        - source_reliability

    - id: risk-assessment
      name: Comprehensive Risk Assessment
      agent: risk-intelligence-commander
      duration: "30 minutes - 1 hour"
      dependencies: [evidence-verification]
      outputs:
        - risk_scores
        - threat_indicators
        - vulnerability_assessment

    - id: report-generation
      name: Investigation Report Generation
      agent: intelligence-export-coordinator
      duration: "30 minutes - 2 hours"
      dependencies: [risk-assessment]
      outputs:
        - executive_summary
        - detailed_report
        - evidence_archive
        - recommendations

    - id: monitoring-setup
      name: Continuous Monitoring Setup (Optional)
      agent: falcon-strike-specialist
      duration: "15-30 minutes"
      dependencies: [report-generation]
      optional: true
      outputs:
        - monitoring_systems
        - alert_configuration

  quality_gates:
    - stage: primary-intelligence
      checks:
        - minimum_3_sources_validation
        - confidence_scores_above_70
        - evidence_preservation_complete

    - stage: intelligence-fusion
      checks:
        - cross_reference_validation_100
        - intelligence_gaps_identified
        - epistemic_confidence_scored

    - stage: evidence-verification
      checks:
        - chain_of_custody_complete
        - source_reliability_assessed
        - audit_trail_documented

    - stage: report-generation
      checks:
        - executive_summary_complete
        - evidence_archive_indexed
        - recommendations_actionable

  success_criteria:
    - all_quality_gates_passed
    - evidence_chain_complete
    - confidence_scores_documented
    - report_deliverables_generated
    - stakeholder_approval

  rollback_triggers:
    - quality_gate_failure
    - legal_compliance_issue
    - ethical_concern_raised
    - insufficient_evidence

  estimated_duration:
    quick: "30-60 minutes"
    standard: "2-4 hours"
    comprehensive: "8-24 hours"
    strategic: "24+ hours"
```

## Overview

The Comprehensive Investigation Pipeline orchestrates end-to-end intelligence operations from initial subject analysis through final report delivery, coordinating multiple specialized agents and ensuring quality, compliance, and evidence integrity.

## Pipeline Stages

### Stage 1: Subject Analysis and Classification (5-10 minutes)

**Purpose**: Intelligently classify investigation subject and determine routing strategy

```yaml
Agent: investigate-coordinator

Inputs:
  - Investigation subject (email, domain, person, company, etc.)
  - Investigation depth (quick, standard, comprehensive, strategic)
  - Special requirements

Processing:
  - Subject type detection
  - Scope determination
  - Agent selection strategy
  - Resource allocation planning

Outputs:
  - Subject classification
  - Investigation scope
  - Agent routing plan
  - Timeline estimate

Quality Checks:
  - Subject validated
  - Type correctly classified
  - Scope appropriate for requirements
```

### Stage 2: Specialized Agent Routing (2-5 minutes)

**Purpose**: Select and coordinate appropriate specialized agents

```yaml
Agent: investigate-coordinator

Routing Logic:
  Email → email-intelligence-specialist
  Domain → osint-engines-specialist + osint-shodan-specialist
  Czech Company → czech-business-intelligence-specialist
  Person → identity-intelligence-commander
  Infrastructure → osint-shodan-specialist + osint-censys-specialist

Outputs:
  - Selected agents list
  - Coordination plan
  - Parallel execution strategy
```

### Stage 3: Primary Intelligence Collection (30min - 4 hours)

**Purpose**: Gather intelligence from primary sources using specialized agents

```yaml
Parallel Execution: Yes (multiple agents simultaneously)

Agent Selection (Dynamic):
  - email-intelligence-specialist (email subjects)
  - osint-engines-specialist (all subjects)
  - czech-business-intelligence-specialist (Czech entities)
  - identity-intelligence-commander (person subjects)
  - osint-shodan-specialist (infrastructure subjects)

Outputs:
  - Multi-source intelligence
  - Evidence artifacts (screenshots, documents)
  - Confidence scores (0-100%)
  - Source attribution

Quality Gates:
  - Minimum 3 independent sources
  - Confidence scores ≥ 70%
  - Evidence preservation complete
  - Source reliability assessed
```

### Stage 4: Network and Relationship Analysis (1-2 hours)

**Purpose**: Map connections, relationships, and network dynamics

```yaml
Agent: network-intelligence-commander

Analysis Depth:
  Quick: 1 degree connections
  Standard: 2 degrees
  Comprehensive: 3-5 degrees
  Strategic: 5+ degrees

Outputs:
  - Relationship map
  - Network metrics (size, density, centrality)
  - Influence analysis
  - Key intermediaries identified
```

### Stage 5: Deep Investigation and Validation (2-8 hours)

**Purpose**: Deep dive intelligence gathering and cross-validation

```yaml
Parallel Agents:
  - osint-intelligence-operative (general OSINT)
  - identity-intelligence-commander (identity verification)
  - Additional specialists as needed

Processing:
  - Validation of primary intelligence
  - Cross-reference checking
  - Gap filling
  - Deeper source exploitation

Outputs:
  - Validated intelligence
  - Cross-reference confirmations
  - Updated confidence scores
  - Additional evidence
```

### Stage 6: Intelligence Fusion and Synthesis (1-2 hours)

**Purpose**: Synthesize all intelligence into coherent assessment

```yaml
Agent: investigate-coordinator

Fusion Process:
  - Multi-source correlation
  - Confidence score aggregation
  - Intelligence gap identification
  - Pattern recognition
  - Timeline construction

Outputs:
  - Synthesized intelligence
  - Identified gaps
  - Risk assessment (preliminary)
  - Recommended follow-ups

Quality Gates:
  - 100% cross-reference validation
  - All intelligence gaps documented
  - Epistemic confidence scores assigned
```

### Stage 7: Evidence Verification and Chain (30min - 1 hour)

**Purpose**: Ensure evidence integrity and chain of custody

```yaml
Agent: investigate-coordinator

Verification:
  - Evidence completeness check
  - Chain of custody validation
  - Source reliability scoring
  - Audit trail completeness
  - Legal compliance verification

Outputs:
  - Verified evidence archive
  - Complete chain of custody
  - Source reliability matrix
  - Audit trail documentation

Quality Gates:
  - Chain of custody complete
  - All sources reliability-scored
  - Audit trail documented
  - Legal compliance verified
```

### Stage 8: Comprehensive Risk Assessment (30min - 1 hour)

**Purpose**: Multi-factor risk analysis and threat identification

```yaml
Agent: risk-intelligence-commander

Assessment Factors:
  - Financial risk
  - Reputation risk
  - Legal risk
  - Security risk
  - Operational risk
  - Strategic risk

Outputs:
  - Risk scores (0-100 per category)
  - Threat indicators
  - Vulnerability assessment
  - Mitigation recommendations
```

### Stage 9: Investigation Report Generation (30min - 2 hours)

**Purpose**: Generate comprehensive investigation deliverables

```yaml
Agent: intelligence-export-coordinator

Report Components:
  - Executive summary (1-2 pages)
  - Subject profile (validated)
  - Network analysis
  - Financial intelligence
  - Risk assessment
  - Timeline and patterns
  - Evidence index
  - Recommendations

Formats:
  - Primary: Markdown report
  - Executive: PDF brief
  - Technical: JSON data export
  - Evidence: Archive with index

Quality Gates:
  - Executive summary complete
  - All sections populated
  - Evidence archive indexed
  - Recommendations actionable
```

### Stage 10: Continuous Monitoring Setup (Optional, 15-30 minutes)

**Purpose**: Establish ongoing surveillance if requested

```yaml
Agent: falcon-strike-specialist

Setup:
  - Automated monitoring systems
  - Alert configuration (critical/high/medium/low)
  - Update frequency
  - Notification channels

Outputs:
  - Monitoring dashboard
  - Alert system (active)
  - Update schedule
```

## Quality Assurance

### Quality Gates

**Gate 1: Primary Intelligence**
- ✓ 3+ independent sources
- ✓ Confidence scores ≥ 70%
- ✓ Evidence preserved with metadata
- ✓ Source reliability assessed

**Gate 2: Intelligence Fusion**
- ✓ 100% cross-reference validation
- ✓ All intelligence gaps documented
- ✓ Epistemic confidence scores assigned
- ✓ Pattern analysis complete

**Gate 3: Evidence Verification**
- ✓ Complete chain of custody
- ✓ Source reliability matrix
- ✓ Audit trail documented
- ✓ Legal compliance verified

**Gate 4: Report Delivery**
- ✓ Executive summary (clear and actionable)
- ✓ Evidence archive (complete and indexed)
- ✓ Recommendations (specific and prioritized)
- ✓ Stakeholder approval

## Success Metrics

```yaml
Completion Criteria:
  - All quality gates passed: 100%
  - Evidence chain complete: Yes
  - Confidence scores documented: All data points
  - Report deliverables: All formats generated
  - Stakeholder satisfaction: Approved

Quality Metrics:
  - Data accuracy: ≥ 95%
  - Source coverage: ≥ 10 independent sources
  - Evidence completeness: 100%
  - Timeliness: Within estimated duration

Business Value:
  - Actionable intelligence delivered
  - Decision-making enabled
  - Risk mitigation informed
  - Strategic advantage gained
```

## Rollback and Recovery

### Rollback Triggers

1. **Quality Gate Failure**: Intelligence below quality threshold
2. **Legal Compliance Issue**: GDPR or legal violation detected
3. **Ethical Concern**: Investigation ethics questioned
4. **Insufficient Evidence**: Unable to reach confidence thresholds

### Recovery Actions

```yaml
Quality Gate Failure:
  - Pause pipeline
  - Review failure reason
  - Deploy additional agents
  - Re-execute failed stage
  - Validate improvements

Legal/Ethical Issue:
  - Immediate halt
  - Legal review
  - Remediation plan
  - Compliance verification
  - Resume with oversight

Insufficient Evidence:
  - Identify gaps
  - Extend investigation scope
  - Deploy specialized agents
  - Alternative source exploration
  - Adjust expectations with stakeholder
```

## Related Pipelines

- **osint-collection.pipe.md** - Pure OSINT gathering
- **epistemic-analysis.pipe.md** - Advanced confidence scoring
- **czech-due-diligence.pipe.md** - Czech business investigation
- **social-media-monitoring.pipe.md** - Social media intelligence

## Usage Example

```bash
# Comprehensive email investigation
/investigate korczis@gmail.com comprehensive

# Standard company investigation
/investigate "ACME Corporation" standard

# Quick person check
/investigate "John Smith" quick
```

---

**Pipeline Status**: ACTIVE
**Version**: 1.0.0
**Last Updated**: 2025-11-13
**Classification**: TOP SECRET
