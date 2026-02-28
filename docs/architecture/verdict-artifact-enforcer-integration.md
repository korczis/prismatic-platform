# VerdictArtifactEnforcer Integration Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-28
**Component**: `Prismatic.Epistemic.VerdictArtifactEnforcer`

---

## Overview

The VerdictArtifactEnforcer provides **Verdict Artifact Contract Enforcement** for the Prismatic Platform's epistemic verification system. It validates the complete evidence chain integrity for epistemic verdicts with 9 comprehensive checks across 3 enforcement levels.

### Purpose

- **Evidence Chain Validation** - Complete validation from verdicts through artifacts to assertions
- **Confidence Bounds Verification** - Ensures confidence scores are within valid ranges (0.0-1.0)
- **Source Diversity Enforcement** - Validates multiple independent sources for high-confidence verdicts
- **Artifact Integrity Checking** - Validates artifact contract compliance and content hashes
- **Decision Coherence Analysis** - Ensures decisions align with confidence levels

### Integration Architecture

```
Trinity Bridge → VerdictSchema → VerdictArtifactEnforcer → Quality Gates
     ↓              ↓                    ↓                    ↓
  Validation    Evidence         Contract           CI/CD
  Pipeline      Chain         Enforcement        Integration
```

---

## Core Integration Points

### 1. VerdictSchema Integration

**Location**: `apps/prismatic/lib/prismatic/epistemic/verdict_schema.ex`

The VerdictArtifactEnforcer works directly with VerdictSchema structs created from various system components:

```elixir
# Trinity Bridge Integration
verdict = VerdictSchema.from_trinity_bridge(result, 0.85)
case VerdictArtifactEnforcer.enforce(verdict, artifacts: artifacts) do
  {:ok, %{status: :passed}} -> proceed_with_verdict(verdict)
  {:error, %{violations: violations}} -> handle_violations(violations)
end

# Autoevolve Integration
verdict = VerdictSchema.from_autoevolve(result, 0.92)
{:ok, enforcement_result} = VerdictArtifactEnforcer.enforce(verdict, level: :strict)

# OSINT Assessment Integration
verdict = VerdictSchema.from_osint(result, 0.78)
{:ok, _result} = VerdictArtifactEnforcer.enforce(verdict,
  artifacts: osint_artifacts,
  assertions: osint_assertions
)
```

### 2. Storage Contract Integration

**Location**: `apps/prismatic_storage_core/lib/prismatic_storage_core/contracts/`

The enforcer delegates to existing contract validation systems:

```elixir
# Artifact Contract Validation
defp check_artifact_integrity(violations, %{artifacts: artifacts}) do
  Enum.reduce(artifacts, violations, fn artifact, acc ->
    case ArtifactContract.validate(artifact) do
      :ok -> acc
      {:error, errors} -> [build_violation(:artifact_integrity, errors) | acc]
    end
  end)
end

# Assertion Contract Validation
defp check_assertion_linking(violations, %{assertions: assertions}) do
  Enum.reduce(assertions, violations, fn assertion, acc ->
    case AssertionContract.validate(assertion) do
      :ok -> acc
      {:error, errors} -> [build_violation(:assertion_linking, errors) | acc]
    end
  end)
end
```

### 3. Trinity Gate Integration

**Location**: `apps/prismatic_safety/lib/prismatic_safety/trinity_gate_enhanced.ex`

The VerdictArtifactEnforcer integrates with the 13-layer Trinity Gate system at Layer 12 (Contract Compliance):

```elixir
# Trinity Gate Layer 12: Contract Compliance
def validate_layer_12_contract_compliance(context) do
  case context.verdict do
    nil -> {:ok, :skipped}
    verdict ->
      case VerdictArtifactEnforcer.enforce(verdict, level: :strict) do
        {:ok, %{status: :passed}} -> {:ok, :contract_compliance_verified}
        {:error, %{violations: violations}} ->
          {:error, {:contract_violations, violations}}
      end
  end
end
```

### 4. Quality Gates Integration

**Location**: `apps/prismatic_osint_core/lib/mix/tasks/quality/osint_gates.ex`

