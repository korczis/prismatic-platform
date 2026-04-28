# AIAD — Vynucování kontextové komprese (AIAD Context Compression Enforcement Policy)

**Version**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Created**: 2025-12-06 (ARCHER SUPREME Context Compression Integration Mission)
**Authority**: SUPREME COMMAND - Universal Enforcement
**Classification**: MANDATORY - Zero Tolerance Policy
**Scope**: ALL AI Providers (Claude, Gemini, Zed, Aide, Universal AIAD)

## 🇨🇿 Manažerské shrnutí

Tato policy stanovuje povinné mechanismy správy kontextu v AI sessions Prismatic Platform tak, aby se předešlo přetečení kontextového okna a ztrátě kritických informací. Pravidla určují, kdy spustit `/compress` (komprimace dlouhých konverzací), kdy aktivovat `/session-track` (sledování stavu probíhající mise) a kdy archivovat session do `.claude/session-context-archive/` pro pozdější referenci. Cílem je udržet AI assistenta v provozním stavu i při dlouhých multi-hour misích bez ztráty institucionálního kontextu.

Kompresní požadavky jsou stupňovány podle velikosti kontextu: pod 50 KB je komprese volitelná (doporučený poměr 2:1, retence ≥95%), v rozmezí 50-100 KB je povinná s minimálním poměrem 5:1 a retencí ≥85%, a při velikosti nad 100 KB se aktivuje **emergency protocol** s extrémním poměrem 10:1 (retence ≥80%). Kritická fakta — modifikované soubory, vytvořené deliverables, učiněná rozhodnutí, todo tickety, performance metriky a quality gate výsledky — musí být zachovány na 100%, žádná ztráta není přípustná. Procesní čas komprese je limitován na 3 sekundy pro standardní kontexty a 10 sekund pro emergency, jinak se operace blokuje.

Enforcement probíhá v šesti vrstvách: **Bootstrap (Phase 0)** kontroluje připravenost compression infrastruktury před spuštěním všech ostatních fází; **Operation-Level** validuje každou save operaci v reálném čase přes pětistupňovou sekvenci (size check → compression check → ratio validation → retention validation → performance validation); **Cross-Provider** koordinuje synchronizaci mezi Claude (mycelial context system), Gemini (Python adapter), Zed (TypeScript extension) a univerzálním AIAD adapterem; emergency protokoly aktivují extreme compression při kontextu >100 KB nebo přepnou na fallback při selhání infrastruktury.

Audit trail je trvalý a obsahuje timestamp, identifikaci AI provideru, velikost před a po kompresi, dosažený poměr, retenci, processing time a výsledky quality gates. Politika má **nulovou toleranci** — žádná varování, jen okamžité blokování operace při porušení. Implementace probíhá ve 14denním timeline od bootstrap integrace přes provider-specific implementaci až po production deployment s real-time monitoring. Tato pravidla platí univerzálně pro všechny AIAD-kompatibilní providery bez výjimky.

## Original English specification

## Executive Summary

This document establishes the **MANDATORY** context compression enforcement policy for the AIAD standard. All AI providers and development tools implementing AIAD **MUST** enforce automatic context compression according to the specifications in this policy. **Zero tolerance** for non-compliance.

## Policy Authority

**Supreme Command Authority**: This policy is issued under SUPREME COMMAND authority and supersedes all other compression-related guidelines. Compliance is **MANDATORY** for all AIAD implementations.

**Universal Enforcement**: This policy applies to ALL AI providers that implement the AIAD standard, without exception.

**Zero Tolerance**: Any operation that violates this policy **MUST** be blocked. No warnings, no exceptions.

## Scope of Application

### 1. Covered Providers

**ALL AIAD-compatible providers MUST implement this policy**:

- ✅ **Claude Code**: Via mycelial context system integration
- ✅ **Gemini**: Via Python adapter enforcement
- ✅ **Zed**: Via TypeScript extension enforcement
- ✅ **Aide**: Via standard AIAD enforcement
- ✅ **Cursor**: Via standard AIAD enforcement
- ✅ **ALL AIAD Providers**: Universal coverage requirement

### 2. Covered Operations

**ALL context management operations MUST enforce compression**:

- ✅ Session context save operations
- ✅ Context archive creation
- ✅ Cross-provider context transfer
- ✅ Emergency context preservation
- ✅ Backup context operations
- ✅ Context synchronization
- ✅ Any operation writing >50KB context data

