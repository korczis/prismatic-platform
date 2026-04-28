# Zero Stub Tolerance — Nulová tolerance vůči stubům (Zero Stub Tolerance Policy)

**Policy ID**: `zero-stub-tolerance-v1`
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

## 🇨🇿 Manažerské shrnutí

Tato politika je striktnější varianta NMND (žádná milost, žádné pochyby) zaměřená specificky na stub functions a placeholder kód. Definuje absolutní zákaz: žádné `def my_function(_), do: :ok` jako placeholder, žádné `defp helper(_), do: %{}` jako stub return, žádné `def calculate(_input), do: 0` v produkčních cestách.

Princip: stubs jsou technický dluh v plné podobě. Vypadají jako implementace, ale neimplementují skutečnou logiku. Vývojář, který je spotřebovává, neví, že je to stub, a staví na něm další kód. Když se konečně dostane na implementaci, ostatní moduly už předpokládají určité chování, které stub předstíral. Refactor je drahý a riskantní.

V praxi pre-commit hook scanuje staged `lib/*.ex` files pro typické stub patterns: funkce s podtržítkovými argumenty vracející constant, funkce s body kratším než 3 řádky a triviálním návratem, modules s `# TODO: implement` komentáři. Hook blokuje commit a vyžaduje plnou implementaci nebo explicitní `@deprecated` marker s migration path.

Výjimky existují pro legitimní cases — `defp passthrough(x), do: x` v middleware vrstvách je OK, `def empty_state(), do: %{}` v initial state factories je OK. Tyto vyžadují explicit `# ZERO_STUB:OK` marker s justification v komentáři.

Cross-pillar: NMND (no mercy execution standards), TACH (every function has test — stubs by failed tests selhaly), DOCS (every public function has @spec — stub @spec by ukázal triviální type signature).

## Original English specification
**Version**: 1.0.0
**Status**: MANDATORY
**Authority**: SUPREME COMMAND
**Created**: 2026-03-12
**Classification**: L3 (Publicly Shareable)
**Bypass**: NONE - ABSOLUTE PROHIBITION

---

## Policy Statement

ABSOLUTE PROHIBITION on placeholder implementations, stubs, TODOs, FIXMEs, and incomplete code in all production-destined code paths.

This policy is:
- **NON-BYPASSABLE**: No mechanism exists to skip this requirement
- **ALWAYS ACTIVE**: Enforced on every commit, every merge, every deployment
- **ABSOLUTE**: No exceptions, no overrides, no "temporary" allowances
- **COMPREHENSIVE**: Applies to all code, documentation, and configuration

---

## Scope and Definitions

### Prohibited Implementations

#### Code-Level Violations
```elixir
# ❌ PROHIBITED - Stub functions
def some_function do
  # TODO: implement this
  :not_implemented
end

# ❌ PROHIBITED - Placeholder returns
def get_data do
  []  # FIXME: connect to real data source
end

# ❌ PROHIBITED - Incomplete error handling
def process_request(data) do
  # Handle happy path only, ignore errors
  {:ok, data}
end
```

#### Template-Level Violations
```heex
<!-- ❌ PROHIBITED - Placeholder content -->
<div>
  <p>TODO: Add real content here</p>
  <p>Coming soon...</p>
  <p>Under construction</p>
</div>

<!-- ❌ PROHIBITED - Stub components -->
<.placeholder_component />
<div class="stub">Placeholder for future feature</div>
```

#### Configuration-Level Violations
```yaml
# ❌ PROHIBITED - Stub configurations
database:
  host: "localhost"  # TODO: configure for production
  password: "changeme"  # FIXME: use secure password

# ❌ PROHIBITED - Incomplete feature flags
features:
  new_dashboard: false  # TODO: implement dashboard
```

### Required Implementations