Quality gates can integrate verdict enforcement:

```elixir
# Quality Gate: Evidence Chain Integrity
def check_evidence_chain_integrity(context) do
  case VerdictArtifactEnforcer.validate_evidence_chain(
    context.artifacts,
    context.assertions
  ) do
    {:ok, %{valid: true, coverage: coverage}} when coverage >= 0.95 ->
      {:ok, :evidence_chain_valid}
    {:error, violations} ->
      {:error, {:evidence_chain_broken, violations}}
  end
end
```

---

## Usage Patterns by Platform Component

### 1. OSINT Investigation Workflows

**Agent**: `osint-engines-specialist`, `email-intelligence-specialist`

```elixir
defmodule PrismaticOsintCore.Investigation do
  def complete_investigation(investigation_id) do
    # 1. Gather OSINT artifacts
    artifacts = collect_osint_artifacts(investigation_id)

    # 2. Generate assertions from artifacts
    assertions = generate_assertions_from_artifacts(artifacts)

    # 3. Create epistemic verdict
    verdict = VerdictSchema.from_osint(osint_results, confidence_score)

    # 4. Enforce artifact contracts
    case VerdictArtifactEnforcer.enforce(verdict,
      artifacts: artifacts,
      assertions: assertions,
      level: :standard
    ) do
      {:ok, %{status: :passed}} ->
        finalize_investigation(investigation_id, verdict)

      {:error, %{violations: violations}} ->
        log_enforcement_violations(violations)
        {:error, :evidence_chain_invalid}
    end
  end
end
```

### 2. Autoevolve Implementation Validation

**Engine**: `PrismaticSafety.Gen16AutonomousEvolutionEngine`

```elixir
defmodule PrismaticSafety.AutoevolveValidator do
  def validate_implementation(issue_id, implementation_result) do
    # 1. Create implementation verdict
    verdict = VerdictSchema.from_autoevolve(implementation_result, confidence)

    # 2. Collect implementation artifacts (code changes, test results)
    artifacts = collect_implementation_artifacts(issue_id)

    # 3. Generate quality assertions
    assertions = generate_quality_assertions(artifacts)

    # 4. Strict enforcement for autonomous changes
    case VerdictArtifactEnforcer.enforce(verdict,
      artifacts: artifacts,
      assertions: assertions,
      level: :strict  # Strict for autonomous implementations
    ) do
      {:ok, %{status: :passed}} ->
        approve_implementation(issue_id)

      {:error, %{violations: violations}} ->
        reject_implementation(issue_id, violations)
        trigger_human_review(issue_id, violations)
    end
  end
end
```

### 3. LLM Reasoning Verification

**Component**: `PrismaticWeb.LLM.Orchestrator`

```elixir
defmodule PrismaticWeb.LLM.ReasoningValidator do
  def validate_reasoning_chain(reasoning_result) do
    # 1. Create LLM reasoning verdict
    verdict = VerdictSchema.from_llm_reasoning(reasoning_result, confidence)

    # 2. Extract reasoning artifacts (prompts, intermediate steps, outputs)
    artifacts = extract_reasoning_artifacts(reasoning_result)

    # 3. Generate logical assertions
    assertions = generate_logical_assertions(artifacts)

    # 4. Standard enforcement for LLM reasoning
    case VerdictArtifactEnforcer.enforce(verdict,
      artifacts: artifacts,
      assertions: assertions,
      level: :standard
    ) do
      {:ok, %{status: status}} when status in [:passed, :warned] ->
        accept_reasoning_result(reasoning_result)

      {:error, %{violations: violations}} ->
        flag_reasoning_issues(violations)
        {:error, :reasoning_invalid}
    end
  end
end
```

### 4. UI Interaction Validation

**Component**: `PrismaticWeb.LiveView.InteractionValidator`

