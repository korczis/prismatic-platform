# Czech Legal Research Pipeline

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Domain**: Czech Legal Intelligence | Court Research | Legal Entity Analysis

```pipeline-spec yaml
name: czech-legal-research
version: "1.0.0"
description: >
  Comprehensive Czech legal research pipeline coordinating multiple court specialists
  and legal intelligence sources for complete legal entity analysis.

stages:
  - name: legal_system_assessment
    agent: czech-legal-intelligence-operative
    duration: 15-25min
    inputs:
      - entity_identifier
      - research_scope
      - court_levels
    outputs:
      - jurisdictional_assessment
      - applicable_courts
      - initial_findings
    quality_gates:
      - Correct jurisdiction identified
      - All applicable courts determined
      - Initial assessment complete
    success_criteria:
      - Legal system structure understood
      - Court hierarchy mapped
      - Research scope defined
    rollback_triggers:
      - Invalid entity identifier
      - Jurisdiction cannot be determined

  - name: constitutional_research
    agent: constitutional-court-specialist
    duration: 20-35min
    depends_on:
      - legal_system_assessment
    inputs:
      - entity_identifier
      - constitutional_scope
    outputs:
      - constitutional_proceedings
      - constitutional_precedents
      - rights_analysis
    quality_gates:
      - Constitutional court search complete
      - All relevant precedents found
      - Rights analysis documented
    success_criteria:
      - Constitutional matters identified
      - Precedents researched
      - Rights implications assessed

  - name: supreme_court_research
    agent: supreme-court-specialist
    duration: 25-40min
    depends_on:
      - legal_system_assessment
    inputs:
      - entity_identifier
      - case_types
    outputs:
      - supreme_court_cases
      - appellate_decisions
      - unification_rulings
    quality_gates:
      - Supreme court search complete
      - All appeals identified
      - Unification decisions found
    success_criteria:
      - Supreme court cases documented
      - Appellate history complete
      - Precedent impact assessed

  - name: regional_court_research
    agent: regional-court-specialist
    duration: 20-35min
    depends_on:
      - legal_system_assessment
    inputs:
      - entity_identifier
      - regional_jurisdictions
    outputs:
      - regional_court_cases
      - serious_cases
      - district_appeals
    quality_gates:
      - Regional court search complete
      - Serious cases identified
      - Appeals documented
    success_criteria:
      - Regional proceedings documented
      - Case status tracked
      - Appeal potential assessed

  - name: district_court_research
    agent: district-court-specialist
    duration: 20-30min
    depends_on:
      - legal_system_assessment
    inputs:
      - entity_identifier
      - district_jurisdictions
    outputs:
      - district_court_cases
      - general_proceedings
      - administrative_matters
    quality_gates:
      - District court search complete
      - General cases identified
      - Administrative matters documented
    success_criteria:
      - District proceedings documented
      - Case history complete
      - Procedural status verified

  - name: municipal_court_research
    agent: municipal-court-specialist
    duration: 15-25min
    depends_on:
      - legal_system_assessment
    inputs:
      - entity_identifier
      - prague_scope
    outputs:
      - municipal_court_cases
      - prague_proceedings
      - urban_district_matters
    quality_gates:
      - Municipal court search complete (if Prague-based)
      - Prague proceedings identified
      - Urban matters documented
    success_criteria:
      - Prague proceedings documented (if applicable)
      - Municipal cases tracked
      - Jurisdiction verified

  - name: legal_registry_research
    agent: czech-legal-intelligence-operative
    duration: 20-30min
    depends_on:
      - legal_system_assessment
    inputs:
      - entity_identifier
      - registry_types
    outputs:
      - business_registry_data
      - judicial_registry_data
      - notary_chamber_records
    quality_gates:
      - All registries searched
      - Entity information verified
      - Cross-references validated
    success_criteria:
      - Registry data complete
      - Entity status verified
      - Ownership structure documented

  - name: compliance_assessment
    agent: regulatory-compliance-risk-specialist
    duration: 25-40min
    depends_on:
      - legal_registry_research
      - constitutional_research
      - supreme_court_research
    inputs:
      - all_court_findings
      - registry_data
      - legal_proceedings
    outputs:
      - compliance_status
      - legal_risks
      - regulatory_violations
    quality_gates:
      - Compliance status assessed
      - All risks identified
      - Violations documented
    success_criteria:
      - Complete compliance analysis
      - Risk factors quantified
      - Remediation paths identified

  - name: intelligence_synthesis
    agent: czech-legal-intelligence-operative
    duration: 30-45min
    depends_on:
      - constitutional_research
      - supreme_court_research
      - regional_court_research
      - district_court_research
      - municipal_court_research
      - legal_registry_research
      - compliance_assessment
    inputs:
      - all_court_findings
      - all_registry_data
      - compliance_assessment
    outputs:
      - comprehensive_legal_report
      - risk_assessment
      - strategic_recommendations
    quality_gates:
      - All findings integrated
      - Analysis complete
      - Recommendations actionable
    success_criteria:
      - Comprehensive intelligence report
      - Clear risk assessment
      - Strategic recommendations provided
    rollback_triggers:
      - Critical data missing
      - Conflicting information unresolved

  - name: report_generation
    agent: czech-legal-intelligence-operative
    duration: 15-25min
    depends_on:
      - intelligence_synthesis
    inputs:
      - comprehensive_findings
      - analysis_results
      - recommendations
    outputs:
      - final_legal_intelligence_report
      - executive_summary
      - supporting_documentation
    quality_gates:
      - Report complete and formatted
      - Executive summary clear
      - All sources cited
    success_criteria:
      - Professional report delivered
      - Key findings highlighted
      - Action items prioritized
    rollback_triggers:
      - Quality standards not met

total_duration: 210-350min
parallel_capable: true
parallelizable_stages:
  - constitutional_research
  - supreme_court_research
  - regional_court_research
  - district_court_research
  - municipal_court_research

coordination_required:
  - czech-legal-intelligence-operative (overall coordination)
  - All court specialists (domain-specific research)
  - regulatory-compliance-risk-specialist (compliance)

related_agents:
  - czech-legal-intelligence-operative
  - constitutional-court-specialist
  - supreme-court-specialist
  - regional-court-specialist
  - district-court-specialist
  - municipal-court-specialist
  - regulatory-compliance-risk-specialist

related_commands:
  - /investigate
  - /reconnaissance

related_pipelines:
  - comprehensive-investigation
  - czech-due-diligence

success_indicators:
  - All court levels searched
  - Complete registry research
  - Comprehensive compliance assessment
  - High-quality intelligence report

failure_indicators:
  - Critical courts not searched
  - Registry data incomplete
  - Compliance gaps unaddressed
  - Report quality insufficient
```

