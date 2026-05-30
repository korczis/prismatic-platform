# Route Alignment Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Achieve perfect route consistency, eliminate ambiguity
**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: Route Alignment  
**Version**: 1.0.0  
**Classification**: Architecture Harmonization Operations  
**Domain**: Phoenix/LiveView Route Topology  
**Authority**: Route Architecture Command  
**Created**: 2026-05-28  
**Source**: New comprehensive route alignment system

## Workflow Specification

```yaml
workflow-spec:
  id: "route-alignment"
  name: "Route Alignment"
  version: "1.0.0"
  description: "Comprehensive route topology alignment ensuring perfect consistency between Phoenix routes, LiveView mount points, sidebar navigation, breadcrumbs, and security policies"

  agents:
    coordinator: "route-alignment-orchestrator"
    minimum_support:
      - "route_testing_specialist"
      - "phoenix-liveview-specialist"
      - "refactoring-coordinator"
      - "qa-testing-specialist"
    optional_specialists:
      - "architecture-review-specialist"
      - "ui-flowbite-specialist"
      - "security-architect"
      - "llm-prompt-engineer"
      - "database-architecture-specialist"

  commands:
    primary:
      - "route-align"
      - "route-fix"
      - "route-harmonize"
    integration:
      - "/coordinate"
      - "/test"
      - "/fix"
      - "/architect"

  phases:
    - id: "intake_normalization"
      name: "Intent Normalization & Specification"
      duration: "2min"
      entry_criteria:
        - route_source_specified
        - alignment_target_identified
      exit_criteria:
        - route_alignment_spec_complete
        - success_criteria_defined

    - id: "source_discovery"
      name: "Source Path Resolution & Access Validation"
      duration: "3min"
      entry_criteria:
        - route_alignment_spec_complete
      exit_criteria:
        - source_path_validated
        - access_permissions_verified
        - file_dependencies_mapped

    - id: "route_topology_mapping"
      name: "Complete Route Topology Discovery"
      duration: "5min"
      entry_criteria:
        - source_path_validated
      exit_criteria:
        - route_definitions_complete
        - liveview_mounts_mapped
        - security_policies_identified
        - navigation_structure_captured

    - id: "reference_comparison"
      name: "Reference Pattern Comparison"
      duration: "4min"
      entry_criteria:
        - route_topology_complete
      exit_criteria:
        - canonical_pattern_identified
        - deviation_analysis_complete
        - alignment_gap_quantified

    - id: "inconsistency_classification"
      name: "Problem Classification & Severity Assessment"
      duration: "3min"
      entry_criteria:
        - deviation_analysis_complete
      exit_criteria:
        - problems_categorized
        - severity_scores_assigned
        - resolution_complexity_estimated

    - id: "clarification_gate"
      name: "Clarification Gate (Only If Blocked)"
      duration: "0-5min"
      entry_criteria:
        - unresolvable_ambiguity_detected
      exit_criteria:
        - ambiguity_resolved
        - clear_direction_established
      trigger_conditions:
        - multiple_valid_strategies
        - architectural_decision_required
        - user_preference_needed

    - id: "architecture_decision"
      name: "Strategy Selection & Architecture Decision"
      duration: "4min"
      entry_criteria:
        - problems_categorized
        - ambiguity_resolved
      exit_criteria:
        - strategy_selected
        - architecture_rationale_documented
        - tradeoffs_analyzed

    - id: "prompt_synthesis"
      name: "Execution Prompt Generation"
      duration: "3min"
      entry_criteria:
        - strategy_selected
      exit_criteria:
        - execution_prompt_complete
        - context_package_ready
        - agent_assignment_plan_ready

    - id: "validation_plan"
      name: "Testing & Validation Strategy"
      duration: "4min"
      entry_criteria:
        - execution_prompt_complete
      exit_criteria:
        - test_plan_complete
        - validation_criteria_defined
        - rollback_strategy_ready

    - id: "optional_execution"
      name: "Execution (If --execute Flag)"
      duration: "10-30min"
      entry_criteria:
        - execute_flag_set
        - validation_plan_complete
      exit_criteria:
        - changes_implemented
        - tests_pass
        - validation_criteria_met

  triggers:
    - type: "command"
      commands: ["route-align", "route-fix", "route-harmonize"]
    - type: "flag"
      flags: ["--route-inconsistency-detected"]
    - type: "event"
      events: ["route_test_failure", "navigation_mismatch"]

  success_criteria:
    topology_consistency: "100%"
    test_coverage: "all affected routes"
    documentation_complete: true
    rollback_capability: true
    zero_regressions: true
```

