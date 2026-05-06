
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/validate`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /validate - Command Specification

**Command**: `/validate` **Agent**: `quality-gate-enforcer` **Category**: deployment **Priority**:
normal

## Description

Validation and testing orchestration for complex changes with comprehensive quality assurance and
data integrity verification

## Command Specification

`command-spec yaml command-spec: id: "validate" name: "/validate" version: "1.0.0" agent: "quality-gates-specialist" invocation: prefix: "/" argument_hint: "[COMPONENT] [VALIDATION-TYPE]" model: "claude-opus-4.5" tools: [Task, Read, Write, Edit, Grep, Glob, Bash] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "deployment" priority: "normal" source: ".claude/commands/validate.md" migrated_at: "2025-11-13T20:34:41.107476Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **quality-gates-specialist** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Usage Examples

```bash
/validate "user-data-migration" "data-integrity"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# ✅ /validate - Comprehensive Validation Command

| Attribute | Value | |-----------|-------| | **Classification** | VALIDATION ORCHESTRATION | |
**Operational Authority** | Multi-Agent Validation Council | | **Mission Type** | Comprehensive
Validation & Testing | | **Auto-Routing** | INTELLIGENT VALIDATION EXPERT DISCOVERY | | **Output** |
VALIDATION REPORT + TEST RESULTS + COMPLIANCE VERIFICATION |

Comprehensive validation and testing orchestration for complex changes with data integrity
verification and compliance assessment.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Component** | $1
(migration\|adapter\|system\|integration\|data) | | **Validation Type** | $2
(data-integrity\|contract-compliance\|end-to-end\|security\|performance) | | **Agent Discovery** |
AUTOMATIC (QA + domain experts) | | **Validation Scope** | COMPREHENSIVE (functional,
non-functional, compliance) | | **Output Format** | Reports, test results, compliance certificates,
remediation plans |

## Command Workflow

```
USER INPUT: /validate "migration-results" "data-integrity"
    ↓
PHASE 1: VALIDATION PLANNING & AGENT DISCOVERY
    ├── Parse validation component and type
    ├── Identify validation requirements
    ├── Discover relevant validation experts
    ├── Select optimal validation team
    └── Create validation test plan
    ↓
PHASE 2: COMPREHENSIVE VALIDATION SETUP
    ├── Environment preparation
    ├── Test data setup and seeding
    ├── Baseline establishment
    ├── Validation criteria definition
    └── Monitoring instrumentation
    ↓
PHASE 3: MULTI-DIMENSIONAL VALIDATION EXECUTION
    ├── Functional validation tests
    ├── Non-functional validation tests
    ├── Data integrity verification
    ├── Security compliance checks
    └── Performance validation tests
    ↓
PHASE 4: EXPERT VALIDATION COORDINATION
    ├── QA Testing Specialist: Test orchestration
    ├── Migration Specialist: Migration validation
    ├── Database Specialist: Data integrity checks
    ├── Security Expert: Security validation
    └── Performance Engineer: Performance validation
    ↓
PHASE 5: COMPLIANCE & CERTIFICATION
    ├── Regulatory compliance verification
    ├── Contract compliance assessment
    ├── Standard adherence validation
    ├── Quality certification
    └── Acceptance criteria verification
    ↓
PHASE 6: RESULTS ANALYSIS & REMEDIATION PLANNING
    ├── Validation results consolidation
    ├── Issue prioritization and categorization
    ├── Remediation plan generation
    ├── Risk assessment and mitigation
    └── Certification and sign-off