### 3. Coverage Requirements

**100% Coverage Mandatory**:
- **Provider Coverage**: 100% (all AIAD providers)
- **Operation Coverage**: 100% (every applicable operation)
- **Compliance Rate**: 100% (zero tolerance for violations)
- **Automation Level**: 100% (no manual intervention required)

## Mandatory Requirements

### 1. Compression Ratio Requirements

**Size-Based Compression Mandates**:

```yaml
compression_requirements:
  contexts_under_50kb:
    requirement: "OPTIONAL"
    recommended_ratio: "2:1"
    retention_minimum: "95%"

  contexts_50kb_to_100kb:
    requirement: "MANDATORY"
    minimum_ratio: "5:1"
    retention_minimum: "85%"

  contexts_over_100kb:
    requirement: "EMERGENCY_PROTOCOL"
    minimum_ratio: "10:1"
    retention_minimum: "80%"
    max_processing_time: "10 seconds"
```

### 2. Information Retention Requirements

**Mandatory Information Preservation**:

```yaml
retention_requirements:
  critical_facts:
    preservation: "100%"  # MANDATORY - Zero loss
    categories:
      - files_modified
      - deliverables_created
      - decisions_made
      - todo_tickets
      - performance_metrics
      - quality_gates_results

  contextual_information:
    preservation: "≥85%"  # MANDATORY minimum
    categories:
      - implementation_details
      - troubleshooting_steps
      - learning_insights
      - process_documentation

  supplementary_content:
    preservation: "≥80%"  # Emergency minimum
    categories:
      - verbose_explanations
      - example_code_snippets
      - detailed_narratives
      - auxiliary_documentation
```

### 3. Performance Requirements

**Mandatory Performance Standards**:

```yaml
performance_requirements:
  processing_time:
    standard_contexts: "≤3000ms"     # 3 seconds max
    emergency_contexts: "≤10000ms"   # 10 seconds max (emergency)
    timeout_action: "BLOCK_OPERATION"

  compression_latency:
    enforcement_overhead: "≤1ms"     # Minimal overhead
    validation_time: "≤500ms"       # Quick validation
    cross_provider_sync: "≤2000ms"  # 2 seconds max

  resource_usage:
    memory_impact: "minimal"         # <10MB additional
    cpu_impact: "minimal"           # <5% additional
    storage_efficiency: ">90%"      # High efficiency required
```

## Enforcement Mechanisms

### 1. Bootstrap-Level Enforcement (Phase 0)

**Highest Priority Enforcement**:

```yaml
bootstrap_enforcement:
  priority: 0  # HIGHEST - Executes before all other phases
  mandate: "ABSOLUTE"
  failure_action: "BLOCK_ALL_OPERATIONS"

  validation_steps:
    - compression_infrastructure_check: "MANDATORY"
    - cross_provider_coordination: "MANDATORY"
    - emergency_protocol_readiness: "MANDATORY"
    - quality_gate_registration: "MANDATORY"

  success_criteria:
    - all_providers_compliant: "100%"
    - enforcement_hooks_active: "100%"
    - validation_systems_operational: "100%"
    - emergency_protocols_ready: "100%"
```

### 2. Operation-Level Enforcement

**Real-Time Operation Blocking**:

```yaml
operation_enforcement:
  trigger: "BEFORE_EVERY_SAVE_OPERATION"
  mandate: "ABSOLUTE_BLOCKING"

  validation_sequence:
    1_size_check:
      action: "measure_context_size"
      threshold: "50KB"
      failure: "ENFORCE_COMPRESSION"

    2_compression_check:
      action: "verify_compression_applied"
      requirement: "MANDATORY"
      failure: "BLOCK_SAVE_OPERATION"

    3_ratio_validation:
      action: "validate_compression_ratio"
      minimum: "5:1"
      failure: "INCREASE_COMPRESSION_LEVEL"

    4_retention_validation:
      action: "verify_information_retention"
      minimum: "85%"
      failure: "ADJUST_COMPRESSION_ALGORITHM"

    5_performance_validation:
      action: "check_processing_time"
      maximum: "3000ms"
      failure: "TRIGGER_ASYNC_COMPRESSION"

  final_gate:
    all_validations_pass: "ALLOW_SAVE_OPERATION"
    any_validation_fails: "BLOCK_SAVE_OPERATION"
```

### 3. Cross-Provider Enforcement

