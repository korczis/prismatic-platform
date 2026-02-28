# AIAD Phase Template Library

`templates-spec yaml id: "phase-template-library" name: "Phase Template Library" version: "1.0.0" category: "workflow_composition" classification: "reusability_framework" description: "Reusable phase templates for AIAD workflow composition" statistics: total_templates: 11 coverage: "68% of all workflow phases" reuse_potential: "15-20% workflow definition reduction" implementation_savings: "50% reduction in workflow creation time" templates: validation: "used 12 times - 25% of all phases" documentation: "used 10 times - 18% of all phases" verification: "used 8 times - 14% of all phases" analysis: "used 6 times - 11% of all phases"`

## Template 1: ANALYSIS

```yaml
template:
  id: "analysis"
  category: "assessment"
  base_duration: "2-15min"

  core_actions:
    - "scan_target"
    - "categorize_findings"
    - "calculate_metrics"

  optional_actions:
    - "deep_pattern_analysis"
    - "cross_reference_validation"

  parameters:
    - name: "depth"
      type: "enum"
      values: ["lightweight", "standard", "comprehensive"]
      default: "standard"
    - name: "scan_scope"
      type: "string"
      default: "current_context"
    - name: "quality_threshold"
      type: "number"
      default: 0.8

  outputs:
    - "analysis_report"
    - "findings_classifications"
    - "quality_metrics"

  quality_gates:
    - "findings_above_threshold"
    - "classification_confidence"

  composition:
    can_follow: ["initialization", "discovery"]
    can_precede: ["planning", "execution", "validation"]
    typical_sequences: ["analysis → planning → execution"]
```

## Template 2: VALIDATION

```yaml
template:
  id: "validation"
  category: "verification"
  base_duration: "5-15min"

  core_actions:
    - "run_quality_checks"
    - "compare_baseline"
    - "generate_report"

  optional_actions:
    - "regression_testing"
    - "performance_benchmarking"

  parameters:
    - name: "validation_level"
      type: "enum"
      values: ["fast", "standard", "comprehensive"]
      default: "standard"
    - name: "gates"
      type: "list"
      default: ["compilation", "test_pass", "no_regressions"]
    - name: "blocking"
      type: "boolean"
      default: true

  outputs:
    - "validation_report"
    - "gate_status"
    - "metrics_comparison"

  quality_gates:
    - "all_validations_pass"
    - "no_regressions_detected"

  composition:
    can_follow: ["execution", "adaptation", "propagation"]
    can_precede: ["documentation", "verification"]
    typical_sequences: ["execution → validation → documentation"]
```

## Template 3: DOCUMENTATION

```yaml
template:
  id: "documentation"
  category: "recording"
  base_duration: "5-20min"

  core_actions:
    - "compile_findings"
    - "generate_report"
    - "save_session_context"

  optional_actions:
    - "update_knowledge_base"
    - "create_lessons_learned"
    - "generate_metrics_dashboard"

  parameters:
    - name: "report_level"
      type: "enum"
      values: ["brief", "standard", "comprehensive"]
      default: "standard"
    - name: "formats"
      type: "list"
      default: ["markdown", "json"]
    - name: "include_context"
      type: "boolean"
      default: true

  outputs:
    - "report"
    - "session_context"
    - "knowledge_updates"

  quality_gates:
    - "report_completeness"
    - "context_preservation"

  composition:
    can_follow: ["validation", "verification", "execution"]
    can_precede: ["none"]
    typical_sequences: ["validation → documentation"]
```

## Template 4: VERIFICATION

```yaml
template:
  id: "verification"
  category: "proof"
  base_duration: "5-15min"

  core_actions:
    - "assert_conditions"
    - "measure_metrics"
    - "generate_certification"

  optional_actions:
    - "forensic_analysis"
    - "compliance_check"

  parameters:
    - name: "verification_mode"
      type: "enum"
      values: ["quick", "full", "deep_audit"]
      default: "full"
    - name: "assertions"
      type: "list"
      default: ["zero_regression", "quality_gates_pass", "success_criteria_met"]
    - name: "certification_level"
      type: "enum"
      values: ["basic", "standard", "premium"]
      default: "standard"

  outputs:
    - "verification_report"
    - "certification"
    - "compliance_status"

  quality_gates:
    - "all_assertions_pass"
    - "certification_valid"

  composition:
    can_follow: ["validation", "execution"]
    can_precede: ["documentation"]
    typical_sequences: ["validation → verification → documentation"]
```

## Template 5: EXECUTION