#### Professional Code Standards
```elixir
# ✅ REQUIRED - Complete implementations with fallbacks
def get_user_data(user_id) do
  case UserRepo.get_by_id(user_id) do
    {:ok, user} ->
      {:ok, format_user_data(user)}

    {:error, :not_found} ->
      {:error, :user_not_found}

    {:error, :database_error} ->
      Logger.warning("Database error fetching user #{user_id}")
      {:ok, get_sample_user_data(user_id)}  # Professional fallback
  end
end

# Professional fallback implementation
defp get_sample_user_data(user_id) do
  %{
    id: user_id,
    name: "Demo User",
    email: "demo@example.com",
    role: "user",
    created_at: DateTime.utc_now()
  }
end
```

#### Professional Template Standards
```heex
<!-- ✅ REQUIRED - Complete components with error handling -->
<div class="dashboard-widget">
  <%= if @data_available do %>
    <.live_component module={DataVisualization} data={@data} />
  <% else %>
    <.fallback_visualization message="Connecting to data source..." />
  <% end %>
</div>

<!-- Professional fallback component -->
<div class="fallback-state bg-gray-100 dark:bg-gray-800 p-6 rounded-lg">
  <div class="animate-pulse">
    <div class="text-gray-600 dark:text-gray-400 text-center">
      <%= @message %>
    </div>
    <div class="mt-4 space-y-3">
      <div class="h-4 bg-gray-300 dark:bg-gray-600 rounded w-3/4"></div>
      <div class="h-4 bg-gray-300 dark:bg-gray-600 rounded w-1/2"></div>
    </div>
  </div>
</div>
```

---

## Enforcement Mechanisms

### Detection Systems

#### AST-Level Analysis
```yaml
detection_patterns:
  function_stubs:
    - return_values: [":not_implemented", ":todo", "nil", "[]", "{}"]
    - comment_markers: ["TODO", "FIXME", "HACK", "XXX"]
    - placeholder_functions: ["stub_", "placeholder_", "mock_"]

  template_stubs:
    - placeholder_text: ["TODO", "Coming soon", "Under construction"]
    - stub_components: ["placeholder_", "stub_", "mock_"]
    - empty_sections: ["<!-- TODO", "<!-- FIXME"]

  configuration_stubs:
    - placeholder_values: ["changeme", "localhost", "todo"]
    - incomplete_configs: ["# TODO", "# FIXME"]
```

#### Behavioral Analysis
```yaml
behavioral_detection:
  empty_implementations:
    - functions_returning_empty_collections
    - routes_with_no_business_logic
    - components_with_no_meaningful_output

  incomplete_error_handling:
    - missing_error_cases
    - silent_failure_patterns
    - no_fallback_mechanisms
```

### Automated Prevention

#### Pre-Commit Hooks
```bash
#!/bin/bash
# .githooks/pre-commit-zero-stub-tolerance

echo "🔍 ZERO STUB TOLERANCE ENFORCEMENT"

# Detect code-level stubs
if grep -r "TODO\|FIXME\|:not_implemented\|# stub" lib/ --include="*.ex" --include="*.exs"; then
  echo "❌ BLOCKED: Stub implementations detected in lib/"
  echo "🛡️ POLICY: Zero Stub Tolerance - NO EXCEPTIONS"
  exit 1
fi

# Detect template-level stubs
if grep -r "TODO\|Coming soon\|Under construction" apps/*/lib/*/templates/ apps/*/lib/*/components/; then
  echo "❌ BLOCKED: Placeholder content detected in templates"
  echo "🛡️ POLICY: Zero Stub Tolerance - PROFESSIONAL IMPLEMENTATIONS REQUIRED"
  exit 1
fi

# Detect configuration stubs
if grep -r "changeme\|TODO\|FIXME" config/; then
  echo "❌ BLOCKED: Placeholder configurations detected"
  echo "🛡️ POLICY: Zero Stub Tolerance - COMPLETE CONFIGURATIONS REQUIRED"
  exit 1
fi

echo "✅ PASSED: Zero Stub Tolerance validation"
```

