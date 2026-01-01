# AIAD Formal Invariant DSL v1.0.0
# Machine-readable invariant specification for autonomous validation
# Constitutional Court Layer - NO MERCY, NO DOUBTS enforcement
#
# DSL Syntax:
#   INVARIANT_LEVEL <L0|L1|L2> <ENFORCEMENT_ACTION>
#   INVARIANT <ID> "<Name>" <SEVERITY>
#     CONDITION: <formal_logic_expression>
#     VALIDATOR: <validator_function>()
#     ENFORCEMENT: <action>
#     RECOVERY: "<recovery_procedure>"
#     ADR: "<adr_reference>"
#     TIMEOUT: <milliseconds>
#     ENABLED: <true|false>
#
# Formal Logic Notation:
#   forall x: P(x)     - Universal quantification
#   exists x: P(x)     - Existential quantification
#   P -> Q             - Implication
#   P <-> Q            - Biconditional
#   P AND Q            - Conjunction
#   P OR Q             - Disjunction
#   NOT P              - Negation
#   DETERMINISTIC      - Function produces same output for same input
#
# Enforcement Actions:
#   KILL_SWITCH        - Halt all evolution (L0 existential)
#   BLOCK_EVOLUTION    - Block evolution until resolved (L1 consistency)
#   LOG_VIOLATION      - Log and continue (L2 quality)
#   AUTO_CORRECT       - Attempt automatic correction (L2 quality)
#
# Version: 1.0.0
# Last Updated: 2025-12-28
# Doctrine: NO MERCY, NO DOUBTS v2.0.0

METADATA
  VERSION: 1.0.0
  SCHEMA: https://prismatic.dev/schemas/aiad-dsl/v1.0.0
  DOCTRINE: no-mercy-no-doubts
  DOCTRINE_VERSION: 2.0.0
  AUDIT_TRAIL: enabled
  TIMESTAMP: 2025-12-28T00:00:00Z
END_METADATA

RATE_CONTROL
  MAX_EVOLUTIONS_PER_HOUR: 10
  MAX_EVOLUTIONS_PER_DAY: 50
  BURST_LIMIT: 3
  CHECK_INTERVAL_MS: 30000
  COOLDOWN_MS: 300000
END_RATE_CONTROL

KILL_SWITCH
  ENABLED: true
  MANUAL_RESET_REQUIRED: true
  AUTO_RECOVERY_AFTER_MS: 3600000
  TRIGGERS:
    - INVARIANT: I0.1, CONSECUTIVE_FAILURES: 1, TIME_WINDOW_MS: 60000
    - INVARIANT: I0.2, CONSECUTIVE_FAILURES: 1, TIME_WINDOW_MS: 60000
    - INVARIANT: I0.3, CONSECUTIVE_FAILURES: 1, TIME_WINDOW_MS: 60000
  END_TRIGGERS
END_KILL_SWITCH

# ==============================================================================
# L0 INVARIANTS - EXISTENTIAL (Kill Switch)
# Violations immediately halt all autonomous operations
# ==============================================================================

INVARIANT_LEVEL L0 KILL_SWITCH

INVARIANT I0.1 "Reproducibility" CRITICAL
  CONDITION: forall (commit, env): build(commit, env) -> artifact DETERMINISTIC
  DESCRIPTION: System must boot to identical state from same inputs. Mix compile must succeed with zero warnings.
  VALIDATOR: mix_compile_zero_warnings()
  ENFORCEMENT: KILL_SWITCH
  RECOVERY: "git reset --hard HEAD~1 && mix deps.clean --all && mix deps.get && mix compile"
  ADR: docs/DECISIONS/ADR-0001-autonomy-architecture.md
  TIMEOUT: 300000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l0.reproducibility
    MEASUREMENTS: compilation_warnings, compile_time_ms
  END_TELEMETRY
  METADATA:
    PRIORITY: 1
    CRITICAL: true
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I0.2 "Bootability" CRITICAL
  CONDITION: system.start() -> (SUCCESS OR diagnosable_failure)
  DESCRIPTION: Application must start successfully. Supervision tree must initialize without crashes.
  VALIDATOR: application_boot_check()
  ENFORCEMENT: KILL_SWITCH
  RECOVERY: "Review supervision tree startup order. Check config/runtime.exs. Verify all required services."
  ADR: docs/ARCHITECTURE.md#supervision-trees
  TIMEOUT: 60000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l0.bootability
    MEASUREMENTS: boot_time_ms, supervisor_count, process_count
  END_TELEMETRY
  METADATA:
    PRIORITY: 2
    CRITICAL: true
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I0.3 "Audit Continuity" CRITICAL
  CONDITION: forall change: exists audit_record(change)
  DESCRIPTION: Audit trail must be continuous and complete. No gaps in session logging.
  VALIDATOR: audit_chain_verify()
  ENFORCEMENT: KILL_SWITCH
  RECOVERY: "Reconstruct audit chain from git history. Create missing audit records."
  ADR: docs/OPERATIONS.md#audit-trail
  TIMEOUT: 10000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l0.audit
    MEASUREMENTS: session_count, gap_count, last_session_age_ms
  END_TELEMETRY
  METADATA:
    PRIORITY: 3
    CRITICAL: true
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