```

## Validation Type Specifications

### Data Integrity Validation

```typescript
interface DataIntegrityValidation {
  target: string;               // Database, migration, dataset
  checks: {
    referential_integrity: boolean;    // Foreign key constraints
    data_consistency: boolean;         // Cross-table consistency
    constraint_validation: boolean;    // Business rule constraints
    completeness_check: boolean;       // Data completeness
    accuracy_verification: boolean;    // Data accuracy
    duplication_detection: boolean;    // Duplicate record detection
  };
  scope: 'schema' | 'data' | 'both';
  baseline: string;             // Baseline for comparison
}
```

### Contract Compliance Validation

```typescript
interface ContractComplianceValidation {
  target: string;               // API, adapter, interface
  contracts: {
    api_contracts: boolean;            // API contract adherence
    behavior_contracts: boolean;       // Behavioral contracts
    performance_contracts: boolean;    // Performance SLAs
    security_contracts: boolean;       // Security requirements
    availability_contracts: boolean;   // Availability SLAs
  };
  standards: string[];          // Compliance standards
  certification_level: 'basic' | 'standard' | 'comprehensive';
}
```

### End-to-End Validation

```typescript
interface EndToEndValidation {
  target: string;               // System, workflow, integration
  scenarios: {
    happy_path: boolean;              // Normal operation flows
    edge_cases: boolean;              // Edge case scenarios
    error_conditions: boolean;        // Error handling flows
    load_conditions: boolean;         // Under load scenarios
    failure_recovery: boolean;        // Failure and recovery
  };
  environments: string[];       // Test environments
  user_journeys: string[];      // User journey validations
}
```

## Agent Discovery Algorithm

### Validation-Specific Agent Selection

```typescript
interface ValidationAgentDiscovery {
  // Phase 1: Core Validation Team (Always Included)
  selectValidationCore(): ValidationTeam {
    return {
      lead: 'qa-testing-specialist',          // Always lead validator
      migration: 'migration-orchestration-specialist', // Migration validation
      database: 'database-core-specialist',   // Data validation
      security: 'security-specialist',        // Security validation
      performance: 'backend-performance-engineer' // Performance validation
    };
  }

  // Phase 2: Component Specialists (Component-Dependent)
  selectComponentExperts(component: string): ComponentExperts {
    const experts = [];

    if (component.includes('storage') || component.includes('adapter')) {
      experts.push('storage-architecture-expert');
    }
    if (component.includes('web') || component.includes('liveview')) {
      experts.push('phoenix-liveview-specialist');
    }
    if (component.includes('api') || component.includes('integration')) {
      experts.push('elixir-core-specialist');
    }
    if (component.includes('migration') || component.includes('legacy')) {
      experts.push('legacy-integration-specialist');
    }

    return experts;
  }

  // Phase 3: Validation Type Specialists (Type-Dependent)
  selectValidationExperts(type: ValidationType): ValidationExperts {
    switch (type) {
      case 'data-integrity':
        return ['database-core-specialist', 'migration-orchestration-specialist'];
      case 'contract-compliance':
        return ['elixir-core-specialist', 'storage-architecture-expert'];
      case 'end-to-end':
        return ['qa-testing-specialist', 'phoenix-liveview-specialist'];
      case 'security':
        return ['security-specialist', 'penetration-testing-specialist'];
      case 'performance':
        return ['backend-performance-engineer', 'performance-optimization-conductor'];
      default:
        return ['qa-testing-specialist'];
    }
  }
}
```

## Multi-Agent Validation Process

### 1. Test Orchestration (qa-testing-specialist)

```elixir
# Test orchestration and coordination
test_orchestration = %{
  test_planning: create_comprehensive_test_plan(),
  test_execution: coordinate_parallel_test_execution(),
  result_aggregation: consolidate_test_results(),
  coverage_analysis: analyze_test_coverage(),
  regression_testing: execute_regression_test_suite(),
  acceptance_testing: run_acceptance_criteria_tests(),
  reporting: generate_comprehensive_test_reports(),
  certification: validate_acceptance_criteria()
}
```

### 2. Migration Validation (migration-orchestration-specialist)

```elixir
# Migration-specific validation
migration_validation = %{
  pre_migration_checks: validate_migration_prerequisites(),
  migration_execution: monitor_migration_process(),
  post_migration_verification: verify_migration_success(),
  rollback_validation: test_rollback_procedures(),
  data_migration_integrity: verify_data_migration_completeness(),
  schema_validation: validate_schema_changes(),
  performance_impact: assess_migration_performance_impact(),
  business_continuity: verify_business_process_continuity()
}
```

### 3. Data Integrity Assessment (database-core-specialist)

```elixir
# Data integrity validation
data_integrity_assessment = %{
  referential_integrity: check_foreign_key_constraints(),
  constraint_validation: verify_check_constraints(),
  data_consistency: validate_cross_table_consistency(),
  completeness_check: verify_data_completeness(),
  accuracy_verification: validate_data_accuracy(),
  duplication_detection: identify_duplicate_records(),
  archival_integrity: verify_data_archival_processes(),
  backup_validation: test_backup_and_restore_procedures()
}
```

### 4. Security Validation (security-specialist)

```elixir
# Security validation checks
security_validation = %{
  authentication_testing: test_authentication_mechanisms(),
  authorization_validation: verify_access_controls(),
  input_validation: test_input_sanitization(),
  encryption_verification: validate_data_encryption(),
  vulnerability_scanning: scan_for_security_vulnerabilities(),
  penetration_testing: conduct_security_penetration_tests(),
  compliance_assessment: verify_security_compliance(),
  audit_trail_validation: test_audit_logging_mechanisms()
}
```

### 5. Performance Validation (backend-performance-engineer)

```elixir
# Performance validation tests
performance_validation = %{
  load_testing: execute_load_performance_tests(),
  stress_testing: conduct_stress_testing(),
  volume_testing: test_high_volume_scenarios(),
  endurance_testing: run_long_duration_tests(),
  scalability_testing: validate_horizontal_scaling(),
  resource_utilization: monitor_resource_consumption(),
  response_time_validation: verify_response_time_SLAs(),
  throughput_testing: measure_system_throughput()
}
```

## Validation Output Format

### Comprehensive Validation Report

```markdown
# ✅ Validation Report: [Component Name]