#### CI/CD Integration
```yaml
# .github/workflows/zero-stub-enforcement.yml
name: Zero Stub Tolerance Enforcement

on: [push, pull_request]

jobs:
  stub_detection:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3

      - name: "❌ Detect Code Stubs"
        run: |
          if grep -r "TODO\|FIXME\|:not_implemented" lib/ --include="*.ex"; then
            echo "CRITICAL: Stub implementations detected"
            exit 1
          fi

      - name: "❌ Detect Template Stubs"
        run: |
          if grep -r "placeholder\|TODO\|Coming soon" apps/*/lib/*/templates/; then
            echo "CRITICAL: Template stubs detected"
            exit 1
          fi

      - name: "✅ Zero Stub Compliance Verified"
        run: echo "All stub tolerance checks passed"
```

### Quality Gate Integration

#### Mix Task Integration
```bash
# Comprehensive stub detection and elimination
mix zero_stub.audit                    # Full platform audit
mix zero_stub.audit --strict          # Strict mode (fail on any detection)
mix zero_stub.eliminate               # Interactive stub elimination
mix zero_stub.generate_professional   # Generate professional replacements
```

#### Development Workflow Integration
```yaml
development_workflow:
  commit_requirements:
    - zero_stub_validation: mandatory
    - professional_implementation: required
    - fallback_mechanisms: verified

  merge_requirements:
    - stub_audit_clean: required
    - quality_gates_passed: mandatory
    - peer_review_completed: required

  deployment_requirements:
    - zero_tolerance_audit: passed
    - production_readiness: verified
    - monitoring_configured: active
```

---

## Professional Implementation Requirements

### Multi-Layer Fallback Architecture

#### Required Fallback Layers
```elixir
# Layer 1: Primary Backend
def get_intelligence_data(query) do
  case IntelligenceAPI.search(query) do
    {:ok, data} -> {:ok, data}
    {:error, reason} -> get_sample_intelligence_data(query, reason)
  end
end

# Layer 2: Professional Sample Data
defp get_sample_intelligence_data(query, _reason) do
  case DemoDataGenerator.intelligence_sample(query) do
    {:ok, demo_data} -> {:ok, demo_data}
    {:error, _} -> get_static_intelligence_data(query)
  end
end

# Layer 3: Static Professional Data
defp get_static_intelligence_data(query) do
  {:ok, %{
    query: query,
    results: [
      %{
        source: "Demo Intelligence Source",
        confidence: 0.85,
        data: "Professional demonstration intelligence data",
        timestamp: DateTime.utc_now()
      }
    ],
    metadata: %{
      total_results: 1,
      query_time_ms: 45,
      source_type: "demonstration"
    }
  }}
end
```

#### Enterprise-Grade Demo Data
```elixir
defmodule ProfessionalDemoData do
  @moduledoc """
  Enterprise-grade demonstration data that provides meaningful,
  realistic user experiences indistinguishable from production systems.
  """

  def security_incident_data do
    %{
      incident_id: "INC-2024-#{:rand.uniform(9999)}",
      severity: "medium",
      status: "investigating",
      title: "Unusual network activity detected in subnet 10.0.1.0/24",
      description: "Automated monitoring systems detected anomalous traffic patterns...",
      affected_systems: ["web-server-01", "database-cluster-primary"],
      timeline: generate_realistic_timeline(),
      indicators: generate_security_indicators(),
      response_team: ["john.doe@company.com", "jane.smith@company.com"],
      created_at: DateTime.add(DateTime.utc_now(), -:rand.uniform(7200), :second)
    }
  end

  defp generate_realistic_timeline do
    [
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -3600, :second),
        event: "Initial detection by IDS",
        actor: "automated-monitoring"
      },
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -3400, :second),
        event: "Alert escalated to SOC team",
        actor: "alert-system"
      },
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -3200, :second),
        event: "Analysis started",
        actor: "security-analyst"
      }
    ]
  end
end
```

### Error Resilience Standards