# ==============================================================================
# L1 INVARIANTS - CONSISTENCY (Block Evolution)
# Violations block evolution until resolved
# ==============================================================================

INVARIANT_LEVEL L1 BLOCK_EVOLUTION

INVARIANT I1.1 "Type Safety" HIGH
  CONDITION: forall type_usage: exists dialyzer_validation(type_usage)
  DESCRIPTION: All @spec annotations must pass Dialyzer. Zero type mismatches.
  VALIDATOR: dialyzer_plt_check()
  ENFORCEMENT: BLOCK_EVOLUTION
  RECOVERY: "Run mix dialyzer --fix or correct type annotations manually."
  ADR: docs/ARCHITECTURE.md#type-system
  TIMEOUT: 120000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l1.type_safety
    MEASUREMENTS: dialyzer_warnings, analysis_time_ms
  END_TELEMETRY
  METADATA:
    PRIORITY: 1
    CRITICAL: false
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I1.2 "Test Integrity" HIGH
  CONDITION: forall test: test.result = PASS
  DESCRIPTION: All tests must pass. Zero test failures allowed.
  VALIDATOR: mix_test_all()
  ENFORCEMENT: BLOCK_EVOLUTION
  RECOVERY: "Fix failing tests before proceeding. Run mix test --failed for quick iteration."
  ADR: docs/TESTING.md
  TIMEOUT: 300000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l1.tests
    MEASUREMENTS: test_count, pass_count, fail_count, skip_count, duration_ms
  END_TELEMETRY
  METADATA:
    PRIORITY: 2
    CRITICAL: false
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I1.3 "Credo Compliance" HIGH
  CONDITION: credo_violations(--strict) = 0
  DESCRIPTION: Zero Credo violations in --strict mode.
  VALIDATOR: credo_strict_check()
  ENFORCEMENT: BLOCK_EVOLUTION
  RECOVERY: "Run mix credo --strict and fix all violations."
  ADR: docs/QUALITY.md#credo
  TIMEOUT: 60000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l1.credo
    MEASUREMENTS: violation_count, analysis_time_ms
  END_TELEMETRY
  METADATA:
    PRIORITY: 3
    CRITICAL: false
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I1.4 "No Implicit Knowledge" HIGH
  CONDITION: forall behavior: exists explanation(behavior) IN (docs OR tests)
  DESCRIPTION: Every system behavior must be documented or tested. No magic, no tribal knowledge.
  VALIDATOR: documentation_coverage_check()
  ENFORCEMENT: BLOCK_EVOLUTION
  RECOVERY: "Add documentation or tests for undocumented behavior before re-attempting change."
  ADR: docs/ONBOARDING.md
  TIMEOUT: 30000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l1.implicit_knowledge
    MEASUREMENTS: documented_functions, undocumented_functions, coverage_pct
  END_TELEMETRY
  METADATA:
    PRIORITY: 4
    CRITICAL: false
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I1.5 "Decision Traceability" HIGH
  CONDITION: forall significant_behavior: exists ADR(behavior)
  DESCRIPTION: Every significant architectural decision must have an ADR.
  VALIDATOR: adr_coverage_check()
  ENFORCEMENT: BLOCK_EVOLUTION
  RECOVERY: "Create ADR for the change before re-attempting. Use docs/DECISIONS/ADR-XXXX-template.md"
  ADR: docs/DECISIONS/README.md
  TIMEOUT: 10000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l1.decision_trace
    MEASUREMENTS: adr_count, coverage_pct
  END_TELEMETRY
  METADATA:
    PRIORITY: 5
    CRITICAL: false
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I1.6 "Explainable State Transitions" HIGH
  CONDITION: forall (state_t, state_t1): exists description(state_t -> state_t1)
  DESCRIPTION: Every state transition must be explainable. What changed and why?
  VALIDATOR: state_transition_check()
  ENFORCEMENT: BLOCK_EVOLUTION
  RECOVERY: "Document state transition in change record before re-attempting."
  ADR: docs/ARCHITECTURE.md#state-management
  TIMEOUT: 15000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l1.state_transitions
    MEASUREMENTS: transition_count, documented_count
  END_TELEMETRY
  METADATA:
    PRIORITY: 6
    CRITICAL: false
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