## Executive Summary
- **Overall Validation Status**: ✅ PASSED
- **Critical Issues**: 0
- **High Priority Issues**: 1
- **Medium Priority Issues**: 3
- **Low Priority Issues**: 7
- **Test Coverage**: 96.8%
- **Data Integrity**: ✅ VERIFIED
- **Compliance Status**: ✅ COMPLIANT

## Validation Scope
- **Component**: Migration Results (Legacy System → Prismatic Platform)
- **Validation Type**: Data Integrity + Contract Compliance
- **Test Environment**: Staging
- **Data Volume**: 2.3M records migrated
- **Validation Duration**: 47 minutes

## Agent Contributions
### QA Testing Specialist (Lead)
- Test orchestration and coordination
- Comprehensive test suite execution
- Results aggregation and reporting

### Migration Orchestration Specialist
- Migration process validation
- Rollback procedure testing
- Business continuity verification

### Database Core Specialist
- Data integrity verification
- Constraint validation
- Performance impact assessment

### Security Specialist
- Security compliance validation
- Access control verification
- Audit trail validation

## Validation Results Summary

### Data Integrity Validation ✅ PASSED
- **Referential Integrity**: ✅ All foreign key constraints valid
- **Data Consistency**: ✅ Cross-table consistency verified
- **Completeness Check**: ✅ 100% data migration completeness
- **Accuracy Verification**: ✅ Sample validation 99.97% accurate
- **Duplication Detection**: ⚠️ 12 duplicate records found (remediated)
- **Constraint Validation**: ✅ All business rules enforced

### Contract Compliance Validation ✅ PASSED
- **API Contracts**: ✅ All endpoints comply with contract specs
- **Behavior Contracts**: ✅ Expected behavior patterns verified
- **Performance Contracts**: ⚠️ 1 SLA violation (99.2% vs 99.5% target)
- **Security Contracts**: ✅ Security requirements fully met
- **Availability Contracts**: ✅ Uptime requirements satisfied

### End-to-End Validation ✅ PASSED
- **Happy Path Scenarios**: ✅ All primary flows validated
- **Edge Cases**: ✅ 47/50 edge cases passing (3 minor issues)
- **Error Conditions**: ✅ Error handling verified
- **Load Conditions**: ⚠️ Performance degradation under peak load
- **Failure Recovery**: ✅ Disaster recovery procedures validated

## Detailed Test Results

### Functional Testing
```

Test Suite: Migration Functional Tests Total Tests: 1,247 Passed: 1,244 (99.8%) Failed: 3 (0.2%)
Skipped: 0

Failed Tests: 1. test_legacy_data_format_conversion - Edge case handling 2.
test_concurrent_migration_handling - Race condition 3. test_large_blob_migration - Memory
optimization needed

```

### Non-Functional Testing
```

Performance Testing: - Load Test: ✅ PASSED (1000 concurrent users) - Stress Test: ⚠️ WARNING
(degradation at 2000+ users) - Volume Test: ✅ PASSED (10M record processing) - Endurance Test: ✅
PASSED (72-hour continuous operation)

Security Testing: - Vulnerability Scan: ✅ CLEAN - Penetration Test: ✅ PASSED - Access Control Test:
✅ PASSED - Data Encryption Test: ✅ PASSED

```

### Data Integrity Verification
```

Data Validation Results: Total Records Validated: 2,347,892 Integrity Checks Passed: 2,347,880
(99.9995%) Issues Identified: 12 duplicate records

Referential Integrity: - Foreign Key Constraints: ✅ 100% valid - Cross-Reference Validation: ✅ All
references resolved - Orphaned Records: 0 found

Business Rule Validation: - Constraint Checks: ✅ All passed - Data Format Validation: ✅ 99.97%
compliant - Business Logic Validation: ✅ All rules enforced

```