```elixir
defmodule PrismaticWeb.InteractionValidator do
  def validate_user_decision(interaction_context) do
    # 1. Create UI interaction verdict
    verdict = VerdictSchema.from_ui_interaction(interaction_context, confidence)

    # 2. Collect interaction artifacts (user inputs, context, state)
    artifacts = collect_interaction_artifacts(interaction_context)

    # 3. Generate validation assertions
    assertions = generate_interaction_assertions(artifacts)

    # 4. Permissive enforcement for UI interactions
    case VerdictArtifactEnforcer.enforce(verdict,
      artifacts: artifacts,
      assertions: assertions,
      level: :permissive  # Permissive for user interactions
    ) do
      {:ok, result} ->
        log_interaction_validation(result)
        :ok

      {:error, result} ->
        # Even errors are acceptable in permissive mode
        log_interaction_issues(result.violations)
        :ok
    end
  end
end
```

---

## Enforcement Levels by Use Case

### Strict Enforcement (`:strict`)

**Use Cases**:
- Autonomous implementations (Autoevolve)
- Security-critical decisions
- Production deployments
- Safety-critical systems

**Behavior**: Blocks on any violations including warnings

```elixir
VerdictArtifactEnforcer.enforce(verdict, level: :strict)
# Blocks on: critical, error, warning, info violations
```

### Standard Enforcement (`:standard`) - **Default**

**Use Cases**:
- OSINT investigations
- LLM reasoning validation
- Quality gate integration
- General platform operations

**Behavior**: Blocks on errors and critical, allows warnings

```elixir
VerdictArtifactEnforcer.enforce(verdict, level: :standard)
# Blocks on: critical, error violations
# Allows: warning, info violations
```

### Permissive Enforcement (`:permissive`)

**Use Cases**:
- UI interactions
- Experimental features
- Development/testing
- User-driven decisions

**Behavior**: Never blocks, only reports violations

```elixir
VerdictArtifactEnforcer.enforce(verdict, level: :permissive)
# Always returns {:ok, result}
# Reports all violations for logging/analysis
```

---

## CI/CD Integration Patterns

### 1. Pre-commit Hook Integration

**Location**: `.githooks/pre-commit-quality-protection`

```bash
#!/bin/bash
# Phase 11: Epistemic Verification
echo "🔬 Phase 11: Running Epistemic Verification..."

# Run epistemic contract enforcement on recent verdicts
mix epistemic.enforce_contracts --recent --level=standard

if [ $? -ne 0 ]; then
  echo "❌ Epistemic contract violations detected"
  exit 1
fi
```

### 2. GitLab CI Integration

**Location**: `.gitlab-ci/epistemic-verification.yml`

```yaml
epistemic_verification:
  stage: verification
  script:
    - mix compile
    - mix epistemic.enforce_contracts --all --level=strict --format=json
  artifacts:
    reports:
      junit: enforcement_results.xml
    when: always
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
```

### 3. Mix Task Integration

**Location**: `apps/prismatic/lib/mix/tasks/epistemic/enforce_contracts.ex`

```elixir
defmodule Mix.Tasks.Epistemic.EnforceContracts do
  use Mix.Task

  @shortdoc "Enforces epistemic contracts on platform verdicts"

  def run(args) do
    {options, _, _} = OptionParser.parse(args,
      switches: [
        level: :string,
        recent: :boolean,
        all: :boolean,
        format: :string
      ]
    )

    level = String.to_existing_atom(options[:level] || "standard")

    verdicts =
      case {options[:recent], options[:all]} do
        {true, _} -> load_recent_verdicts()
        {_, true} -> load_all_verdicts()
        _ -> load_recent_verdicts()
      end

    results =
      verdicts
      |> Task.async_stream(fn verdict ->
        VerdictArtifactEnforcer.enforce(verdict, level: level)
      end, timeout: 30_000)
      |> Enum.map(&elem(&1, 1))

    case options[:format] do
      "json" -> output_json_results(results)
      _ -> output_human_results(results)
    end

    if failed_enforcements?(results) do
      System.halt(1)
    end
  end
end
```

---

## Agent Workflow Integration

### AIAD Agent Integration

**Agent**: `cicd-guardrails-enforcer.agent.md`

