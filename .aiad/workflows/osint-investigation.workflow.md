# OSINT Investigation Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: OSINT Investigation
**Version**: 2.1.0
**Classification**: Intelligence Operations
**Domain**: Multi-Source Intelligence Collection
**Authority**: European OSINT Supreme Coordinator
**Created**: 2025-12-11
**Updated**: 2025-12-14
**Source**: Migrated from .claude/workflows/osint-investigation-workflow.md

## Workflow Specification

```yaml
workflow-spec:
  id: "osint-investigation"
  name: "OSINT Investigation"
  version: "2.0.0"
  description: "Comprehensive multi-source OSINT investigation workflow for coordinating 1000+ European intelligence sources through specialized agent ecosystem with automated orchestration and real-time quality assurance"

  agents:
    primary: "european-osint-supreme-coordinator"
    support:
      - "eu-institutions-intelligence-commander"
      - "national-sources-intelligence-commander"
      - "investigative-media-intelligence-commander"
      - "fact-checking-intelligence-commander"
      - "commercial-financial-intelligence-commander"
      - "sanctions-compliance-intelligence-commander"
      - "geolocation-satellite-intelligence-commander"
      - "cybersecurity-network-intelligence-commander"
      - "social-media-monitoring-commander"
      - "specialized-european-intelligence-commander"

  commands:
    primary: "/investigate"
    integration:
      - "/osint-engines"
      - "/email-osint"
      - "/google-hacking"
      - "/ghost-recon"

  phases:
    - id: "initialization"
      name: "Investigation Initialization"
      duration: "5-15min"
      actions:
        - "target_analysis"
        - "investigation_planning"
        - "resource_allocation"

    - id: "collection"
      name: "Multi-Source Collection"
      duration: "30min-4hr"
      actions:
        - "agent_deployment"
        - "parallel_collection"
        - "quality_control"

    - id: "analysis"
      name: "Intelligence Analysis"
      duration: "15-60min"
      actions:
        - "data_normalization"
        - "cross_correlation"
        - "synthesis_assessment"
        - "risk_assessment"

    - id: "validation"
      name: "Validation & QA"
      duration: "10-30min"
      actions:
        - "multi_source_validation"
        - "reliability_assessment"
        - "legal_review"
        - "quality_certification"

    - id: "reporting"
      name: "Reporting & Dissemination"
      duration: "15-45min"
      actions:
        - "report_generation"
        - "evidence_assembly"
        - "distribution"
        - "monitoring_setup"

  triggers:
    - type: "command"
      command: "/investigate"
    - type: "event"
      event: "investigation_request"

  success_criteria:
    source_coverage: ">=95%"
    collection_success: ">=98%"
    intelligence_accuracy: ">=99%"
    cross_validation: ">=95%"

  mycelial_integration:
    enabled: true
    pattern_dna: "OSINT_INVESTIGATION_V2"
    generation: 2
    propagation_targets:
      - societies: "intelligence_patterns"
      - nabla: "cognitive_analysis"
      - catch: "evidence_collection"
    receives_from:
      - societies: "governance_decisions"
      - nabla: "cognitive_enhancement"
      - catch: "validation_protocols"
    velocity_target: 2.5
    cross_domain_accuracy: ">96%"
```

## Overview

Comprehensive multi-source OSINT investigation workflow for coordinating 1000+ European intelligence sources through specialized agent ecosystem with automated orchestration and real-time quality assurance.

## Scope

- **Source Coverage**: 1000+ European OSINT sources across 10 categories
- **Agent Coordination**: 10 intelligence commanders + 1000+ source agents
- **Investigation Types**: Target profiling, threat assessment, due diligence, crisis response
- **Geographic Coverage**: EU27 + extended European area
- **Language Support**: 24+ European languages

## Stage 1: Investigation Initialization (5-15 minutes)

### Inputs
- Investigation target (entity, person, organization, event)
- Investigation type (profile, threat, due_diligence, crisis_response)
- Priority level (low, medium, high, critical, emergency)
- Scope parameters (geographic, temporal, topical constraints)

### Processes

1. **Target Analysis & Classification**
   - Parse target information
   - Classify target type
   - Determine methodology
   - Assess complexity

2. **Investigation Planning**
   - Generate strategy and timeline
   - Select commanders and agents
   - Establish success criteria
   - Create tracking identifier

3. **Resource Allocation**
   - Allocate resources
   - Reserve API quotas
   - Establish priority queues
   - Initialize monitoring

### Outputs
- Investigation plan
- Agent assignments
- Resource allocation
- Tracking ID

## Stage 2: Multi-Source Intelligence Collection (30 min - 4 hours)

### Sub-Workflows by Commander