# ==============================================================================
# L2 INVARIANTS - QUALITY (Log/Auto-Correct)
# Violations are logged and optionally auto-corrected
# ==============================================================================

INVARIANT_LEVEL L2 LOG_VIOLATION

INVARIANT I2.1 "Documentation Coverage" MEDIUM
  CONDITION: forall public_function: exists (@doc AND @spec)
  DESCRIPTION: All public functions must have @doc and @spec annotations.
  VALIDATOR: doc_spec_coverage_check()
  ENFORCEMENT: LOG_VIOLATION
  RECOVERY: "Add @doc and @spec to undocumented public functions."
  ADR: docs/QUALITY.md#documentation
  TIMEOUT: 30000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l2.documentation
    MEASUREMENTS: documented_functions, undocumented_functions, coverage_pct
  END_TELEMETRY
  METADATA:
    PRIORITY: 1
    CRITICAL: false
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I2.2 "Performance Baseline" MEDIUM
  CONDITION: delta(performance_metric) <= 0.10
  DESCRIPTION: No performance regression beyond 10% threshold.
  VALIDATOR: performance_baseline_check()
  ENFORCEMENT: LOG_VIOLATION
  RECOVERY: "Profile the regression source and optimize before continuing."
  ADR: docs/ARCHITECTURE.md#performance
  TIMEOUT: 60000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l2.performance
    MEASUREMENTS: baseline_ms, current_ms, regression_pct
  END_TELEMETRY
  METADATA:
    PRIORITY: 2
    CRITICAL: false
    THRESHOLD_PCT: 10
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I2.3 "AIAD Compliance" MEDIUM
  CONDITION: forall (agent, command): conforms_to_aiad_spec(agent, command)
  DESCRIPTION: All agents/commands must conform to AIAD specification.
  VALIDATOR: aiad_spec_check()
  ENFORCEMENT: AUTO_CORRECT
  RECOVERY: "Run .aiad/bin/aiad index to regenerate indexes and validate compliance."
  ADR: .aiad/README.md
  TIMEOUT: 30000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l2.aiad
    MEASUREMENTS: compliant_entities, non_compliant_entities, auto_corrected
  END_TELEMETRY
  METADATA:
    PRIORITY: 3
    CRITICAL: false
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I2.4 "Bounded Complexity Growth" MEDIUM
  CONDITION: delta(complexity_metric) <= threshold
  DESCRIPTION: Complexity growth must be bounded. No exponential increases.
  VALIDATOR: complexity_delta_check()
  ENFORCEMENT: LOG_VIOLATION
  RECOVERY: "Refactor to reduce complexity before continuing evolution."
  ADR: docs/ARCHITECTURE.md#complexity-management
  TIMEOUT: 45000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l2.complexity
    MEASUREMENTS: current_complexity, delta_complexity, threshold
  END_TELEMETRY
  METADATA:
    PRIORITY: 4
    CRITICAL: false
    MAX_DELTA: 5
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I2.5 "Governance Preservation" MEDIUM
  CONDITION: ownership_rules EVALUABLE
  DESCRIPTION: Governance rules must remain machine-evaluable. No ambiguity in ownership.
  VALIDATOR: governance_evaluable_check()
  ENFORCEMENT: LOG_VIOLATION
  RECOVERY: "Restore governance rules to evaluable state before continuing."
  ADR: .aiad/README.md#governance
  TIMEOUT: 20000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l2.governance
    MEASUREMENTS: evaluable_rules, ambiguous_rules
  END_TELEMETRY
  METADATA:
    PRIORITY: 5
    CRITICAL: false
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I2.6 "Identity Preservation" MEDIUM
  CONDITION: system_role NOT IN (redefined WITHOUT explicit_ADR)
  DESCRIPTION: System identity cannot be redefined without explicit ADR approval.
  VALIDATOR: identity_stability_check()
  ENFORCEMENT: LOG_VIOLATION
  RECOVERY: "Create ADR for identity change and obtain approval before proceeding."
  ADR: docs/DECISIONS/ADR-XXXX-identity-change.md
  TIMEOUT: 10000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l2.identity
    MEASUREMENTS: identity_changes, approved_changes
  END_TELEMETRY
  METADATA:
    PRIORITY: 6
    CRITICAL: false
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

