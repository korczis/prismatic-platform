# Ultimate Best Practices — Zastřešující politika nejlepších praktik (Ultimate Best Practices Enforcement Policy)

**ID**: `ultimate-best-practices-enforcement`
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

## 🇨🇿 Manažerské shrnutí

Tato politika je zastřešující reference pro všechny vývojářské nejlepší praktiky napříč Prismatic Platform. Odkazuje na master dokument `docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md` (rock-solid Elixir/Phoenix/LiveView guide), který shrnuje konvence, patterns, anti-patterns a battle-tested řešení získaná během budování platformy s 92 umbrella aplikacemi.

Politika definuje, kdy je nutné konzultovat ULTIMATE_BEST_PRACTICES_GUIDE: před zaváděním nového designového vzoru (kontrola, jestli už pattern není zdokumentován), před refaktorem (existuje doporučený postup pro daný typ refaktoru), při onboarding nového vývojáře (mandatory reading), při code review (reviewer kontroluje konzistenci s best practices). Politika není rigidní — best practices se vyvíjejí — ale každá odchylka musí být zdůvodněna v PR description.

Klíčové oblasti pokryté nejlepšími praktikami: OTP supervision tree design (when to use one_for_one vs rest_for_one), GenServer state management (when to use ETS vs GenServer state), Phoenix LiveView lifecycle (mount vs handle_params vs handle_event), Ecto query patterns (preloads vs joins vs separate queries), error handling (`with` vs `case` vs `try/rescue`), telemetry naming conventions, test organization patterns, deployment workflows.

V praxi pre-commit hook kontroluje pattern adherence — například pokud se zavádí nová GenServer, hook ověří že má telemetry events, supervisor child_spec, init/1 pattern matching. Pokud se přidává Phoenix controller, hook kontroluje render conventions.

Cross-pillar: ULTIMATE je meta-pillar — konzoliduje insights ze všech ostatních pilířů (TACH/ZERO/SEAL/PERF/DEPS/DOCS) do prakticky použitelných konvencí.

## Original English specification
**Version**: 1.0.0
**Authority**: ABSOLUTE SUPREME - NO EXCEPTIONS
**Enforcement**: MANDATORY for ALL development activities
**Doctrine**: 3NL + NMND + NWB + FLLM + M5M + TRANSCENDENT EVOLUTION
**Classification**: P0 - ABSOLUTE
**Created**: 2026-03-13

---

## Policy Overview

This policy enforces the **Ultimate Best Practices Guide** (`docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md`) across all development activities on the Prismatic Platform. It establishes absolute compliance requirements with zero tolerance for violations.

### Authority Hierarchy

| Authority Level | Document | Scope |
|-----------------|----------|-------|
| **SUPREME** | Ultimate Best Practices Guide | All development |
| **ABSOLUTE** | Individual enforcement policies | Specific domains |
| **MANDATORY** | Platform standards | Platform-wide |
| **STANDARD** | Application guidelines | App-specific |

## Core Enforcement Requirements

### 1. Universal Doctrine Compliance

**MANDATORY**: All development MUST comply with the Five Pillars:

#### 3NL (Three-Nested-Loops) Enforcement
```yaml
requirements:
  - logic_layer: All pure computation and domain rules
  - neural_layer: Pattern recognition and optimization
  - linguistic_layer: Communication and documentation
  - cross_layer_validation: Required for complex operations
  - consciousness_awareness: Required for critical paths
```

#### NMND (No Mercy, No Doubts) Enforcement
```yaml
zero_tolerance:
  - compilation_warnings: 0 allowed
  - test_coverage: 100% required
  - stub_implementations: 0 allowed in lib/
  - incomplete_documentation: 0 allowed
  - quality_shortcuts: 0 allowed
```

#### NWB (No Way Back) Enforcement
```yaml
permanent_solutions:
  - legacy_compat_shims: Discouraged when compromising architecture
  - progressive_enhancement: Required for all changes
  - backward_recovery: Forbidden in critical systems
  - clean_breaks: Preferred over compatibility shims
```

#### FLLM (Flowbite LLM) Enforcement
```yaml
design_system:
  - flowbite_components: 100% required for UI
  - custom_components: Forbidden without Flowbite compliance
  - design_consistency: Absolute requirement
  - ai_generated_ui: Must use Flowbite patterns
```