| Commander | Sources | Specialization |
|-----------|---------|----------------|
| EU Institutions | 50 | Regulatory, policy, legal |
| National Sources | 200 | Government, business registry |
| Investigative Media | 100 | Journalism, media |
| Fact-Checking | 75 | Verification, disinformation |
| Commercial/Financial | 100 | Business, financial |
| Sanctions/Compliance | 50 | Sanctions, compliance |
| Geolocation/Satellite | 75 | Geospatial, satellite |
| Cybersecurity/Network | 75 | Cyber threat, network |
| Social Media | 100 | Social, online presence |
| Specialized European | 100 | Domain-specific |

### Outputs
- Raw intelligence
- Collection metadata
- Quality metrics
- Collection report

## Stage 3: Intelligence Analysis & Correlation (15-60 minutes)

### Processes

1. **Data Normalization & Standardization**
   - Convert to standardized formats
   - Resolve entity disambiguation
   - Create unified timeline
   - Establish data lineage

2. **Cross-Source Correlation Analysis**
   - Identify connections and relationships
   - Detect patterns and anomalies
   - Temporal and geographical correlation
   - Generate relationship networks

3. **Intelligence Synthesis & Assessment**
   - Combine correlated intelligence
   - Assess reliability and confidence
   - Identify intelligence gaps
   - Generate analytical insights

4. **Threat & Risk Assessment**
   - Evaluate threats and risk indicators
   - Assess compliance implications
   - Identify reputation risks
   - Generate risk scoring

### Outputs
- Correlated intelligence
- Relationship networks
- Risk assessment
- Intelligence gaps

## Stage 4: Validation & Quality Assurance (10-30 minutes)

### Processes

1. **Multi-Source Validation**
   - Cross-validate critical findings
   - Resolve conflicts
   - Verify key facts
   - Assess confidence levels

2. **Source Reliability Assessment**
   - Evaluate source credibility
   - Weight intelligence
   - Identify disinformation
   - Generate reliability scores

3. **Legal & Ethical Review**
   - Privacy compliance
   - Ethical practices verification
   - Legal implications
   - Necessary redactions

4. **Quality Control & Assurance**
   - Review against standards
   - Ensure completeness
   - Verify chain of custody
   - Generate certifications

### Outputs
- Validated intelligence
- Confidence scores
- Legal review
- Quality certification

## Stage 5: Reporting & Dissemination (15-45 minutes)

### Processes

1. **Report Generation & Formatting**
   - Executive summary
   - Visual representations
   - Classification formatting
   - Methodology documentation

2. **Evidence Package Assembly**
   - Supporting evidence compilation
   - Chain of custody documentation
   - Raw intelligence packaging
   - Preservation protocols

3. **Distribution & Access Control**
   - Determine distribution levels
   - Implement classifications
   - Distribute to recipients
   - Establish audit trails

4. **Follow-Up & Monitoring**
   - Schedule follow-up investigations
   - Establish alert systems
   - Create monitoring protocols
   - Plan update cycles

### Outputs
- Executive report
- Detailed report
- Evidence package
- Monitoring plan

## Emergency & Crisis Protocols

### Rapid Response Mode

**Trigger Conditions**:
- Priority: critical or emergency
- Immediate threat indicators
- Urgent deadline requirements
- Stakeholder escalation

**Response Times**:
- Initialization: <2 minutes
- Collection start: <5 minutes
- Preliminary results: <15 minutes
- Comprehensive report: <60 minutes

### Crisis Intelligence Collection

**Activation Triggers**:
- Security incidents
- Regulatory crises
- Reputation crises
- Operational crises

**Enhanced Capabilities**:
- 24/7 monitoring
- Multi-language support
- Social media surge capacity
- Priority government access

## Performance Metrics & KPIs

### Execution Performance
- Investigation completion: <4 hours standard
- Parallel execution efficiency: >85%
- Source coverage: >95%
- Collection success rate: >98%
- Real-time processing: <30 seconds

### Quality Metrics
- Intelligence accuracy: >99%
- Cross-validation rate: >95%
- Confidence scoring: >85% average
- Completeness: >90%
- Source reliability: >98%

### Operational Excellence
- Workflow automation: 85%
- Error rate: <2%
- Escalation rate: <5%
- Stakeholder satisfaction: >95%

## Integration Points

- **AIAD Agents**: 10 intelligence commanders + 1000+ source agents
- **MCP Blackboard**: Real-time coordination
- **Quality Gates**: Automated validation
- **European Sources**: 1000+ specialized sources

---

**Classification**: Intelligence Operations | **Authority**: OSINT Supreme Coordinator | **Sources**: 1000+

*Comprehensive multi-source OSINT investigation workflow coordinating 1000+ European intelligence sources with automated orchestration and real-time quality assurance.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