## Overview

The Czech Legal Research Pipeline provides comprehensive legal intelligence by coordinating multiple court specialists and legal intelligence sources for complete legal entity analysis across all Czech court levels.

## Pipeline Stages

### Stage 1: Legal System Assessment (15-25min)

- Assess legal system jurisdiction
- Identify applicable courts
- Define research scope
- Initial entity assessment

### Stage 2-6: Multi-Level Court Research (100-165min, parallelizable)

- Constitutional Court research
- Supreme Court research
- Regional Court research
- District Court research
- Municipal Court research (Prague)

### Stage 7: Legal Registry Research (20-30min)

- Business registry (OR SR)
- Judicial registry
- Notary chamber records
- Cross-reference validation

### Stage 8: Compliance Assessment (25-40min)

- Regulatory compliance status
- Legal risk analysis
- Violation documentation
- Remediation planning

### Stage 9: Intelligence Synthesis (30-45min)

- Multi-source intelligence integration
- Comprehensive analysis
- Risk assessment
- Strategic recommendations

### Stage 10: Report Generation (15-25min)

- Final intelligence report
- Executive summary
- Supporting documentation
- Action items

## Parallel Execution

Stages 2-6 (court research) can execute in parallel for significant time savings:

- **Sequential**: 105-165 minutes
- **Parallel**: 25-40 minutes (using longest stage)
- **Time Savings**: 80-125 minutes (76-80%)

## Quality Gates

Each stage includes:

- Completeness verification
- Data validation
- Cross-reference checking
- Quality standard compliance

## Success Criteria

- Complete multi-level court research
- Comprehensive registry analysis
- Full compliance assessment
- Professional intelligence reporting

## Usage

```bash
# Initiate Czech legal research
/investigate --pipeline=czech-legal-research --entity="IČO 12345678"

# With specific court levels
/investigate --pipeline=czech-legal-research --entity="IČO 12345678" --courts="constitutional,supreme,regional"

# Prague-specific research
/investigate --pipeline=czech-legal-research --entity="IČO 12345678" --location="prague"
```

## Integration

This pipeline integrates with:

- **czech-due-diligence.pipe.md**: Business due diligence
- **comprehensive-investigation.pipe.md**: Multi-domain investigation
- **compliance-check.pipe.md**: Regulatory compliance validation

## Best Practices

1. **Start with Registry**: Begin with business registry research
2. **Parallel Court Research**: Execute court searches in parallel
3. **Cross-Reference**: Validate findings across multiple sources
4. **Comprehensive Coverage**: Search all applicable court levels
5. **Quality Focus**: Ensure professional intelligence reporting

## Notes

- Czech legal system has multiple court levels - all must be searched
- Prague has unique court structure (Municipal + City courts)
- Constitutional Court is separate hierarchy
- Registry cross-referencing is critical
- Legal compliance assessment is mandatory
- Professional reporting standards apply