#### M5M (Max 5 Minutes) Enforcement
```yaml
task_discipline:
  - max_step_duration: 5 minutes
  - mandatory_breaks: 1 minute between steps
  - progress_tracking: Real-time monitoring required
  - automatic_splitting: Large tasks auto-decomposed
```

### 2. Code Quality Requirements

#### File Standards Enforcement
```bash
# Pre-commit validation
validate_file_standards() {
  # Check for forbidden patterns
  if grep -r "TODO\|FIXME\|XXX" lib/; then
    echo "❌ VIOLATION: TODO/FIXME/XXX found in lib/"
    exit 1
  fi

  # Check for incomplete implementations
  if grep -r "raise.*not implemented" lib/; then
    echo "❌ VIOLATION: Stub implementation found"
    exit 1
  fi

  # Validate documentation coverage
  mix docs.coverage --threshold 100 || {
    echo "❌ VIOLATION: Documentation coverage below 100%"
    exit 1
  }

  # Validate test coverage
  mix test --cover --threshold 100 || {
    echo "❌ VIOLATION: Test coverage below 100%"
    exit 1
  }
}
```

#### Architecture Pattern Enforcement
```yaml
otp_patterns:
  - processes_for_state: Required for all stateful entities
  - functional_purity: Required for domain logic
  - supervision_trees: Explicit documentation required
  - error_handling: Railway pattern mandatory
  - naming_conventions: Domain-specific names only

forbidden_patterns:
  - manager_handler_utils: Generic names forbidden
  - global_mutable_state: Shared state without processes
  - side_effects_in_domain: Impure domain logic
  - magic_macros: Logic-hiding macros
  - dynamic_atom_creation: Memory leak risk
```

### 3. Platform Integration Requirements

#### Service Registration
```elixir
# All new applications MUST include platform integration
defmodule MyNewApp.PlatformIntegration do
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # MANDATORY: Register with platform
    :ok = Prismatic.ServiceRegistry.register_service(:my_new_app, self())

    # MANDATORY: Subscribe to platform events
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "platform:events")

    {:ok, %{}}
  end
end
```

#### Quality Gates Integration
```elixir
# MANDATORY mix.exs configuration
defp aliases do
  [
    # Standard development aliases
    setup: ["deps.get", "ecto.setup"],
    test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],

    # REQUIRED quality gates
    "quality.check": [
      "compile --warnings-as-errors",
      "format --check-formatted",
      "credo --strict",
      "dialyzer",
      "test --cover"
    ],
    "quality.enforce": [
      "quality.check",
      "docs.coverage --threshold 100",
      "validate.benchmarks",
      "validate.doctrine"
    ]
  ]
end
```

### 4. Security and Compliance

#### Input Validation Enforcement
```elixir
# MANDATORY for all external input
defmodule InputValidation do
  @spec validate_external_input(map(), module()) ::
    {:ok, validated_data()} | {:error, String.t()}
  def validate_external_input(params, schema_module) do
    with {:ok, changeset} <- schema_module.validate_changeset(params),
         {:ok, sanitized} <- sanitize_input(changeset),
         {:ok, validated} <- apply_business_rules(sanitized) do
      {:ok, validated}
    else
      {:error, reason} -> {:error, "Validation failed: #{reason}"}
    end
  end
end
```

#### Memory Safety Requirements
```yaml
atom_usage:
  - string_to_existing_atom: Required for user input
  - string_to_atom: Forbidden with external data
  - dynamic_atom_creation: Forbidden in production paths
  - atom_validation: Required before process registration
```

## Enforcement Mechanisms

### 1. Automated Validation

#### Pre-commit Hooks
```bash
#!/bin/bash
# .githooks/pre-commit

echo "🔍 Ultimate Best Practices Validation..."

# Validate doctrine compliance
just validate-doctrine || exit 1

# Check file standards
validate_file_standards || exit 1

# Run comprehensive quality checks
mix quality.enforce || exit 1

echo "✅ All validation passed"
```

#### CI/CD Integration
```yaml
# Required in all CI pipelines
quality_gates:
  - compile_warnings_as_errors: true
  - test_coverage_threshold: 100
  - documentation_coverage_threshold: 100
  - security_scan: required
  - doctrine_compliance: required
```