INVARIANT I2.7 "Trinity Bridge Compliance" LOW
  CONDITION: forall entity: trinity_gate_validation(entity) = PASS
  DESCRIPTION: All AIAD entities must pass Trinity Gate validation (Structural + Logical + Formal).
  VALIDATOR: trinity_bridge_check()
  ENFORCEMENT: LOG_VIOLATION
  RECOVERY: "Run mix trinity.validate --strict and fix failing validations."
  ADR: .aiad/guides/HOLY-TRINITY-INTEGRATION-GUIDE.md
  TIMEOUT: 120000
  ENABLED: true
  TELEMETRY:
    EVENT_PREFIX: invariant.l2.trinity
    MEASUREMENTS: entities_validated, pass_count, fail_count
  END_TELEMETRY
  METADATA:
    PRIORITY: 7
    CRITICAL: false
    FIRST_DEFINED: 2025-12-28
    AUTHOR: FIK-system
  END_METADATA
END_INVARIANT

# ==============================================================================
# VALIDATOR FUNCTION DEFINITIONS
# These map to Elixir validator modules
# ==============================================================================

VALIDATORS
  FUNCTION mix_compile_zero_warnings()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_compilation
    ARGS: [warnings_as_errors: true, force: true]
  END_FUNCTION

  FUNCTION application_boot_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_bootability
    ARGS: [core_apps: [:prismatic, :prismatic_web, :phoenix_pubsub]]
  END_FUNCTION

  FUNCTION audit_chain_verify()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_audit_continuity
    ARGS: [session_dir: ".claude/session-context", min_sessions: 1]
  END_FUNCTION

  FUNCTION dialyzer_plt_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_type_safety
    ARGS: [plt_path: "priv/plts/dialyzer.plt"]
  END_FUNCTION

  FUNCTION mix_test_all()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_test_integrity
    ARGS: [seed: 0, max_failures: 0]
  END_FUNCTION

  FUNCTION credo_strict_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_credo_compliance
    ARGS: [strict: true, format: "oneline"]
  END_FUNCTION

  FUNCTION documentation_coverage_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_documentation_coverage
    ARGS: [threshold: 0.90]
  END_FUNCTION

  FUNCTION adr_coverage_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_adr_coverage
    ARGS: [decisions_dir: "docs/DECISIONS", min_count: 1]
  END_FUNCTION

  FUNCTION state_transition_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_state_transitions
    ARGS: [audit_dir: ".aiad/audit"]
  END_FUNCTION

  FUNCTION doc_spec_coverage_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_doc_spec_coverage
    ARGS: [threshold: 0.80]
  END_FUNCTION

  FUNCTION performance_baseline_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_performance_baseline
    ARGS: [baseline_file: ".aiad/baselines/performance.json", threshold_pct: 10]
  END_FUNCTION

  FUNCTION aiad_spec_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_aiad_compliance
    ARGS: [manifest_path: ".aiad/manifest.toml"]
  END_FUNCTION

  FUNCTION complexity_delta_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_complexity_delta
    ARGS: [max_delta: 5]
  END_FUNCTION

  FUNCTION governance_evaluable_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_governance
    ARGS: [governance_file: ".aiad/governance/ownership.json"]
  END_FUNCTION

  FUNCTION identity_stability_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_identity_stability
    ARGS: [identity_file: ".aiad/identity/system_role.json"]
  END_FUNCTION

  FUNCTION trinity_bridge_check()
    MODULE: Prismatic.Evolution.AIADValidator.Validators
    ELIXIR_FUNCTION: validate_trinity_bridge
    ARGS: [strict: true]
  END_FUNCTION
END_VALIDATORS

# ==============================================================================
# AUDIT TRAIL CONFIGURATION
# ==============================================================================

AUDIT
  ENABLED: true
  LOG_PATH: .aiad/audit/invariant_checks.log
  JSON_LOG_PATH: .aiad/audit/invariant_checks.json
  RETENTION_DAYS: 90
  FIELDS:
    - timestamp
    - invariant_id
    - invariant_level
    - result
    - duration_ms
    - validator_module
    - validator_function
    - error_message
    - session_id
    - commit_hash
  END_FIELDS
END_AUDIT