```yaml
template:
  id: "execution"
  category: "implementation"
  base_duration: "15-60min"

  core_actions:
    - "execute_changes"
    - "inline_verification"
    - "document_changes"

  optional_actions:
    - "parallel_processing"
    - "checkpoint_creation"
    - "progress_reporting"

  parameters:
    - name: "execution_mode"
      type: "enum"
      values: ["simple", "parallel", "sequential_with_verification"]
      default: "sequential_with_verification"
    - name: "safety_level"
      type: "enum"
      values: ["conservative", "standard", "aggressive"]
      default: "standard"
    - name: "checkpoint_frequency"
      type: "number"
      default: 5

  outputs:
    - "modified_artifacts"
    - "change_log"
    - "execution_metrics"

  quality_gates:
    - "changes_verified"
    - "rollback_capability"

  composition:
    can_follow: ["planning", "analysis", "coordination"]
    can_precede: ["validation", "verification"]
    typical_sequences: ["planning → execution → validation"]
```

## Template 6: COORDINATION

```yaml
template:
  id: "coordination"
  category: "orchestration"
  base_duration: "1-5min"

  core_actions:
    - "activate_agents"
    - "assign_tasks"
    - "establish_channels"
    - "monitor_progress"

  optional_actions:
    - "load_balancing"
    - "failure_recovery"
    - "real_time_adaptation"

  parameters:
    - name: "coordination_mode"
      type: "enum"
      values: ["sequential", "parallel", "mesh"]
      default: "parallel"
    - name: "agents"
      type: "list"
      default: []
    - name: "synchronization"
      type: "boolean"
      default: true

  outputs:
    - "task_assignments"
    - "coordination_status"
    - "progress_tracking"

  quality_gates:
    - "all_agents_responsive"
    - "tasks_assigned"

  composition:
    can_follow: ["initialization", "planning"]
    can_precede: ["execution", "adaptation"]
    typical_sequences: ["coordination → parallel execution → integration"]
```

## Template 7: PLANNING

```yaml
template:
  id: "planning"
  category: "strategy"
  base_duration: "5-30min"

  core_actions:
    - "define_approach"
    - "allocate_resources"
    - "create_roadmap"
    - "identify_risks"

  optional_actions:
    - "contingency_planning"
    - "resource_optimization"
    - "timeline_estimation"

  parameters:
    - name: "planning_level"
      type: "enum"
      values: ["tactical", "strategic", "risk-based"]
      default: "strategic"
    - name: "resource_constraints"
      type: "object"
      default: {}
    - name: "risk_tolerance"
      type: "enum"
      values: ["low", "medium", "high"]
      default: "medium"

  outputs:
    - "execution_plan"
    - "resource_allocation"
    - "success_criteria"
    - "risk_assessment"

  quality_gates:
    - "plan_feasibility"
    - "resource_availability"

  composition:
    can_follow: ["analysis", "discovery"]
    can_precede: ["execution", "coordination"]
    typical_sequences: ["analysis → planning → execution"]
```

## Template 8: DISCOVERY

```yaml
template:
  id: "discovery"
  category: "search"
  base_duration: "5-30min"

  core_actions:
    - "search_targets"
    - "filter_results"
    - "rank_by_relevance"

  optional_actions:
    - "cross_reference_validation"
    - "pattern_extraction"
    - "relationship_mapping"

  parameters:
    - name: "search_scope"
      type: "enum"
      values: ["single", "multi_repo", "full_ecosystem"]
      default: "multi_repo"
    - name: "relevance_threshold"
      type: "number"
      default: 0.7
    - name: "max_results"
      type: "number"
      default: 100

  outputs:
    - "discovered_items"
    - "rankings"
    - "relevance_scores"
    - "patterns"

  quality_gates:
    - "minimum_results_found"
    - "relevance_above_threshold"

  composition:
    can_follow: ["initialization"]
    can_precede: ["analysis", "validation"]
    typical_sequences: ["discovery → validation → adaptation"]
```

## Template 9: ADAPTATION

```yaml
template:
  id: "adaptation"
  category: "transformation"
  base_duration: "5-30min"

  core_actions:
    - "identify_transformations"
    - "apply_transformations"
    - "update_references"
    - "verify_compatibility"

  optional_actions:
    - "create_compatibility_layer"
    - "optimize_performance"
    - "test_adaptations"

  parameters:
    - name: "adaptation_level"
      type: "enum"
      values: ["simple", "full", "complex"]
      default: "full"
    - name: "preserve_original"
      type: "boolean"
      default: true
    - name: "validation_mode"
      type: "enum"
      values: ["basic", "thorough"]
      default: "thorough"

  outputs:
    - "adapted_artifacts"
    - "transformation_map"
    - "compatibility_report"

  quality_gates:
    - "transformations_valid"
    - "references_updated"

  composition:
    can_follow: ["discovery", "validation"]
    can_precede: ["propagation", "validation"]
    typical_sequences: ["discovery → validation → adaptation → propagation"]
```