### 2. Agent Enforcement

#### Development Agents
```yaml
agent_constraints:
  - policy: ultimate-best-practices-enforcement
  - enforcement: hard
  - scope: all-development-agents
  - violations: immediate_termination
```

#### Code Review Requirements
```yaml
review_criteria:
  - doctrine_compliance: required
  - otp_patterns: required
  - test_coverage: 100%
  - documentation: complete
  - security_validation: passed
  - performance_benchmarks: provided
```

### 3. Violation Response Protocol

#### Severity Levels
```
L1 (Style): Auto-fix + warning
L2 (Pattern): Block + refactor required
L3 (Architecture): Reject + mandatory review
L4 (OTP): Reject + escalate to supreme
L5 (Doctrine): IMMEDIATE SESSION TERMINATION
```

#### Escalation Procedures
```yaml
violation_response:
  L1-L2: Automated correction + retry
  L3: Human review required
  L4: Architecture review board
  L5: Supreme authority intervention
```

## Compliance Validation

### Daily Validation
```bash
# Required daily validation commands
just validate-ultimate-compliance    # Full doctrine validation
just security-scan-comprehensive     # Security compliance
just performance-benchmark-check     # Performance thresholds
just platform-integration-test      # Platform compatibility
```

### Continuous Monitoring
```elixir
# Platform-wide compliance monitoring
defmodule ComplianceMonitor do
  use GenServer

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(state) do
    schedule_compliance_check()
    {:ok, state}
  end

  @impl true
  def handle_info(:compliance_check, state) do
    validate_platform_compliance()
    schedule_compliance_check()
    {:noreply, state}
  end

  defp validate_platform_compliance do
    # Check all apps for doctrine compliance
    # Report violations to monitoring system
    # Trigger automated fixes where possible
  end
end
```

## Integration Requirements

### CLAUDE.md Integration
```markdown
## Development Standards

**ABSOLUTE COMPLIANCE REQUIRED**: All development MUST follow:
- 📋 [Ultimate Best Practices Guide](../../docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md)
- ⚖️ [Enforcement Policy](.aiad/policies/ultimate-best-practices-enforcement.policy.md)
- 🔧 Doctrine: 3NL+NMND+NWB+FLLM+M5M

**Zero tolerance for violations. Immediate rejection for non-compliance.**
```

### AGENTS.md Constraints
```yaml
universal_constraints:
  - policy: ultimate-best-practices-enforcement
  - authority: supreme
  - enforcement: absolute
  - scope: all-agents
  - bypass: forbidden
```

## Success Metrics

### Platform Health Indicators
```yaml
success_criteria:
  - quality_score: 100/100 (maintained)
  - compilation_warnings: 0 (absolute)
  - test_coverage: 100% (platform-wide)
  - doctrine_compliance: 100% (all apps)
  - security_score: A+ (continuous)
```

### Monitoring Dashboard
```elixir
# Real-time compliance dashboard
defmodule ComplianceDashboard do
  def get_platform_health do
    %{
      quality_score: get_quality_score(),
      doctrine_compliance: get_doctrine_compliance(),
      test_coverage: get_test_coverage(),
      security_posture: get_security_score(),
      performance_metrics: get_performance_metrics()
    }
  end
end
```

## Policy Update Protocol

### Version Control
```yaml
version_control:
  - semantic_versioning: required
  - legacy_compat_shims: discouraged (NWB principle)
  - migration_guide: required for breaking changes
  - approval_authority: supreme_only
```

### Change Management
```yaml
change_process:
  - impact_analysis: required
  - platform_testing: comprehensive
  - rollout_strategy: gradual_with_monitoring
  - recovery_plan: emergency_only
```

---

## Authority Statement

This policy has **ABSOLUTE SUPREME** authority over all development activities on the Prismatic Platform. It cannot be overridden, bypassed, or waived under any circumstances.

**Compliance is not optional. Excellence is the only standard.**

---

```yaml
enforcement:
  doctrine: "3nl-nmnd-nwb-fllm-m5m"
  version: "1.0.0"
  authority: "absolute-supreme"
  compliance: "mandatory"
  bypass: "forbidden"
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)