```yaml
# .aiad/agents/epistemic-contract-enforcer.agent.md
agent-spec:
  name: "Epistemic Contract Enforcer"
  version: "1.0.0"
  type: "guardian"
  domain: "epistemic-verification"

capabilities:
  - evidence-chain-validation
  - artifact-contract-enforcement
  - verdict-integrity-checking
  - violation-reporting

workflows:
  enforce_contracts:
    description: "Enforce epistemic contracts on platform verdicts"
    triggers:
      - pre_commit
      - merge_request
      - deployment
    steps:
      - collect_verdicts
      - enforce_contracts
      - report_violations
      - block_on_failures

  continuous_monitoring:
    description: "Continuously monitor verdict integrity"
    triggers:
      - verdict_created
      - artifact_updated
    steps:
      - validate_new_verdict
      - check_artifact_integrity
      - alert_on_violations
```

### Workflow Automation

**Component**: `PrismaticAgents.EpistemicContractWorkflow`

```elixir
defmodule PrismaticAgents.EpistemicContractWorkflow do
  use PrismaticAgents.Workflow

  @doc "Automated contract enforcement workflow"
  def execute(:enforce_contracts, context) do
    context
    |> collect_relevant_verdicts()
    |> enforce_contracts_parallel()
    |> aggregate_results()
    |> report_violations()
    |> block_on_critical_violations()
  end

  defp enforce_contracts_parallel(%{verdicts: verdicts} = context) do
    results =
      verdicts
      |> Task.async_stream(fn verdict ->
        artifacts = load_verdict_artifacts(verdict.id)
        assertions = load_verdict_assertions(verdict.id)

        VerdictArtifactEnforcer.enforce(verdict,
          artifacts: artifacts,
          assertions: assertions,
          level: context.enforcement_level
        )
      end, max_concurrency: 10)
      |> Enum.map(&elem(&1, 1))

    Map.put(context, :enforcement_results, results)
  end
end
```

---

## Error Handling and Recovery Patterns

### 1. Violation Escalation

```elixir
defmodule PrismaticSafety.EpistemicViolationHandler do
  def handle_violations(violations, context) do
    violations
    |> classify_violations()
    |> escalate_by_severity(context)
  end

  defp escalate_by_severity(violations, context) do
    violations
    |> Enum.group_by(& &1.severity)
    |> Enum.each(fn {severity, group_violations} ->
      case severity do
        :critical -> handle_critical_violations(group_violations, context)
        :error -> handle_error_violations(group_violations, context)
        :warning -> handle_warning_violations(group_violations, context)
        :info -> handle_info_violations(group_violations, context)
      end
    end)
  end

  defp handle_critical_violations(violations, context) do
    # Immediate escalation to human operators
    PrismaticSafety.AlertManager.critical_alert(
      "Epistemic contract critical violations",
      %{violations: violations, context: context}
    )

    # Block all related operations
    PrismaticSafety.CircuitBreaker.open(context.operation_type)
  end
end
```

### 2. Circuit Breaker Integration

```elixir
defmodule PrismaticSafety.EpistemicCircuitBreaker do
  def enforce_with_circuit_breaker(verdict, opts \\ []) do
    PrismaticSafety.CircuitBreaker.call(:epistemic_enforcer, fn ->
      VerdictArtifactEnforcer.enforce(verdict, opts)
    end)
  end

  def handle_circuit_open(_reason) do
    # Fallback to permissive mode when circuit is open
    {:ok, %{
      status: :warned,
      violations: [],
      fallback_mode: :permissive,
      message: "Circuit breaker open, using permissive enforcement"
    }}
  end
end
```

---

## Performance Optimization

### 1. Parallel Validation

```elixir
defmodule PrismaticEpistemic.ParallelEnforcer do
  def enforce_batch(verdicts, opts \\ []) do
    max_concurrency = Keyword.get(opts, :max_concurrency, 10)
    timeout = Keyword.get(opts, :timeout, 30_000)

    verdicts
    |> Task.async_stream(fn verdict ->
      VerdictArtifactEnforcer.enforce(verdict, opts)
    end, max_concurrency: max_concurrency, timeout: timeout)
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, reason} -> {:error, {:timeout, reason}}
    end)
  end
end
```