## Issues and Remediation

### High Priority Issues (1)
1. **Performance SLA Violation**
   - **Description**: Response time exceeds 99.5% SLA target under peak load
   - **Impact**: Customer experience degradation during peak hours
   - **Root Cause**: Database connection pool saturation
   - **Remediation**: Increase connection pool size, implement connection optimization
   - **Timeline**: 2-4 hours
   - **Assigned**: backend-performance-engineer

### Medium Priority Issues (3)
1. **Edge Case Handling Gap**
   - **Description**: Legacy data format conversion fails for 3 edge cases
   - **Impact**: Manual intervention required for 0.1% of records
   - **Remediation**: Enhance conversion logic for edge cases
   - **Timeline**: 4-6 hours

2. **Concurrent Migration Race Condition**
   - **Description**: Race condition in concurrent migration scenarios
   - **Impact**: Potential data inconsistency in high-concurrency situations
   - **Remediation**: Implement proper locking mechanism
   - **Timeline**: 2-3 hours

3. **Large Blob Memory Optimization**
   - **Description**: Memory usage spike during large blob migration
   - **Impact**: Potential OOM errors for very large files
   - **Remediation**: Implement streaming blob migration
   - **Timeline**: 6-8 hours

### Low Priority Issues (7)
[Detailed list of low priority issues with remediation plans...]

## Compliance Certification

### Regulatory Compliance ✅ CERTIFIED
- **GDPR Compliance**: ✅ Data protection requirements met
- **SOX Compliance**: ✅ Financial data controls verified
- **HIPAA Compliance**: ✅ Healthcare data protection confirmed
- **ISO 27001**: ✅ Information security standards met

### Industry Standards ✅ CERTIFIED
- **PCI DSS**: ✅ Payment card data security compliant
- **SOC 2 Type II**: ✅ Security and availability controls verified
- **OWASP Top 10**: ✅ Security vulnerability prevention confirmed

## Quality Gates Status

✅ **Functional Validation**: PASS (99.8% test success rate)
✅ **Data Integrity**: PASS (99.9995% integrity verification)
✅ **Security Validation**: PASS (all security tests passed)
⚠️ **Performance Validation**: WARNING (SLA violation identified)
✅ **Compliance Validation**: PASS (all standards met)
✅ **Contract Compliance**: PASS (all contracts satisfied)

## Acceptance Criteria Verification

### Migration Acceptance Criteria
- [x] Zero data loss during migration
- [x] All business rules enforced post-migration
- [x] Performance within acceptable ranges (99.2% vs 99.5% target)
- [x] Security controls maintained
- [x] Rollback procedures validated
- [x] Business continuity maintained

### System Integration Criteria
- [x] All APIs respond correctly
- [x] Data flows between systems validated
- [x] Error handling mechanisms verified
- [x] Monitoring and alerting functional
- [x] Documentation updated and accurate

## Remediation Plan

### Immediate Actions (Next 24 Hours)
1. **Performance Optimization** (2-4 hours)
   - Increase database connection pool size
   - Implement connection optimization
   - Validate performance improvement

2. **Edge Case Fixes** (4-6 hours)
   - Enhance legacy data conversion logic
   - Test with problematic data samples
   - Validate conversion accuracy

### Short Term Actions (Next Week)
1. **Race Condition Resolution** (2-3 days)
   - Implement proper locking mechanism
   - Test concurrent migration scenarios
   - Validate data consistency

2. **Memory Optimization** (3-4 days)
   - Implement streaming blob migration
   - Test with large file scenarios
   - Monitor memory usage patterns

### Follow-up Validation
- **Re-validation Timeline**: 1 week after remediation
- **Focus Areas**: Performance, edge cases, concurrency
- **Success Criteria**: All issues resolved, SLA compliance restored

## Recommendations

### Process Improvements
1. **Automated Validation Pipeline**
   - Implement continuous validation in CI/CD
   - Add performance regression detection
   - Enhance test coverage monitoring

2. **Enhanced Monitoring**
   - Real-time validation dashboards
   - Proactive issue detection
   - Automated alerting for validation failures

3. **Documentation Enhancement**
   - Validation procedure documentation
   - Troubleshooting guides
   - Best practices documentation