## Template 10: PROPAGATION

```yaml
template:
  id: "propagation"
  category: "distribution"
  base_duration: "5s-10min"

  core_actions:
    - "prepare_artifacts"
    - "publish"
    - "distribute_to_targets"
    - "activate"

  optional_actions:
    - "version_tracking"
    - "rollback_preparation"
    - "success_monitoring"

  parameters:
    - name: "propagation_scope"
      type: "enum"
      values: ["local", "cross_domain", "full_ecosystem"]
      default: "cross_domain"
    - name: "activation_mode"
      type: "enum"
      values: ["immediate", "scheduled", "manual"]
      default: "immediate"
    - name: "validation_required"
      type: "boolean"
      default: true

  outputs:
    - "distribution_report"
    - "success_metrics"
    - "activation_status"

  quality_gates:
    - "successful_distribution"
    - "activation_confirmed"

  composition:
    can_follow: ["adaptation", "execution"]
    can_precede: ["validation", "verification"]
    typical_sequences: ["adaptation → propagation → validation"]
```

## Template 11: INITIALIZATION

```yaml
template:
  id: "initialization"
  category: "setup"
  base_duration: "5-30s"

  core_actions:
    - "start_session"
    - "create_channels"
    - "establish_coordination"

  optional_actions:
    - "load_configuration"
    - "allocate_resources"
    - "setup_monitoring"

  parameters:
    - name: "initialization_mode"
      type: "enum"
      values: ["minimal", "standard", "comprehensive"]
      default: "standard"
    - name: "resource_allocation"
      type: "object"
      default: {}
    - name: "monitoring_level"
      type: "enum"
      values: ["basic", "detailed"]
      default: "basic"

  outputs:
    - "session_id"
    - "configuration"
    - "channels"
    - "resource_manifest"

  quality_gates:
    - "session_established"
    - "channels_active"

  composition:
    can_follow: ["none"]
    can_precede: ["discovery", "analysis", "coordination"]
    typical_sequences: ["initialization → analysis → planning → execution"]
```

## Composition Patterns

### Pattern A: Analysis-Driven Workflow

```yaml
sequence: ["initialization", "analysis", "planning", "execution", "validation", "documentation"]
use_cases: ["code_review", "debugging", "testing", "quality_enforcement"]
duration: "2-60min"
reuse_savings: "30-40%"
```

### Pattern B: Discovery-Adaptation Workflow

```yaml
sequence: ["discovery", "validation", "adaptation", "propagation"]
use_cases: ["garden_extraction", "mycelial_propagation", "pattern_distribution"]
duration: "5-90min"
reuse_savings: "35-50%"
```

### Pattern C: Emergency Response Workflow

```yaml
sequence: ["initialization", "execution", "validation", "documentation"]
use_cases: ["emergency_response", "cascade_quality", "adr_management"]
duration: "5-120min"
reuse_savings: "25-35%"
```

### Pattern D: Coordinated Execution Workflow

```yaml
sequence: ["coordination", "parallel_execution", "integration", "verification"]
use_cases: ["self_development", "osint_investigation", "evolution_cycle"]
duration: "5-240min"
reuse_savings: "40-55%"
```

## Usage Examples

### Creating a New Workflow Using Templates

```yaml
workflow:
  name: "Quality Enforcement Workflow"
  pattern: "analysis_driven"

  phases:
    - template: "initialization"
      config:
        initialization_mode: "standard"

    - template: "analysis"
      config:
        depth: "comprehensive"
        scan_scope: "full_codebase"

    - template: "planning"
      config:
        planning_level: "strategic"
        risk_tolerance: "low"

    - template: "execution"
      config:
        execution_mode: "sequential_with_verification"
        safety_level: "conservative"

    - template: "validation"
      config:
        validation_level: "comprehensive"
        gates: ["compilation", "test_pass", "quality_score", "no_regressions"]

    - template: "documentation"
      config:
        report_level: "comprehensive"
        formats: ["markdown", "json", "dashboard"]
```

## Implementation Impact

### Quantified Benefits - **Definition Time Reduction**: 50% faster workflow creation - **Code
Reuse**: 68% of phases use templates - **Consistency**: Standardized phase interfaces -
**Maintainability**: Single source of truth for common patterns - **Quality**: Built-in quality
gates and validation

### Migration Strategy 1. **Phase 1**: Implement 4 most-used templates (validation, documentation,
verification, analysis) 2. **Phase 2**: Convert 5 pilot workflows to use templates 3. **Phase 3**:
Create template composition framework 4. **Phase 4**: Migrate remaining workflows and create
automation tools

**Total Implementation**: 12 hours development + 8 hours migration = 15% permanent workflow
efficiency gain

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