## Overview

Route Alignment Workflow provides systematic harmonization of Phoenix/LiveView routing topology, ensuring perfect consistency between route definitions, LiveView mount points, sidebar navigation, breadcrumbs, and security policies across the entire platform.

### Key Features

- **🎯 Complete Topology Discovery** - Maps all route layers (Phoenix router, LiveView mounts, navigation, security)
- **⚡ Intelligent Classification** - Categorizes inconsistencies with severity and complexity scoring
- **🔧 Strategic Execution** - Selects optimal alignment strategy with comprehensive tradeoff analysis
- **🛡️ Safety-First Approach** - Built-in rollback capability and comprehensive validation
- **📊 Comprehensive Documentation** - Full execution context and architecture decision rationale

---

## Phase 1: Intake Normalization

### Purpose
Transform user intent into structured RouteAlignmentSpec with clear success criteria.

### Actions

#### Parse User Intent
```yaml
input_analysis:
  route_source: "extract source path/pattern"
  alignment_target: "canonical route | reference implementation"
  scope: "single route | route group | full topology"
  urgency: "P0 | P1 | P2"
```

#### Generate RouteAlignmentSpec
```elixir
defstruct RouteAlignmentSpec do
  source_path: String.t()
  target_reference: String.t()
  scope: :single | :group | :topology
  alignment_type: :route_def | :liveview_mount | :navigation | :security | :all
  success_criteria: [String.t()]
  constraints: %{timeline: String.t(), breaking_changes: boolean()}
end
```

### Quality Gates
- [ ] Source path clearly identified
- [ ] Alignment target specified
- [ ] Success criteria quantifiable
- [ ] Scope boundaries defined
- [ ] Constraints documented

### Error Handling
- **Ambiguous Intent** → Clarification questions with multiple choice
- **Invalid Source** → Suggest closest matches from route topology
- **Conflicting Requirements** → Priority ranking request

---

## Phase 2: Source Discovery

### Purpose
Validate source path accessibility and map file dependencies.

### Actions

#### Path Resolution
```bash
# Resolve route source
find apps/ -name "*.ex" -path "*/router.ex" | head -10
find apps/ -name "*_live.ex" | grep -E "(index|show|new|edit)_live"
find lib/ -name "*_web.ex" | grep -v test
```

#### Access Validation
```elixir
source_validation = %{
  file_exists: File.exists?(source_path),
  readable: File.stat!(source_path).access in [:read, :read_write],
  git_tracked: System.cmd("git", ["ls-files", source_path]) |> elem(1) == "",
  modification_safe: !String.contains?(source_path, ["node_modules", "deps", "_build"])
}
```

#### Dependency Mapping
```yaml
dependencies:
  direct:
    - router_files: ["apps/*/lib/*_web/router.ex"]
    - liveview_files: ["apps/*/lib/*_web/live/**/*.ex"]
    - controller_files: ["apps/*/lib/*_web/controllers/*.ex"]
  indirect:
    - navigation_components: ["apps/*/lib/*_web/components/navigation/*.ex"]
    - security_policies: ["config/routes_security.exs"]
    - test_files: ["test/**/*_test.exs"]
```

### Quality Gates
- [ ] Source path exists and accessible
- [ ] All dependencies identified
- [ ] No circular dependencies detected
- [ ] Modification permissions verified
- [ ] Git status clean for affected files

### Error Handling
- **File Not Found** → Path suggestions with fuzzy matching
- **Permission Denied** → Alternative access methods or ownership fix
- **Circular Dependencies** → Dependency graph visualization and break suggestions

---

## Phase 3: Route Topology Mapping

### Purpose
Complete discovery of all routing layers with full topological understanding.

### Actions

#### Phoenix Router Discovery
```elixir
route_topology_discovery = %{
  phoenix_routes: extract_phoenix_routes(),
  liveview_mounts: discover_liveview_mounts(),
  nested_routes: map_nested_route_structure(),
  scope_definitions: extract_route_scopes(),
  pipeline_assignments: map_route_pipelines()
}
```