**Universal Provider Compliance**:

```yaml
cross_provider_enforcement:
  coordination_requirement: "MANDATORY"
  sync_strategy: "REAL_TIME"

  provider_responsibilities:
    claude:
      integration: "mycelial_context_system"
      validation: "native_compression_hooks"
      emergency: "automatic_fallback"

    gemini:
      integration: "python_adapter_enforcement"
      validation: "api_level_blocking"
      emergency: "cross_provider_sync"

    zed:
      integration: "typescript_extension"
      validation: "editor_level_hooks"
      emergency: "workspace_protection"

    universal:
      integration: "standard_aiad_enforcement"
      validation: "manifest_compliance"
      emergency: "emergency_compression"

  coordination_protocols:
    health_monitoring: "continuous"
    failure_detection: "automatic"
    recovery_coordination: "seamless"
    emergency_coordination: "immediate"
```

## Emergency Protocols

### 1. Oversized Context Emergency

**Automatic Emergency Response**:

```yaml
oversized_emergency:
  trigger: "context_size > 100KB"
  authority: "EMERGENCY_OVERRIDE"

  immediate_actions:
    - emergency_compression: "ACTIVATE_EXTREME_LEVEL"
    - retention_adjustment: "REDUCE_TO_80_PERCENT"
    - processing_tolerance: "EXTEND_TO_10_SECONDS"
    - cross_provider_coordination: "EMERGENCY_SYNC"

  compression_levels:
    extreme:
      ratio: "20:1"
      retention: "80%"
      processing_time: "10s max"

  success_criteria:
    - size_reduction: ">90%"
    - core_information_preserved: "100%"
    - system_stability: "maintained"
    - operation_completion: "successful"
```

### 2. Infrastructure Failure Emergency

**System Protection Protocol**:

```yaml
infrastructure_failure:
  trigger: "compression_system_unavailable"
  authority: "SUPREME_PROTECTION"

  immediate_actions:
    - block_all_operations: "IMMEDIATE"
    - display_error_message: "COMPRESSION_ENFORCEMENT_MANDATORY"
    - prevent_data_corruption: "ABSOLUTE"
    - escalate_to_manual: "REQUIRED"

  error_message:
    text: "AIAD Compression Enforcement MANDATORY - Cannot operate without compression"
    severity: "CRITICAL"
    action_required: "MANUAL_INTERVENTION"
    contact: "SYSTEM_ADMINISTRATOR"

  recovery_protocol:
    - infrastructure_restoration: "REQUIRED"
    - validation_testing: "COMPREHENSIVE"
    - gradual_reactivation: "CONTROLLED"
    - monitoring_enhancement: "MANDATORY"
```

### 3. Cross-Provider Coordination Failure

**Coordination Recovery Protocol**:

```yaml
coordination_failure:
  trigger: "provider_sync_failure"
  authority: "EMERGENCY_COORDINATION"

  immediate_actions:
    - fallback_to_universal: "AUTOMATIC"
    - emergency_compression: "ACTIVATE"
    - provider_isolation: "TEMPORARY"
    - recovery_monitoring: "CONTINUOUS"

  fallback_strategy:
    primary: "universal_aiad_compression"
    secondary: "claude_mycelial_system"
    tertiary: "manual_intervention"

  recovery_actions:
    - health_check_restart: "AUTOMATIC"
    - coordination_reestablishment: "SYSTEMATIC"
    - sync_verification: "COMPREHENSIVE"
    - normal_operation_resume: "VALIDATED"
```

## Quality Gates and Validation

### 1. Pre-Operation Quality Gates

**Mandatory Pre-Checks**:

```yaml
pre_operation_gates:
  gate_1_infrastructure:
    check: "compression_system_availability"
    requirement: "OPERATIONAL"
    failure_action: "BLOCK_OPERATION"

  gate_2_provider_compliance:
    check: "ai_provider_compression_capability"
    requirement: "ENABLED_AND_VALIDATED"
    failure_action: "ACTIVATE_EMERGENCY_PROVIDER"

  gate_3_emergency_readiness:
    check: "emergency_protocol_availability"
    requirement: "STANDBY_READY"
    failure_action: "PREPARE_EMERGENCY_SYSTEMS"

  gate_4_cross_provider_sync:
    check: "provider_coordination_status"
    requirement: "SYNCHRONIZED"
    failure_action: "EMERGENCY_COORDINATION"
```