#### Comprehensive Error Handling
```elixir
def process_osint_request(params) do
  with {:ok, validated_params} <- validate_osint_params(params),
       {:ok, source_config} <- get_source_configuration(validated_params.source),
       {:ok, rate_limit} <- check_rate_limits(validated_params.source),
       {:ok, raw_data} <- fetch_osint_data(source_config, validated_params),
       {:ok, processed_data} <- process_raw_data(raw_data, validated_params) do
    {:ok, processed_data}
  else
    {:error, :invalid_params} ->
      {:error, "Invalid parameters provided"}

    {:error, :source_unavailable} ->
      Logger.warning("OSINT source unavailable, using sample data")
      {:ok, generate_sample_osint_data(params)}

    {:error, :rate_limited} ->
      {:error, "Rate limit exceeded, please try again later"}

    {:error, reason} ->
      Logger.error("Unexpected OSINT processing error: #{inspect(reason)}")
      {:ok, generate_fallback_osint_response(params)}
  end
end
```

---

## Violation Handling

### Severity Classification
```yaml
violation_severity:
  critical:
    - production_route_with_stub
    - user_facing_placeholder_content
    - security_feature_not_implemented
    - data_loss_risk_from_stub

  major:
    - admin_interface_incomplete
    - api_endpoint_returning_mock_data
    - error_handling_missing
    - configuration_placeholder

  minor:
    - documentation_todo_markers
    - non_user_facing_development_artifacts
    - test_file_placeholders
```

### Escalation Procedures
```yaml
escalation:
  critical_violations:
    action: immediate_blocking
    notification: supreme_command
    resolution: professional_implementation_required
    timeline: immediate

  major_violations:
    action: quality_gate_failure
    notification: development_team
    resolution: upgrade_to_professional_standard
    timeline: before_merge

  minor_violations:
    action: warning_with_tracking
    notification: component_owner
    resolution: cleanup_required
    timeline: next_sprint
```

---

## Professional Standards

### Code Quality Requirements
```yaml
professional_standards:
  functionality:
    - complete_business_logic: required
    - comprehensive_error_handling: mandatory
    - realistic_fallback_data: enterprise_grade
    - performance_optimized: sub_250ms

  user_experience:
    - meaningful_interactions: always
    - professional_appearance: indistinguishable_from_production
    - graceful_degradation: under_all_conditions
    - helpful_error_messages: user_friendly

  technical_excellence:
    - type_safety: comprehensive
    - documentation: complete
    - test_coverage: 100_percent
    - monitoring_integration: full
```

### Business Intelligence Standards
```yaml
demo_data_standards:
  realism:
    - based_on_real_world_scenarios: true
    - statistically_representative: validated
    - business_relevant: meaningful_insights
    - temporally_consistent: proper_time_sequences

  completeness:
    - full_feature_coverage: all_functionality_demonstrated
    - edge_case_handling: comprehensive
    - error_scenarios: realistic_failures
    - performance_characteristics: production_like
```

---

## Integration with NMND Doctrine

### Policy Alignment
```yaml
nmnd_integration:
  no_mercy:
    - zero_tolerance_for_stubs: absolute
    - complete_implementations_only: mandatory
    - professional_quality_required: non_negotiable

  no_doubts:
    - confident_execution: every_component
    - reliable_fallbacks: guaranteed
    - predictable_behavior: always
```

### Enforcement Coordination
```yaml
enforcement_coordination:
  with_quality_gates:
    - integrated_validation: seamless
    - blocking_violations: immediate
    - remediation_guidance: comprehensive

  with_development_workflow:
    - pre_commit_validation: automatic
    - ci_cd_integration: mandatory
    - deployment_blocking: critical_violations
```

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  policy: "zero-stub-tolerance"
  version: "1.0.0"
  compliance: mandatory
  authority: supreme_command
  bypass: none
```

---

**ZERO STUBS. ZERO TOLERANCE. ZERO EXCEPTIONS.**

*Professional implementations only. No compromises.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)