#### LiveView Mount Analysis
```elixir
liveview_analysis = %{
  mount_points: scan_live_mount_declarations(),
  route_patterns: extract_live_route_patterns(),
  session_requirements: analyze_session_dependencies(),
  authentication: map_auth_requirements(),
  authorization: extract_auth_policies()
}
```

#### Navigation Structure Mapping
```yaml
navigation_structure:
  sidebar_links:
    - pattern: "/path/pattern"
      component: "NavigationComponent"
      permissions: ["required", "roles"]
  breadcrumbs:
    - route: "route_name"
      breadcrumb_config: "config"
  menu_hierarchies:
    - parent: "section"
      children: ["child_routes"]
```

#### Security Policy Discovery
```yaml
security_policies:
  route_guards:
    - route_pattern: "/admin/*"
      pipeline: ":admin_required"
      roles: ["admin", "super_admin"]
  session_requirements:
    - scope: ":authenticated"
      session_keys: ["user_id", "permissions"]
```

### Quality Gates
- [ ] All route definitions captured
- [ ] LiveView mounts completely mapped
- [ ] Navigation structure extracted
- [ ] Security policies identified
- [ ] Cross-references validated

### Error Handling
- **Malformed Routes** → Syntax validation with fix suggestions
- **Missing Mount Points** → Discovery suggestions with pattern matching
- **Security Gaps** → Policy completion recommendations

---

## Phase 4: Reference Comparison

### Purpose
Compare current topology against canonical patterns and identify deviations.

### Actions

#### Canonical Pattern Identification
```elixir
canonical_patterns = %{
  resource_routes: load_canonical_resource_pattern(),
  liveview_crud: load_liveview_crud_pattern(), 
  admin_routes: load_admin_route_pattern(),
  api_routes: load_api_route_pattern(),
  security_standard: load_security_policy_standard()
}
```

#### Deviation Analysis
```yaml
deviation_analysis:
  route_naming:
    canonical: "users_path"
    current: "user_path"
    deviation_type: "singular_vs_plural"
    severity: "minor"
  
  mount_consistency:
    canonical: "live '/users', UserLive.Index"
    current: "live '/user', UsersLive.Index"
    deviation_type: "path_controller_mismatch"
    severity: "major"
    
  security_alignment:
    canonical: "pipe_through [:browser, :authenticate_user]"
    current: "pipe_through [:browser]"
    deviation_type: "missing_auth_pipeline"
    severity: "critical"
```

#### Gap Quantification
```elixir
alignment_gaps = %{
  route_consistency_score: calculate_consistency_percentage(),
  missing_patterns: identify_missing_canonical_patterns(),
  extra_patterns: identify_non_canonical_patterns(),
  priority_fixes: rank_by_severity_and_impact()
}
```

### Quality Gates
- [ ] Canonical patterns properly loaded
- [ ] All deviations catalogued
- [ ] Severity scores assigned
- [ ] Impact assessment complete
- [ ] Priority ranking established

### Error Handling
- **No Canonical Pattern** → Generate canonical pattern from best practices
- **Ambiguous Comparison** → Multiple pattern matching with selection
- **Complex Deviations** → Break down into atomic inconsistencies

---

## Phase 5: Inconsistency Classification

### Purpose
Categorize problems with severity assessment and resolution complexity estimation.

### Actions

#### Problem Categorization
```yaml
problem_categories:
  naming_inconsistencies:
    severity: "minor | major"
    examples: ["path vs route names", "plural vs singular"]
    complexity: "low"
    
  structural_misalignment:
    severity: "major | critical"
    examples: ["route hierarchy", "nested resource structure"]
    complexity: "medium"
    
  security_policy_gaps:
    severity: "critical"
    examples: ["missing authentication", "authorization bypasses"]
    complexity: "high"
    
  navigation_disconnects:
    severity: "major"
    examples: ["broken sidebar links", "missing breadcrumbs"]
    complexity: "medium"
```

#### Severity Scoring Matrix
```yaml
severity_matrix:
  critical:
    security_impact: true
    user_facing_broken: true
    data_exposure_risk: true
    score: 9-10
    
  major:
    functionality_broken: true
    user_experience_degraded: true
    maintenance_burden_high: true
    score: 6-8
    
  minor:
    cosmetic_inconsistency: true
    minor_confusion: true
    cleanup_needed: true
    score: 1-5
```