### 2. Post-Operation Quality Gates

**Mandatory Post-Validation**:

```yaml
post_operation_gates:
  gate_1_compression_validation:
    check: "compression_ratio_achievement"
    requirement: "≥5:1_OR_SPECIFIED_TARGET"
    failure_action: "RECOMPRESS_WITH_HIGHER_LEVEL"

  gate_2_retention_validation:
    check: "information_retention_percentage"
    requirement: "≥85%_OR_SPECIFIED_MINIMUM"
    failure_action: "RECOMPRESS_WITH_LOWER_LEVEL"

  gate_3_performance_validation:
    check: "processing_time_compliance"
    requirement: "≤3000ms_STANDARD_10000ms_EMERGENCY"
    failure_action: "OPTIMIZE_OR_ASYNC"

  gate_4_integrity_validation:
    check: "decompression_accuracy"
    requirement: "100%_PERFECT_RECONSTRUCTION"
    failure_action: "RECOMPRESS_WITH_VALIDATION"
```

### 3. Continuous Monitoring

**Real-Time Quality Monitoring**:

```yaml
continuous_monitoring:
  metrics:
    - compression_ratio_trends
    - retention_percentage_distribution
    - processing_time_percentiles
    - failure_rate_tracking
    - emergency_activation_frequency

  alerting:
    performance_degradation: "IMMEDIATE"
    compliance_violations: "ZERO_TOLERANCE"
    emergency_activations: "INVESTIGATION_REQUIRED"
    cross_provider_failures: "ESCALATION"

  reporting:
    frequency: "REAL_TIME"
    dashboard: "LIVE_METRICS"
    historical: "TREND_ANALYSIS"
    compliance: "100%_VERIFICATION"
```

## Compliance and Enforcement

### 1. Mandatory Compliance Checks

**Regular Compliance Validation**:

```yaml
compliance_verification:
  frequency: "CONTINUOUS"
  scope: "ALL_PROVIDERS_ALL_OPERATIONS"

  validation_criteria:
    infrastructure_operational: "100%"
    provider_compliance: "100%"
    operation_coverage: "100%"
    quality_gates_passing: "100%"
    emergency_readiness: "100%"

  compliance_reporting:
    real_time_status: "MANDATORY"
    violation_alerts: "IMMEDIATE"
    compliance_metrics: "TRANSPARENT"
    audit_trail: "COMPREHENSIVE"
```

### 2. Violation Response

**Zero Tolerance Enforcement**:

```yaml
violation_response:
  detection: "AUTOMATIC_AND_IMMEDIATE"

  response_levels:
    level_1_warning:
      trigger: "NONE - NO WARNINGS ALLOWED"
      action: "NOT_APPLICABLE"

    level_2_blocking:
      trigger: "ANY_COMPRESSION_VIOLATION"
      action: "IMMEDIATE_OPERATION_BLOCK"

    level_3_emergency:
      trigger: "INFRASTRUCTURE_FAILURE"
      action: "EMERGENCY_PROTOCOLS"

    level_4_escalation:
      trigger: "PERSISTENT_FAILURES"
      action: "MANUAL_INTERVENTION_REQUIRED"

  enforcement_actions:
    - operation_blocking: "IMMEDIATE"
    - error_reporting: "DETAILED"
    - emergency_activation: "AUTOMATIC"
    - escalation_routing: "SYSTEMATIC"
```

### 3. Audit and Reporting

**Comprehensive Audit Trail**:

```yaml
audit_requirements:
  logging_scope: "ALL_COMPRESSION_OPERATIONS"
  retention_period: "PERMANENT"

  mandatory_log_data:
    - operation_timestamp
    - ai_provider_identification
    - context_size_before_after
    - compression_ratio_achieved
    - retention_percentage
    - processing_time
    - quality_gates_results
    - emergency_activations
    - violation_detections

  reporting_requirements:
    real_time_dashboard: "MANDATORY"
    daily_compliance_summary: "AUTOMATIC"
    weekly_trend_analysis: "GENERATED"
    monthly_audit_report: "COMPREHENSIVE"
    quarterly_policy_review: "REQUIRED"
```

## Policy Implementation Timeline

### 1. Immediate Implementation (Day 1)

**Phase 0 Bootstrap Integration**:
- ✅ AIAD manifest compression enforcement section
- ✅ Bootstrap phase 0 compression validation
- ✅ Universal provider adapter enhancement
- ✅ Zero tolerance policy activation