### 2. Caching Layer

```elixir
defmodule PrismaticEpistemic.CachedEnforcer do
  @cache_table :epistemic_enforcement_cache

  def enforce_cached(verdict, opts \\ []) do
    cache_key = generate_cache_key(verdict, opts)

    case :ets.lookup(@cache_table, cache_key) do
      [{^cache_key, result, timestamp}] ->
        if cache_valid?(timestamp) do
          result
        else
          enforce_and_cache(verdict, opts, cache_key)
        end

      [] ->
        enforce_and_cache(verdict, opts, cache_key)
    end
  end

  defp enforce_and_cache(verdict, opts, cache_key) do
    result = VerdictArtifactEnforcer.enforce(verdict, opts)
    :ets.insert(@cache_table, {cache_key, result, System.system_time(:second)})
    result
  end
end
```

---

## Migration Guide

### From Existing Enforcement Patterns

If your component currently uses custom enforcement logic, migrate to VerdictArtifactEnforcer:

#### Before: Custom Validation

```elixir
# Old pattern
defmodule MyComponent do
  def validate_decision(decision, evidence) do
    cond do
      is_nil(evidence) -> {:error, :missing_evidence}
      decision.confidence < 0.6 -> {:error, :low_confidence}
      true -> :ok
    end
  end
end
```

#### After: VerdictArtifactEnforcer Integration

```elixir
# New pattern
defmodule MyComponent do
  def validate_decision(decision, evidence) do
    # 1. Convert to VerdictSchema
    verdict = VerdictSchema.from_component_result(decision, evidence, 0.85)

    # 2. Use standardized enforcement
    case VerdictArtifactEnforcer.enforce(verdict) do
      {:ok, %{status: :passed}} -> :ok
      {:error, %{violations: violations}} -> {:error, violations}
    end
  end
end
```

### Integration Checklist

- [ ] **Replace custom validation** with VerdictArtifactEnforcer calls
- [ ] **Choose appropriate enforcement level** for your use case
- [ ] **Add artifact collection** for evidence chain validation
- [ ] **Generate assertions** from your evidence artifacts
- [ ] **Handle violation escalation** according to your component's needs
- [ ] **Add telemetry/logging** for enforcement results
- [ ] **Write tests** for enforcement integration
- [ ] **Update CI/CD** to include contract enforcement
- [ ] **Document integration** in your component's CLAUDE.md

---

## Testing Integration

### Unit Test Patterns

```elixir
defmodule MyComponent.EnforcementTest do
  use ExUnit.Case
  alias Prismatic.Epistemic.{VerdictSchema, VerdictArtifactEnforcer}

  describe "verdict enforcement integration" do
    test "enforces valid verdict with artifacts" do
      verdict = build_test_verdict(%{confidence: 0.85})
      artifacts = build_test_artifacts()

      assert {:ok, result} = VerdictArtifactEnforcer.enforce(verdict,
        artifacts: artifacts
      )
      assert result.status == :passed
    end

    test "rejects verdict with insufficient evidence" do
      verdict = build_test_verdict(%{confidence: 0.95, evidence: []})

      assert {:error, result} = VerdictArtifactEnforcer.enforce(verdict)
      assert Enum.any?(result.violations, &(&1.check == :evidence_count_threshold))
    end
  end
end
```

### Integration Test Patterns

```elixir
defmodule MyComponent.IntegrationTest do
  use ExUnit.Case

  test "complete workflow with enforcement" do
    # 1. Set up test context
    context = build_test_context()

    # 2. Execute component workflow
    {:ok, result} = MyComponent.execute_workflow(context)

    # 3. Verify enforcement was applied
    assert result.enforcement_status == :passed
    assert length(result.violations) == 0
  end
end
```

---

This integration guide provides comprehensive coverage of how VerdictArtifactEnforcer integrates with all major platform components and workflows. The enforcer serves as a crucial validation layer in the platform's epistemic verification system, ensuring evidence chain integrity across all decision-making processes.