#### Resolution Complexity Assessment
```yaml
complexity_factors:
  technical:
    - breaking_changes_required
    - dependency_modifications_needed
    - test_suite_updates_required
    
  organizational:
    - multiple_team_coordination
    - stakeholder_approval_needed
    - deployment_complexity
    
  timeline:
    - estimated_effort_hours
    - dependency_resolution_time
    - testing_validation_time
```

### Quality Gates
- [ ] All problems properly categorized
- [ ] Severity scores consistent with matrix
- [ ] Complexity factors identified
- [ ] Resolution effort estimated
- [ ] Dependencies mapped

### Error Handling
- **Unclear Severity** → Multi-factor scoring with explanation
- **Complex Interdependencies** → Dependency graph visualization
- **Resource Estimation Uncertainty** → Range estimates with confidence intervals

---

## Phase 6: Clarification Gate

### Purpose
Resolve ambiguities only when workflow is blocked by unresolvable questions.

### Trigger Conditions
```yaml
clarification_triggers:
  multiple_valid_strategies:
    - architectural_decision_fork
    - equivalent_complexity_options
    - user_preference_dependent
    
  insufficient_context:
    - business_logic_assumptions_needed
    - user_workflow_understanding_required
    - performance_requirement_clarification
    
  high_risk_decisions:
    - breaking_change_approval
    - security_policy_modification
    - data_migration_required
```

### Clarification Framework
```yaml
clarification_process:
  question_synthesis:
    - specific_decision_points
    - multiple_choice_options
    - context_explanation
    - impact_assessment
    
  response_validation:
    - answer_consistency_check
    - implications_confirmation
    - follow_up_question_generation
    
  decision_recording:
    - rationale_documentation
    - alternative_options_noted
    - risk_acceptance_recorded
```

### Quality Gates
- [ ] Questions specific and actionable
- [ ] Multiple choice options provided
- [ ] Context clearly explained
- [ ] Impact assessment included
- [ ] Decision properly recorded

### Error Handling
- **Unclear User Response** → Clarification rephrasing with examples
- **Conflicting Requirements** → Priority ranking and tradeoff explanation
- **Incomplete Information** → Progressive disclosure with incremental questions

---

## Phase 7: Architecture Decision

### Purpose
Select optimal alignment strategy with comprehensive tradeoff analysis and documentation.

### Actions

#### Strategy Generation
```yaml
alignment_strategies:
  minimal_change:
    description: "Fix only critical inconsistencies"
    effort: "low"
    risk: "low"
    completeness: "partial"
    
  incremental_alignment:
    description: "Systematic step-by-step harmonization"
    effort: "medium"
    risk: "medium"
    completeness: "high"
    
  comprehensive_refactor:
    description: "Complete topology restructuring"
    effort: "high"
    risk: "high"
    completeness: "complete"
    
  custom_hybrid:
    description: "Tailored approach based on specific constraints"
    effort: "variable"
    risk: "calculated"
    completeness: "optimized"
```

#### Tradeoff Analysis
```yaml
tradeoff_matrix:
  timeline_vs_completeness:
    fast_delivery: "minimal_change | incremental"
    comprehensive_solution: "comprehensive_refactor"
    
  risk_vs_benefit:
    low_risk_tolerance: "minimal_change"
    high_impact_tolerance: "comprehensive_refactor"
    
  maintenance_vs_effort:
    long_term_maintainability: "incremental | comprehensive"
    immediate_effort_minimization: "minimal_change"
```

#### Architecture Decision Record
```yaml
adr_template:
  status: "proposed | accepted | superseded"
  context: "problem description and constraints"
  decision: "chosen strategy and rationale"
  consequences: "positive and negative outcomes"
  alternatives: "other options considered"
  implementation: "execution approach"
  validation: "success criteria and metrics"
```

### Quality Gates
- [ ] Multiple strategies evaluated
- [ ] Tradeoffs clearly analyzed
- [ ] Decision rationale documented
- [ ] Alternative options recorded
- [ ] Implementation approach defined

### Error Handling
- **Strategy Evaluation Deadlock** → Weighted scoring matrix with clear criteria
- **Incomplete Tradeoff Analysis** → Structured impact assessment framework
- **Decision Documentation Gap** → ADR template enforcement with validation

---

## Phase 8: Prompt Synthesis