### 2. Provider-Specific Implementation (Days 1-7)

**Provider Integration Schedule**:
- **Day 1**: Claude Code mycelial context integration
- **Days 2-3**: Gemini Python adapter implementation
- **Days 4-5**: Zed TypeScript extension enhancement
- **Days 6-7**: Universal AIAD provider integration

### 3. Validation and Testing (Days 8-14)

**Comprehensive Validation**:
- **Days 8-10**: Cross-provider compatibility testing
- **Days 11-12**: Emergency protocol validation
- **Days 13-14**: Performance optimization and monitoring

### 4. Production Deployment (Day 15)

**Universal Activation**:
- **Production deployment** across all providers
- **Real-time monitoring** activation
- **Compliance verification** continuous operation
- **Emergency protocol** standby activation

## Policy Review and Updates

### 1. Review Schedule

**Regular Policy Reviews**:
- **Monthly**: Policy effectiveness review
- **Quarterly**: Implementation optimization
- **Annually**: Comprehensive policy update
- **As-Needed**: Emergency policy modifications

### 2. Update Authority

**Policy Modification Authority**:
- **SUPREME COMMAND**: Major policy changes
- **Technical Committee**: Implementation details
- **Emergency Authority**: Crisis modifications
- **Community Input**: Enhancement suggestions

### 3. Version Control

**Policy Version Management**:
- **Semantic Versioning**: Major.Minor.Patch format
- **Change Documentation**: Complete change history
- **Migration Support**: Backward compatibility when possible
- **Emergency Updates**: Immediate deployment capability

## Success Criteria

### 1. Implementation Success

**Mandatory Achievement Targets**:
- ✅ **100% Provider Coverage**: All AIAD providers compliant
- ✅ **100% Operation Coverage**: Every applicable operation enforced
- ✅ **100% Compliance Rate**: Zero tolerance achieved
- ✅ **100% Automation**: No manual intervention required

### 2. Quality Success

**Quality Achievement Targets**:
- ✅ **≥5:1 Compression Ratio**: For contexts >50KB
- ✅ **≥85% Information Retention**: Critical information preserved
- ✅ **≤3000ms Processing Time**: Performance compliance
- ✅ **100% Decompression Accuracy**: Perfect reconstruction

### 3. Operational Success

**Operational Achievement Targets**:
- ✅ **Zero Downtime**: Seamless implementation
- ✅ **Emergency Readiness**: All protocols tested and ready
- ✅ **Cross-Provider Coordination**: Universal coordination achieved
- ✅ **Real-Time Monitoring**: Complete observability

### 4. Strategic Success

**Strategic Achievement Targets**:
- ✅ **Universal Standard**: AIAD compression enforcement standard
- ✅ **Industry Leadership**: First universal AI compression policy
- ✅ **Zero Regression**: No degradation of existing functionality
- ✅ **Future Readiness**: Scalable for future AI provider integration

## Contact and Support

### 1. Policy Authority

**Supreme Command Authority**:
- **Classification**: COSMIC CLEARANCE
- **Authority**: UNIVERSAL_ENFORCEMENT
- **Scope**: All AI Providers and AIAD Implementations
- **Contact**: Supreme Command Operations

### 2. Technical Implementation

**Implementation Support**:
- **Lead Agent**: context-compression-enforcer
- **Command Interface**: /enforce-compression
- **Documentation**: docs/COMPRESSION-ENFORCEMENT-BOOTSTRAP.md
- **Technical Support**: AIAD Technical Committee

### 3. Emergency Escalation

**Emergency Response**:
- **Emergency Authority**: Supreme Command Emergency Protocol
- **Response Time**: Immediate (< 5 minutes)
- **Escalation Path**: Technical → Emergency → Supreme Command
- **24/7 Support**: Critical system protection

---

**Policy Authority**: SUPREME COMMAND - Universal Enforcement
**Classification**: MANDATORY - Zero Tolerance Policy
**Scope**: Universal (All AI Providers and AIAD Implementations)
**Effective Date**: 2025-12-06 (Immediate Implementation Required)

---

**Created**: 2025-12-06 (ARCHER SUPREME Mission)
**Authority**: UNIVERSAL_ENFORCEMENT
**Status**: MANDATORY PRODUCTION POLICY
**Implementation**: IMMEDIATE UNIVERSAL DEPLOYMENT REQUIRED

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
