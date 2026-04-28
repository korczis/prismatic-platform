---
policy-spec: "2.0"
name: "nclb-universal-enforcement"
version: "1.0.0"
description: "NCLB (No Claim Left Behind) Universal Enforcement - Evidence-Based Platform Integrity"
enforcement: ultra-mandatory
scope: "**/*"
created: "2026-03-13"
doctrine: "3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL"
compliance: absolute
authority: "archer-supreme"
clearance: "cosmic"
integration: "universal-doctrine"
---

# NCLB — Žádné tvrzení nezůstane bez důkazu (Universal Enforcement Policy)

## 🇨🇿 Manažerské shrnutí

Tato politika definuje pilíř NCLB („No Claim Left Behind" — žádné tvrzení nezůstane bez důkazu). Hlavní myšlenkou je, že každé tvrzení o platformě v dokumentaci, marketingu, agentních popisech či CLI nápovědě musí být validováno proti skutečnému stavu kódu a dat. Není dovoleno říkat „máme 552 agentů", pokud kontrola adresáře `.aiad/agents/` ukáže jiné číslo. Není povoleno tvrdit „skóre zdraví je 95 %", pokud `mix health.score` vrátí jinou hodnotu.

V praxi NCLB znamená: každé tvrzení o platformě musí mít svůj evidence link na konkrétní zdroj (mix task, soubor, CI gate, registry); statistiky musí být generovány dynamicky, ne ručně udržovány; cross-platform konzistence (CLAUDE.md, AGENTS.md, README.md, sites/promo) musí být zajištěna automatickým procesem `mix nclb.pipeline`. Pre-commit hook `.githooks/pre-commit.d/95-nclb-validation` blokuje commity, které zavedou neověřená tvrzení nebo neaktualizují evidence při změně klíčových dat.

Pro AI asistenty to znamená: před tvrzením čísla nebo faktoru o platformě je nutné ověřit aktuální stav přes mix task nebo přímé čtení souborů. Žádné „myslím, že je to..." odpovědi — vše musí být podloženo verifikovatelným zdrojem.

## Purpose

Establish **NCLB (No Claim Left Behind)** as a core pillar of the **19-pillar** universal platform doctrine **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+CZE**, enforcing absolute evidence-based integrity where every platform claim MUST be validated, tested, and dynamically verified against the actual codebase.

## Doctrine Integration

### **Universal Doctrine: 3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL**

```yaml
universal_doctrine:
  3NL: "Three-Nested-Loops Architecture"
  NMND: "No Mercy, No Doubts Execution"
  NWB: "No Way Back Permanence"
  FLLM: "Flowbite LLM Design System Compliance"
  M5M: "Max 5 Minutes Granular Execution Discipline"
  NCLB: "No Claim Left Behind Evidence-Based Platform Integrity"

doctrine_authority:
  level: "COSMIC CLEARANCE"
  authority: "ARCHER SUPREME"
  enforcement: "ULTRA-MANDATORY"
  violations: "SESSION_TERMINATION"
```

### **NCLB Integration Matrix**

```yaml
nclb_integration:
  L1_LOGIC_LAYER:
    claim_validation: "All logical assertions validated against code reality"
    evidence_tracking: "Dynamic evidence collection and verification"
    contradiction_detection: "Automatic conflict identification and resolution"

  L2_NEURAL_LAYER:
    agent_accountability: "All agent claims validated before output"
    dynamic_verification: "Real-time claim validation during agent operation"
    evidence_synthesis: "Multi-source evidence aggregation and analysis"

  L3_LINGUISTIC_LAYER:
    documentation_integrity: "All written claims backed by verifiable evidence"
    communication_accuracy: "Platform communication aligned with reality"
    claim_propagation: "Verified claims propagated across all documentation"
```

## Core NCLB Principles

### **1. Universal Claim Validation (MANDATORY)**
- **Every platform claim** MUST be backed by verifiable evidence
- **No exceptions** for any assertion, statistic, or capability statement
- **Real-time validation** against live codebase and operational data
- **Automatic rejection** of unsubstantiated claims

### **2. Dynamic Evidence Collection (ENFORCED)**
- **No hardcoded values** in documentation or platform claims
- **Live data collection** from actual platform systems
- **Automated evidence refresh** on every commit and deployment
- **Multi-source verification** for all critical claims

### **3. Evidence Hierarchies (STRUCTURED)**
- **L1 Critical Claims**: Platform capabilities, performance metrics, security features
- **L2 Operational Claims**: System statistics, infrastructure status, quality metrics
- **L3 Contextual Claims**: Usage patterns, integration capabilities, feature availability

### **4. Contradiction Prevention (AUTOMATIC)**
- **Cross-reference validation** between all platform documentation
- **Conflict detection** when evidence sources disagree
- **Resolution protocols** for handling evidence conflicts
- **Provenance tracking** for all claim sources

## Scope & Authority

### **Universal Application**
```yaml
scope:
  platform_documentation:
    - "CLAUDE.md"
    - "AGENTS.md"
    - "README.md"
    - ".aiad/**/*.md"
    - ".claude/**/*.md"
    - "docs/**/*.md"
    - "sites/**/*.md"

  system_claims:
    - "Platform statistics (agents, commands, apps, LOC)"
    - "Performance metrics and benchmarks"
    - "Quality scores and compliance rates"
    - "Security features and compliance"
    - "Capability assertions and feature claims"

  agent_outputs:
    - "All AI-generated content with factual claims"
    - "Agent response validation requirements"
    - "Cross-agent claim consistency verification"

authority_level:
  clearance: "COSMIC"
  violations: "ZERO_TOLERANCE"
  exceptions: "NONE_PERMITTED"
  override: "ARCHER_SUPREME_ONLY"
```

### **Enforcement Hierarchy**
1. **ARCHER SUPREME** (COSMIC CLEARANCE) - Ultimate NCLB authority
2. **Universal Doctrine Enforcement** - Automatic validation gates
3. **Dynamic Evidence Collection System** - Real-time data gathering
4. **CI/CD Pipeline Gates** - Blocks unverified claims
5. **Pre-Commit Hooks** - Local evidence validation

## Evidence Classification System

### **E1: Code Evidence (PRIMARY)**
```yaml
code_evidence:
  file_existence: "Required files exist in specified paths"
  symbol_presence: "Functions/modules/types exist as claimed"
  implementation_verification: "Actual code matches claimed functionality"
  test_coverage: "Claims backed by comprehensive test suites"

validation_methods:
  grep_search: "Symbol and pattern detection"
  ast_analysis: "Abstract syntax tree validation"
  test_execution: "Functional verification through tests"
  code_metrics: "Quantitative code analysis"
```

### **E2: Operational Evidence (SECONDARY)**
```yaml
operational_evidence:
  live_metrics: "Real-time system performance data"
  log_analysis: "Historical operational behavior"
  monitoring_data: "Infrastructure health and capacity"
  deployment_status: "Current system state and configuration"

validation_methods:
  api_queries: "Live system data collection"
  log_parsing: "Historical data analysis"
  metrics_aggregation: "Performance data synthesis"
  health_checks: "System availability verification"
```

### **E3: Test Evidence (CRITICAL)**
```yaml
test_evidence:
  unit_tests: "Individual component functionality verification"
  integration_tests: "Cross-component interaction validation"
  performance_tests: "Benchmark and load testing results"
  security_tests: "Vulnerability and compliance testing"

validation_methods:
  test_execution: "Continuous test suite running"
  coverage_analysis: "Code coverage measurement"
  benchmark_running: "Performance measurement"
  security_scanning: "Automated security validation"
```

### **E4: Documentation Evidence (SUPPORTING)**
```yaml
documentation_evidence:
  architectural_docs: "System design documentation"
  api_specifications: "Interface and protocol definitions"
  user_guides: "Feature usage documentation"
  compliance_reports: "Regulatory and standard adherence"

validation_methods:
  cross_reference: "Documentation consistency checking"
  link_validation: "Reference integrity verification"
  version_sync: "Documentation currency validation"
  completeness_check: "Required documentation presence"
```

## Dynamic Data Collection Architecture

### **Real-Time Statistics Engine**
```yaml
statistics_engine:
  agent_discovery:
    method: "ETS table scanning + file system enumeration"
    source: "apps/*/lib/**/agents/*.ex pattern matching"
    validation: "Module loading and behaviour verification"
    refresh: "on_commit + hourly_background"

  command_discovery:
    method: "Mix task enumeration + AIAD command registry"
    source: "lib/mix/tasks/*.ex + .aiad/commands/*.cmd.md"
    validation: "Command definition and parameter validation"
    refresh: "on_commit + hourly_background"

  app_enumeration:
    method: "Umbrella app discovery + mix.exs parsing"
    source: "apps/*/mix.exs + mix.lock dependency analysis"
    validation: "Compilation success and dependency resolution"
    refresh: "on_commit + daily_background"

  quality_metrics:
    method: "Quality gate system integration"
    source: "mix quality.status + .claude/quality-dna/*.json"
    validation: "Quality score calculation and trend analysis"
    refresh: "on_commit + real_time"

  performance_data:
    method: "Telemetry aggregation + benchmark execution"
    source: "apps/prismatic_telemetry + benchee results"
    validation: "Performance trend analysis and regression detection"
    refresh: "hourly_background + on_performance_test"
```

### **Evidence Aggregation Pipeline**
```yaml
evidence_pipeline:
  collection_phase:
    - "Parallel data source querying"
    - "Evidence quality validation"
    - "Timestamp and provenance tracking"
    - "Conflict detection and flagging"

  validation_phase:
    - "Cross-source verification"
    - "Historical trend analysis"
    - "Anomaly detection"
    - "Evidence confidence scoring"

  synthesis_phase:
    - "Multi-source evidence combination"
    - "Uncertainty quantification"
    - "Claim strength assessment"
    - "Recommendation generation"

  publication_phase:
    - "Documentation update automation"
    - "Claim registry maintenance"
    - "Stakeholder notification"
    - "Audit trail generation"
```

## Claim Validation Framework

### **Automated Claim Detection**
```yaml
claim_detection:
  pattern_recognition:
    - "Numeric assertions (X agents, Y commands, Z apps)"
    - "Performance claims (faster, better, more efficient)"
    - "Quality assertions (100% coverage, zero violations)"
    - "Capability statements (supports X, provides Y)"

  extraction_methods:
    regex_patterns: "Statistical claim pattern matching"
    nlp_analysis: "Natural language claim identification"
    semantic_parsing: "Contextual claim understanding"
    template_matching: "Documentation template claim extraction"

  validation_triggers:
    - "File modification in documentation"
    - "Git commit with documentation changes"
    - "Scheduled periodic validation"
    - "Manual validation request"
```

### **Evidence Linking System**
```yaml
evidence_linking:
  claim_evidence_mapping:
    method: "Automated evidence discovery for detected claims"
    sources: "Code, tests, metrics, documentation, operational data"
    confidence: "Multi-source validation with uncertainty quantification"

  verification_protocols:
    strength_levels: ["definitive", "strong", "moderate", "weak", "unsupported"]
    update_frequency: "real_time + scheduled + on_demand"
    conflict_resolution: "evidence_hierarchy + expert_review + archer_supreme"

  maintenance_automation:
    stale_detection: "Evidence age tracking and staleness alerts"
    refresh_scheduling: "Automated evidence refresh based on criticality"
    quality_monitoring: "Evidence quality degradation detection"
```

## Validation Commands & Integration

### **Core NCLB Commands**
```bash
# Universal NCLB validation
just validate-nclb              # Comprehensive claim validation
just validate-nclb-evidence     # Evidence completeness check
just validate-nclb-consistency  # Cross-platform consistency
just validate-nclb-freshness    # Evidence staleness detection

# Dynamic data collection
just collect-platform-stats     # Refresh all platform statistics
just collect-evidence-all       # Complete evidence refresh
just detect-claim-changes       # Identify new/modified claims

# Integrated validation
just validate-doctrine          # Full doctrine (3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL)
just enforce-quality            # Quality + evidence validation
```

### **Mix Task Integration**
```bash
# Elixir/Phoenix NCLB integration
mix nclb.validate              # Universal NCLB compliance validation
mix nclb.collect              # Dynamic evidence collection
mix nclb.analyze              # Claim-evidence analysis
mix nclb.report               # Comprehensive validation report
mix nclb.fix                  # Automated claim correction where possible

# Specialized tasks
mix nclb.discover_claims      # Automatic claim detection
mix nclb.link_evidence       # Evidence linking automation
mix nclb.monitor             # Real-time validation monitoring
```

## Agent Compliance Requirements

### **All Agents MUST**
```yaml
claim_validation:
  constraint: "All agent outputs with factual claims must be evidence-validated"
  validation: "Real-time claim verification before response generation"
  sources: "Dynamic evidence collection from platform systems"
  fallback: "Uncertainty acknowledgment when evidence insufficient"

evidence_integration:
  constraint: "Agents must use live platform data, not hardcoded values"
  collection: "Real-time system queries for current statistics"
  verification: "Multi-source evidence aggregation for claim support"
  tracking: "Evidence provenance and confidence scoring"

accuracy_maintenance:
  constraint: "Agent responses must reflect current platform reality"
  monitoring: "Continuous claim accuracy tracking"
  correction: "Automatic correction when evidence contradicts claims"
  escalation: "ARCHER SUPREME resolution for complex evidence conflicts"
```

### **Agent-Specific NCLB Implementations**
```yaml
archer_supreme:
  responsibility: "Ultimate NCLB authority and evidence arbitration"
  authority: "Final decisions on evidence conflicts and claim validity"
  monitoring: "Real-time NCLB compliance across all agents and systems"

platform_statistics_agent:
  responsibility: "Dynamic platform statistics collection and maintenance"
  data_sources: "ETS registries, file system, database, operational metrics"
  automation: "Continuous statistics refresh and validation"

evidence_validation_agent:
  responsibility: "Evidence quality assessment and verification"
  validation: "Multi-source evidence cross-validation"
  reporting: "Evidence quality and confidence reporting"

claim_detection_agent:
  responsibility: "Automatic claim identification in documentation"
  analysis: "Natural language processing for claim extraction"
  linking: "Automated claim-evidence relationship establishment"
```

## Testing & Validation Infrastructure

### **NCLB Testing Framework**
```yaml
test_categories:
  claim_detection_tests:
    purpose: "Validate automatic claim identification"
    scope: "Documentation parsing, pattern recognition, NLP analysis"
    automation: "Continuous testing with documentation changes"

  evidence_collection_tests:
    purpose: "Validate dynamic data collection systems"
    scope: "Platform statistics, metrics aggregation, data freshness"
    automation: "Real-time testing with system state changes"

  validation_pipeline_tests:
    purpose: "Test end-to-end claim validation workflow"
    scope: "Claim detection → evidence collection → validation → reporting"
    automation: "Comprehensive integration testing"

  consistency_tests:
    purpose: "Cross-platform claim consistency validation"
    scope: "Documentation synchronization, multi-source agreement"
    automation: "Cross-reference testing across all documentation"
```

### **Performance Requirements**
```yaml
performance_targets:
  claim_detection_speed: "<5s for full documentation scan"
  evidence_collection_latency: "<30s for complete platform statistics"
  validation_pipeline_throughput: ">100 claims/minute processing"
  consistency_check_duration: "<60s for full platform validation"

accuracy_targets:
  claim_detection_precision: ">95% true positive rate"
  evidence_validation_accuracy: ">99% correct evidence linking"
  false_positive_rate: "<1% for automated validation"
  coverage_completeness: ">99% of claims have evidence links"
```

## Enforcement Levels

### **V1: Critical Violations (SESSION TERMINATION)**
- Unsubstantiated claims in platform documentation
- False or misleading performance/capability assertions
- Hardcoded statistics contradicting live platform data
- Agent outputs with unverified factual claims

### **V2: Major Violations (COMMIT BLOCKED)**
- Stale evidence older than staleness thresholds
- Claims without sufficient evidence confidence
- Documentation inconsistencies across platform
- Missing evidence links for detected claims

### **V3: Minor Violations (WARNING → BLOCKED AFTER 24H)**
- Evidence quality below optimal thresholds
- Partial automation in claim validation
- Performance degradation in validation systems
- Sub-optimal claim detection coverage

## Migration Strategy

### **Implementation Phases**
- ✅ **Phase 1**: Core documentation NCLB integration (CLAUDE.md, AGENTS.md)
- ✅ **Phase 2**: Universal doctrine establishment (3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL)
- 🔄 **Phase 3**: Dynamic evidence collection infrastructure
- 📋 **Phase 4**: Automated claim detection and validation pipeline
- 📋 **Phase 5**: Agent ecosystem NCLB compliance implementation
- 📋 **Phase 6**: Real-time monitoring and continuous validation

### **Rollout Strategy**
```yaml
week_1: "Policy establishment and dynamic data collection infrastructure"
week_2: "Claim detection automation and evidence linking systems"
week_3: "Agent compliance implementation and validation integration"
week_4: "Real-time monitoring, performance optimization, full automation"

success_metrics:
  claim_validation_coverage: ">99% of platform claims evidence-linked"
  evidence_freshness: "<24 hours average evidence age"
  validation_automation: ">95% automated validation coverage"
  platform_accuracy: ">99.9% claim accuracy rate"
```

## Exception Protocols

**THERE ARE NO EXCEPTIONS TO NCLB COMPLIANCE.**

Any claim, assertion, or statement that cannot achieve evidence validation:
1. **MUST** be removed from platform documentation
2. **MUST** be qualified with uncertainty indicators if evidence insufficient
3. **MUST** be replaced with verifiable alternatives
4. **CANNOT** be published, committed, or communicated until evidence-backed

### **Evidence Achievement Process**
1. **Identify unverified claim** through automated detection
2. **Engage evidence collection systems** for supporting data
3. **Implement dynamic validation** with automated refresh
4. **Verify multi-source evidence** through comprehensive validation
5. **Document evidence provenance** for transparency and audit

## Quality Metrics & Monitoring

### **Current Targets**
```yaml
targets:
  claim_validation_coverage: 100%        # All claims evidence-backed
  evidence_freshness: "<24 hours"        # Maximum evidence age
  validation_accuracy: ">99.9%"          # Evidence validation precision
  platform_consistency: 100%             # Cross-platform claim consistency
  automation_coverage: ">95%"            # Automated validation rate

monitoring:
  frequency: "Real-time + continuous background"
  dashboard: "/admin/nclb-compliance-dashboard"
  alerts: "Immediate notification of evidence failures"
  escalation: "ARCHER SUPREME for evidence conflicts"
```

### **Success Indicators**
```yaml
quality_metrics:
  false_claim_rate: "<0.01% of all platform claims"
  evidence_staleness: "<1% of evidence sources stale"
  validation_failures: "<0.1% validation failure rate"
  consistency_violations: "0 cross-platform inconsistencies"
  automation_reliability: ">99.5% automated validation success"
```

## Authority Matrix

### **Decision Authority**
```yaml
authority_hierarchy:
  COSMIC_CLEARANCE:
    authority: "ARCHER SUPREME"
    scope: "All NCLB decisions, evidence arbitration, claim validity"
    override: "Ultimate authority over all evidence and claim matters"

  VALIDATION_AUTHORITY:
    authority: "NCLB Validation Systems + Evidence Collection"
    scope: "Automated validation, evidence collection, consistency checking"
    escalation: "ARCHER SUPREME for evidence conflicts"

  TECHNICAL_AUTHORITY:
    authority: "NCLB Specialist Agents + Quality Gates"
    scope: "Implementation details, validation logic, evidence processing"
    escalation: "Validation Authority for policy interpretation"

  OPERATIONAL_AUTHORITY:
    authority: "Development Teams + Documentation Maintainers"
    scope: "Day-to-day claim maintenance, evidence updates"
    escalation: "Technical Authority for guidance"
```

## Resources & Integration

### **Infrastructure Components**
- **Evidence Collection Engine**: `lib/prismatic/nclb/evidence_collector.ex`
- **Claim Detection System**: `lib/prismatic/nclb/claim_detector.ex`
- **Validation Pipeline**: `lib/prismatic/nclb/validation_pipeline.ex`
- **Dynamic Statistics**: `lib/prismatic/nclb/statistics_engine.ex`

### **Validation Tools**
- **Comprehensive Validation**: `scripts/validate-nclb-complete.sh`
- **Evidence Collection**: `scripts/collect-platform-evidence.sh`
- **Claim Detection**: `scripts/detect-documentation-claims.sh`
- **Consistency Checking**: `scripts/validate-cross-platform-consistency.sh`

### **Integration Points**
- **Pre-commit Hooks**: `.githooks/pre-commit.d/90-nclb-validation`
- **CI/CD Pipeline**: `just validate-nclb` in quality gates
- **Quality System**: Integration with universal quality enforcement
- **Agent Framework**: NCLB compliance in all agent outputs

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Evidence Standards](/claims/)

---

**Policy Version**: 1.0.0
**Enforcement**: ULTRA-MANDATORY
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Doctrine**: 3NL + NMND + NWB + FLLM + M5M + NCLB + TACH + ZERO + PERF + SEAL + DEPS + DOCS + OTEL
**Status**: ACTIVE (Universal NCLB enforcement framework established)

*Precision through evidence. Accuracy through validation. Excellence through NCLB.*