### Purpose
Generate comprehensive execution prompt with complete context package.

### Actions

#### Context Package Assembly
```yaml
context_package:
  problem_description:
    - root_cause_analysis
    - symptom_documentation
    - impact_assessment
    
  current_state:
    - topology_snapshot
    - file_inventory
    - dependency_map
    
  target_state:
    - desired_topology
    - success_criteria
    - validation_metrics
    
  constraints:
    - timeline_restrictions
    - breaking_change_limitations
    - resource_constraints
```

#### Execution Prompt Template
```yaml
prompt_structure:
  mission_statement:
    - clear_objective
    - success_definition
    - scope_boundaries
    
  technical_context:
    - current_architecture
    - target_architecture
    - transformation_approach
    
  implementation_plan:
    - step_by_step_actions
    - quality_gates
    - validation_checkpoints
    
  safety_measures:
    - rollback_procedures
    - risk_mitigation
    - validation_requirements
```

#### Agent Assignment Plan
```yaml
agent_assignments:
  primary_executor:
    agent: "route-alignment-orchestrator"
    responsibility: "overall coordination and execution"
    
  specialist_support:
    - agent: "phoenix-liveview-specialist"
      responsibility: "LiveView mount and route configuration"
    - agent: "refactoring-coordinator"
      responsibility: "safe code transformation and dependency management"
    - agent: "qa-testing-specialist" 
      responsibility: "comprehensive testing and validation"
```

### Quality Gates
- [ ] Context package complete
- [ ] Execution prompt clear and actionable
- [ ] Agent assignments appropriate
- [ ] Safety measures included
- [ ] Success criteria measurable

### Error Handling
- **Incomplete Context** → Gap identification with specific data collection
- **Unclear Prompt** → Clarity validation with execution simulation
- **Inappropriate Agent Assignment** → Skill matching with capability verification

---

## Phase 9: Validation Plan

### Purpose
Create comprehensive testing and validation strategy with rollback capability.

### Actions

#### Test Strategy Development
```yaml
test_strategy:
  unit_tests:
    - route_definition_tests
    - liveview_mount_tests
    - controller_action_tests
    
  integration_tests:
    - end_to_end_navigation_tests
    - authentication_flow_tests
    - authorization_policy_tests
    
  regression_tests:
    - existing_functionality_preservation
    - performance_impact_validation
    - security_policy_maintenance
    
  manual_validation:
    - user_experience_verification
    - browser_compatibility_check
    - responsive_design_validation
```

#### Validation Criteria Definition
```yaml
validation_criteria:
  functional:
    - all_routes_accessible: true
    - navigation_links_working: true
    - authentication_enforced: true
    - authorization_correct: true
    
  non_functional:
    - page_load_time: "< 250ms"
    - route_resolution_time: "< 10ms"
    - test_suite_runtime: "no increase > 10%"
    
  architectural:
    - naming_consistency: "100%"
    - pattern_compliance: "100%"
    - security_policy_coverage: "100%"
```

#### Rollback Strategy
```yaml
rollback_strategy:
  preparation:
    - git_branch_backup
    - database_migration_backup
    - configuration_snapshot
    
  detection:
    - automated_smoke_tests
    - performance_monitoring
    - error_rate_tracking
    
  execution:
    - automated_rollback_script
    - manual_rollback_procedures
    - communication_plan
    
  validation:
    - rollback_success_verification
    - system_stability_confirmation
    - stakeholder_notification
```

### Quality Gates
- [ ] Comprehensive test coverage planned
- [ ] Validation criteria clearly defined
- [ ] Rollback procedures documented
- [ ] Detection mechanisms in place
- [ ] Communication plan ready

### Error Handling
- **Insufficient Test Coverage** → Coverage gap analysis with test generation
- **Unclear Validation Criteria** → Quantifiable metric definition with baselines
- **Incomplete Rollback Plan** → Risk assessment with mitigation strategy enhancement

---

## Phase 10: Optional Execution

### Purpose
Execute alignment changes when --execute flag is set, with comprehensive monitoring.

### Actions

#### Pre-Execution Validation
```bash
# Environment checks
mix deps.get
mix compile --warnings-as-errors
mix test --failed
mix dialyzer --halt-exit-status

# Git state verification
git status --porcelain | wc -l | grep -q "^0$" # Clean working directory
git branch --show-current | grep -v "main" # Not on main branch
```