### Technical Improvements
1. **Performance Optimization Framework**
   - Systematic performance baseline establishment
   - Automated performance regression testing
   - Performance budget enforcement

2. **Enhanced Error Handling**
   - Comprehensive error recovery mechanisms
   - Graceful degradation strategies
   - Enhanced logging and monitoring

## Sign-off and Certification

### Validation Team Sign-off
- **Lead Validator**: qa-testing-specialist ✅ APPROVED
- **Migration Specialist**: migration-orchestration-specialist ✅ APPROVED
- **Database Specialist**: database-core-specialist ✅ APPROVED
- **Security Specialist**: security-specialist ✅ APPROVED
- **Performance Engineer**: backend-performance-engineer ⚠️ CONDITIONAL APPROVAL

### Final Certification
**Status**: ⚠️ CONDITIONAL PASS
**Condition**: Performance issues must be resolved within 24 hours
**Re-validation Required**: Yes (performance validation)
**Production Readiness**: Conditional (pending performance fixes)

### Contact Information
- **Validation Lead**: qa-testing-specialist
- **Escalation Contact**: prismatic-supreme-commander
- **Technical Issues**: Respective domain specialists
- **Emergency Contact**: 24/7 on-call rotation
```

## Usage Examples

### Example 1: Migration Validation

```bash
/validate "user-data-migration" "data-integrity"

# Output:
✅ VALIDATION TEAM ASSEMBLED
Lead: qa-testing-specialist
Migration: migration-orchestration-specialist
Database: database-core-specialist
Security: security-specialist

📊 DATA INTEGRITY VALIDATION INITIATED
Target: User data migration (2.3M records)
Scope: Referential integrity + Business rules + Completeness
Duration: Estimated 45-60 minutes

[Comprehensive data integrity verification with detailed reporting]
```

### Example 2: API Contract Validation

```bash
/validate "storage-adapter-api" "contract-compliance"

# Output:
✅ CONTRACT COMPLIANCE VALIDATION
Lead: qa-testing-specialist
Domain: storage-architecture-expert
API: elixir-core-specialist

🔍 API CONTRACT VERIFICATION
Endpoints: 47 validated
Response Formats: JSON Schema compliant
Performance: SLA compliance verified
Security: Authentication/authorization validated

[Detailed contract compliance assessment]
```

### Example 3: End-to-End System Validation

```bash
/validate "osint-investigation-workflow" "end-to-end"

# Output:
✅ END-TO-END VALIDATION INITIATED
Team: 6 agents deployed
Scope: Complete investigation workflow
Scenarios: 23 user journeys tested

🧪 VALIDATION PROGRESS
Happy Path Tests: ✅ 45/45 passed
Edge Case Tests: ⏳ 12/15 passed
Error Recovery: ✅ 8/8 passed
Load Testing: ⏳ In progress

[Comprehensive end-to-end workflow validation]
```

## Integration with Quality Assurance

### Automated Validation Pipeline

```yaml
# .github/workflows/validation.yml
name: Continuous Validation
on: [push, pull_request]
jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v2
      - name: Component Validation
        run: /validate "changed-components" "contract-compliance"
      - name: Integration Validation
        run: /validate "integration-tests" "end-to-end"
```

### Pre-Deployment Validation

```bash
# deployment/pre-deploy-validation.sh
#!/bin/bash
echo "Pre-deployment validation..."
/validate "migration-scripts" "data-integrity"
/validate "api-changes" "contract-compliance"
/validate "system-integration" "end-to-end"
```

### Quality Gate Integration

```
DEPLOYMENT GATE 1: DATA VALIDATION
├── Data integrity verified
├── Migration validation passed
├── Backup procedures tested
└── PASS/FAIL

DEPLOYMENT GATE 2: CONTRACT VALIDATION
├── API contracts verified
├── Behavior contracts validated
├── Performance SLAs confirmed
└── PASS/FAIL

DEPLOYMENT GATE 3: INTEGRATION VALIDATION
├── End-to-end flows tested
├── Security validation passed
├── Performance validation confirmed
└── PASS/FAIL

ALL GATES MUST PASS FOR DEPLOYMENT APPROVAL
```

---

**SUPREME COMMAND NOTE**: This validation command provides comprehensive quality assurance through
systematic multi-agent validation. All validations include mandatory data integrity verification and
compliance assessment to ensure platform reliability and regulatory compliance.

---

**Migration Information**: - **Source**: .claude/commands/validate.md - **Migrated**:
2025-11-13T20:34:41.109595Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