#### Execution Monitoring
```yaml
execution_monitoring:
  progress_tracking:
    - phase_completion_percentage
    - time_elapsed_vs_estimated
    - files_modified_count
    
  quality_metrics:
    - test_pass_rate
    - compilation_warnings
    - code_coverage_percentage
    
  risk_indicators:
    - breaking_changes_detected
    - dependency_conflicts
    - performance_regression
```

#### Post-Execution Validation
```bash
# Automated validation suite
mix test --cover
mix credo --strict
mix format --check-formatted
mix dialyzer

# Route-specific validation
mix phx.routes | grep -E "(GET|POST|PUT|DELETE)"
mix test test/integration/route_*_test.exs
curl -I http://localhost:4000/health

# Security validation
mix test test/security/auth_*_test.exs
mix security.audit --routes
```

### Quality Gates
- [ ] Pre-execution environment validated
- [ ] All changes implemented successfully
- [ ] Post-execution tests pass
- [ ] Security validation complete
- [ ] Performance metrics within bounds

### Error Handling
- **Execution Failure** → Automatic rollback with detailed failure analysis
- **Partial Success** → Incremental rollback with state preservation
- **Validation Failure** → Issue classification with remediation recommendations

---

## Integration Points

### MCP Blackboard Communication
```elixir
# Phase state sharing
PrismaticMcp.Blackboard.write("route_alignment_state", %{
  phase: "route_topology_mapping",
  progress: 60,
  findings: %{route_count: 47, inconsistencies: 12},
  timestamp: DateTime.utc_now()
})

# Agent coordination
PrismaticMcp.Blackboard.subscribe("route_alignment_coordination")
```

### GitLab Integration
```yaml
gitlab_integration:
  issue_creation:
    - automatic_issue_generation
    - progress_tracking_updates
    - completion_notification
    
  merge_request:
    - automated_mr_creation
    - validation_results_posting
    - review_assignment
```

### Quality Gate Integration
```bash
# Pre-commit hooks
.githooks/pre-commit.d/route-consistency-check
.githooks/pre-commit.d/navigation-validation

# CI pipeline
mix check.route_alignment
mix test.route_integration
```

---

## Success Metrics

### Primary KPIs
```yaml
success_metrics:
  consistency:
    route_naming_consistency: ">95%"
    navigation_alignment: "100%"
    security_policy_coverage: "100%"
    
  quality:
    test_coverage: ">90%"
    zero_broken_links: true
    zero_auth_bypasses: true
    
  performance:
    alignment_completion_time: "<60 minutes"
    zero_performance_regression: true
    rollback_capability: "<5 minutes"
```

### Operational Excellence
```yaml
excellence_indicators:
  documentation:
    - architecture_decision_recorded
    - execution_plan_comprehensive
    - validation_results_complete
    
  safety:
    - zero_unintended_consequences
    - rollback_tested_and_working
    - risk_mitigation_effective
    
  maintainability:
    - pattern_compliance_established
    - future_inconsistency_prevention
    - team_knowledge_transfer_complete
```

---

## Emergency Protocols

### Critical Failure Response
```yaml
emergency_protocols:
  detection:
    - automated_smoke_test_failure
    - user_reported_critical_issue
    - security_violation_detected
    
  response:
    - immediate_rollback_initiation
    - stakeholder_notification
    - incident_documentation
    
  recovery:
    - root_cause_analysis
    - fix_implementation
    - prevention_measure_deployment
```

### Escalation Matrix
```yaml
escalation_levels:
  level_1_automated:
    - rollback_execution
    - notification_dispatch
    - log_capture
    
  level_2_human:
    - senior_developer_notification
    - stakeholder_communication
    - manual_intervention_request
    
  level_3_emergency:
    - platform_lead_escalation
    - external_support_engagement
    - crisis_management_activation
```

---

## Usage Examples

### Basic Route Fix
```bash
/route-align apps/prismatic_web/lib/prismatic_web/router.ex --target=canonical_crud
```

### Comprehensive Topology Alignment
```bash
/route-harmonize --scope=full_topology --execute --with-tests
```

### Security Policy Alignment
```bash
/route-fix --focus=security_policies --severity=critical --rollback-ready
```

---

## Agent Integration

### Required Agent Capabilities
```yaml
agent_requirements:
  route_alignment_orchestrator:
    - workflow_coordination
    - multi_agent_communication
    - state_management
    - decision_synthesis
    
  route_testing_specialist:
    - test_generation
    - coverage_analysis
    - regression_detection
    - validation_automation
    
  phoenix_liveview_specialist:
    - route_configuration
    - mount_point_management
    - pipeline_configuration
    - security_integration
    
  refactoring_coordinator:
    - safe_code_transformation
    - dependency_management
    - migration_coordination
    - rollback_orchestration
```

### Agent Communication Protocol
```elixir
defmodule RouteAlignmentProtocol do
  @typedoc "Agent communication message"
  @type message :: %{
    from: agent_id(),
    to: agent_id(),
    phase: workflow_phase(),
    action: atom(),
    payload: term(),
    timestamp: DateTime.t()
  }
  
  @doc "Broadcast phase completion"
  def phase_complete(phase, results) do
    PrismaticMcp.Blackboard.broadcast({:phase_complete, phase, results})
  end
  
  @doc "Request specialist assistance"
  def request_assistance(specialist_type, context) do
    PrismaticMcp.Blackboard.request({:assistance, specialist_type, context})
  end
end
```

---

## Quality Assurance

### Continuous Validation
```yaml
continuous_validation:
  automated_monitoring:
    - route_consistency_checks
    - navigation_link_validation
    - security_policy_enforcement
    
  performance_monitoring:
    - route_resolution_timing
    - navigation_performance
    - memory_usage_tracking
    
  regression_detection:
    - functionality_preservation
    - performance_benchmark_comparison
    - security_policy_maintenance
```

### Compliance Framework
```yaml
compliance_requirements:
  platform_standards:
    - phoenix_conventions_adherence
    - liveview_best_practices
    - security_policy_compliance
    
  quality_gates:
    - zero_compilation_warnings
    - comprehensive_test_coverage
    - documentation_completeness
    
  operational_excellence:
    - deployment_safety
    - monitoring_coverage
    - incident_response_readiness
```

---

## Documentation Standards

### Architecture Decision Records
```yaml
adr_requirements:
  decision_context:
    - problem_statement
    - constraints_and_assumptions
    - stakeholder_requirements
    
  solution_analysis:
    - options_evaluated
    - tradeoffs_considered
    - selection_rationale
    
  implementation_plan:
    - execution_strategy
    - validation_approach
    - rollback_procedures
```

### Operational Documentation
```yaml
operational_docs:
  runbook:
    - common_scenarios_handling
    - troubleshooting_procedures
    - escalation_protocols
    
  monitoring:
    - key_metrics_definition
    - alerting_configuration
    - dashboard_setup
    
  maintenance:
    - routine_validation_procedures
    - update_and_upgrade_process
    - capacity_planning_guidance
```

---

## Future Enhancements

### Planned Improvements
```yaml
roadmap:
  phase_2:
    - machine_learning_pattern_detection
    - automated_inconsistency_prevention
    - predictive_architecture_analysis
    
  phase_3:
    - cross_application_topology_management
    - intelligent_refactoring_suggestions
    - automated_performance_optimization
    
  phase_4:
    - ai_driven_architecture_evolution
    - autonomous_consistency_maintenance
    - proactive_pattern_enforcement
```

### Innovation Opportunities
```yaml
innovation_areas:
  automation:
    - self_healing_route_topology
    - intelligent_conflict_resolution
    - automated_documentation_generation
    
  intelligence:
    - pattern_learning_from_codebase
    - anomaly_detection_in_routing
    - optimization_recommendation_engine
    
  integration:
    - ide_plugin_development
    - ci_cd_pipeline_enhancement
    - monitoring_system_integration
```

---

## Conclusion

Route Alignment Workflow provides comprehensive, safety-first approach to achieving perfect routing topology consistency across the Prismatic Platform. Through systematic discovery, analysis, and execution, it ensures architectural harmony while maintaining operational excellence and zero-downtime deployments.

**Status**: ✅ Ready for Production  
**Certification**: [NO MERCY | NO DOUBTS] CERTIFIED  
**Authority**: Route Architecture Command

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)  
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Route Management](/docs/architecture/route-management/)

---

*Built with precision. Optimized for architectural consistency.*  
*Version 1.0.0 | Route Alignment Workflow | NO MERCY, NO DOUBTS | 2026-05-28*