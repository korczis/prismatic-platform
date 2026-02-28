# VerdictArtifactEnforcer Usage Examples

**Version**: 1.0.0
**Component**: `Prismatic.Epistemic.VerdictArtifactEnforcer`
**Updated**: 2026-02-28

---

## Quick Start

### Basic Usage

```elixir
alias Prismatic.Epistemic.{VerdictSchema, VerdictArtifactEnforcer}

# 1. Create a verdict from Trinity Bridge verification
verdict = VerdictSchema.from_trinity_bridge(result, 0.85)

# 2. Enforce with standard level (default)
case VerdictArtifactEnforcer.enforce(verdict) do
  {:ok, %{status: :passed}} ->
    IO.puts("✅ All evidence checks passed")

  {:ok, %{status: :warned, violations: violations}} ->
    IO.puts("⚠️ Passed with warnings: #{length(violations)}")

  {:error, %{status: :failed, violations: violations}} ->
    IO.puts("❌ Failed with violations: #{length(violations)}")
end
```

---

## Detailed Examples

### 1. Trinity Bridge Integration

```elixir
defmodule TrinitgBridgeExample do
  alias Prismatic.Epistemic.{VerdictSchema, VerdictArtifactEnforcer}

  def verify_with_trinity_bridge(claim) do
    # Simulate Trinity Bridge verification
    trinity_result = %{
      claim: claim,
      kuzu_result: %{nodes: 3, edges: 5, valid: true},
      prolog_result: %{consistent: true, proofs: 2},
      lean4_result: %{proof_valid: true, theorem: "claim_theorem"},
      context: %{verification_type: "claim_verification"}
    }

    # Create structured verdict
    verdict = VerdictSchema.from_trinity_bridge(trinity_result, 0.92)

    # Prepare artifacts (evidence from knowledge graph and proofs)
    artifacts = [
      build_kuzu_artifact(trinity_result.kuzu_result),
      build_prolog_artifact(trinity_result.prolog_result),
      build_lean4_artifact(trinity_result.lean4_result)
    ]

    # Generate assertions based on verification results
    assertions = [
      build_consistency_assertion(artifacts),
      build_proof_validity_assertion(artifacts)
    ]

    # Enforce with strict level for formal verification
    case VerdictArtifactEnforcer.enforce(verdict,
      artifacts: artifacts,
      assertions: assertions,
      level: :strict
    ) do
      {:ok, %{status: :passed}} ->
        {:ok, :verified, verdict}

      {:error, %{violations: violations}} ->
        {:error, :verification_failed, violations}
    end
  end

  # Build artifact from Kuzu DB results
  defp build_kuzu_artifact(kuzu_result) do
    raw_data = Jason.encode!(kuzu_result)
    hash = :crypto.hash(:sha256, raw_data) |> Base.encode16(case: :lower)

    %{
      id: "kuzu_result_#{System.system_time(:microsecond)}",
      source_id: :kuzu_db,
      entity_ref: %{type: :graph_query, name: "trinity_verification"},
      content_hash: hash,
      content_type: "application/json",
      raw_data: raw_data,
      fetched_at: DateTime.utc_now(),
      request_fingerprint: :crypto.hash(:sha256, "kuzu_query") |> Base.encode16(case: :lower) |> String.slice(0, 16)
    }
  end

  # Build artifact from Prolog results
  defp build_prolog_artifact(prolog_result) do
    raw_data = Jason.encode!(prolog_result)
    hash = :crypto.hash(:sha256, raw_data) |> Base.encode16(case: :lower)

    %{
      id: "prolog_result_#{System.system_time(:microsecond)}",
      source_id: :prolog_engine,
      entity_ref: %{type: :logical_proof, name: "consistency_check"},
      content_hash: hash,
      content_type: "application/json",
      raw_data: raw_data,
      fetched_at: DateTime.utc_now(),
      request_fingerprint: :crypto.hash(:sha256, "prolog_query") |> Base.encode16(case: :lower) |> String.slice(0, 16)
    }
  end

  # Build artifact from Lean4 results
  defp build_lean4_artifact(lean4_result) do
    raw_data = Jason.encode!(lean4_result)
    hash = :crypto.hash(:sha256, raw_data) |> Base.encode16(case: :lower)

    %{
      id: "lean4_result_#{System.system_time(:microsecond)}",
      source_id: :lean4_prover,
      entity_ref: %{type: :mathematical_proof, name: "formal_verification"},
      content_hash: hash,
      content_type: "application/json",
      raw_data: raw_data,
      fetched_at: DateTime.utc_now(),
      request_fingerprint: :crypto.hash(:sha256, "lean4_theorem") |> Base.encode16(case: :lower) |> String.slice(0, 16)
    }
  end

  # Build assertion linking multiple artifacts
  defp build_consistency_assertion([kuzu_artifact, prolog_artifact | _]) do
    %{
      id: "consistency_assertion_#{System.system_time(:microsecond)}",
      claim: :graph_prolog_consistency,
      subject: %{type: :verification_result, name: "trinity_bridge"},
      value: "consistent",
      source_id: :trinity_bridge,
      artifact_hash: kuzu_artifact.content_hash,  # Primary artifact
      confidence: 0.95,
      created_at: DateTime.utc_now()
    }
  end

  # Build assertion for proof validity
  defp build_proof_validity_assertion([_, _, lean4_artifact]) do
    %{
      id: "proof_validity_assertion_#{System.system_time(:microsecond)}",
      claim: :formal_proof_valid,
      subject: %{type: :mathematical_theorem, name: "claim_verification"},
      value: "valid",
      source_id: :lean4_prover,
      artifact_hash: lean4_artifact.content_hash,
      confidence: 0.98,
      created_at: DateTime.utc_now()
    }
  end
end

# Usage
{:ok, :verified, verdict} = TrinitgBridgeExample.verify_with_trinity_bridge("User has access to system")
```

### 2. OSINT Investigation Workflow

```elixir
defmodule OSINTInvestigationExample do
  alias Prismatic.Epistemic.{VerdictSchema, VerdictArtifactEnforcer}

  def investigate_domain(domain) do
    # Simulate OSINT intelligence gathering
    osint_result = %{
      assessment_claim: "Domain #{domain} security assessment",
      investigation_id: "inv_#{System.system_time(:microsecond)}",
      engines_used: ["shodan", "virustotal", "censys", "haveibeenpwned"],
      intelligence_sources: [
        %{engine: "shodan", data: %{open_ports: [80, 443], services: ["nginx"]}, confidence: 0.9},
        %{engine: "virustotal", data: %{malicious: false, detection_ratio: "0/89"}, confidence: 0.95},
        %{engine: "censys", data: %{certificates: ["valid"], tls_version: "1.3"}, confidence: 0.85}
      ],
      context: %{
        investigation_type: "security_assessment",
        target: domain,
        scope: "public_information"
      }
    }

    # Create OSINT verdict
    verdict = VerdictSchema.from_osint(osint_result, 0.87)

    # Build artifacts from each OSINT engine
    artifacts = osint_result.intelligence_sources
      |> Enum.map(&build_osint_artifact/1)

    # Generate security assertions
    assertions = artifacts
      |> Enum.map(&build_security_assertion/1)

    # Enforce with standard level for OSINT assessments
    case VerdictArtifactEnforcer.enforce(verdict,
      artifacts: artifacts,
      assertions: assertions,
      level: :standard
    ) do
      {:ok, %{status: status}} when status in [:passed, :warned] ->
        {:ok, :assessment_complete, %{
          verdict: verdict,
          security_status: determine_security_status(artifacts),
          confidence: verdict.confidence
        }}

      {:error, %{violations: violations}} ->
        {:error, :assessment_failed, violations}
    end
  end

  defp build_osint_artifact(source) do
    raw_data = Jason.encode!(source.data)
    hash = :crypto.hash(:sha256, raw_data) |> Base.encode16(case: :lower)

    %{
      id: "osint_#{source.engine}_#{System.system_time(:microsecond)}",
      source_id: String.to_atom(source.engine),
      entity_ref: %{type: :domain_intelligence, name: source.engine},
      content_hash: hash,
      content_type: "application/json",
      raw_data: raw_data,
      fetched_at: DateTime.utc_now(),
      request_fingerprint: :crypto.hash(:sha256, source.engine) |> Base.encode16(case: :lower) |> String.slice(0, 16)
    }
  end

  defp build_security_assertion(artifact) do
    %{
      id: "security_assertion_#{System.system_time(:microsecond)}",
      claim: :domain_security_status,
      subject: %{type: :domain, name: "target_domain"},
      value: "assessed",
      source_id: artifact.source_id,
      artifact_hash: artifact.content_hash,
      confidence: 0.8,
      created_at: DateTime.utc_now()
    }
  end

  defp determine_security_status(artifacts) do
    # Simple heuristic based on artifacts
    if length(artifacts) >= 3, do: "comprehensive", else: "basic"
  end
end

# Usage
{:ok, :assessment_complete, result} = OSINTInvestigationExample.investigate_domain("example.com")
IO.puts("Security status: #{result.security_status}, Confidence: #{result.confidence}")
```

### 3. Autoevolve Implementation Validation

```elixir
defmodule AutoevolveValidationExample do
  alias Prismatic.Epistemic.{VerdictSchema, VerdictArtifactEnforcer}

  def validate_autonomous_implementation(issue_id) do
    # Simulate autonomous implementation result
    autoevolve_result = %{
      issue_id: issue_id,
      issue_title: "Implement user authentication system",
      implementation_successful: true,
      tests_failed: false,
      quality_gates_failed: false,
      issue_analysis: %{
        complexity: "medium",
        estimated_effort: "4h",
        risk_level: "low"
      },
      implementation_plan: %{
        steps: ["create_user_model", "implement_auth", "add_tests"],
        files_changed: ["lib/auth.ex", "test/auth_test.exs"]
      },
      test_results: %{
        total: 15,
        passed: 15,
        failed: 0,
        coverage: 95.2
      },
      quality_gates: %{
        credo: :passed,
        dialyzer: :passed,
        security_scan: :passed
      },
      context: %{
        project_id: "prismatic-platform",
        branch: "autoevolve/auth-system",
        commit_sha: "abc123def456"
      }
    }

    # Create autoevolve verdict
    verdict = VerdictSchema.from_autoevolve(autoevolve_result, 0.94)

    # Build implementation artifacts
    artifacts = [
      build_code_artifact(autoevolve_result),
      build_test_artifact(autoevolve_result),
      build_quality_artifact(autoevolve_result)
    ]

    # Generate implementation assertions
    assertions = [
      build_implementation_assertion(artifacts),
      build_quality_assertion(artifacts),
      build_test_assertion(artifacts)
    ]

    # Strict enforcement for autonomous implementations
    case VerdictArtifactEnforcer.enforce(verdict,
      artifacts: artifacts,
      assertions: assertions,
      level: :strict  # Strict for autonomous changes
    ) do
      {:ok, %{status: :passed}} ->
        {:ok, :implementation_approved, %{
          verdict: verdict,
          deployment_ready: true,
          quality_score: calculate_quality_score(autoevolve_result)
        }}

      {:error, %{violations: violations}} ->
        {:error, :implementation_rejected, %{
          violations: violations,
          recommendation: "Manual review required"
        }}
    end
  end

  defp build_code_artifact(result) do
    raw_data = Jason.encode!(%{
      implementation_plan: result.implementation_plan,
      files_changed: result.implementation_plan.files_changed
    })
    hash = :crypto.hash(:sha256, raw_data) |> Base.encode16(case: :lower)

    %{
      id: "code_implementation_#{System.system_time(:microsecond)}",
      source_id: :autoevolve_engine,
      entity_ref: %{type: :code_implementation, name: result.issue_title},
      content_hash: hash,
      content_type: "application/json",
      raw_data: raw_data,
      fetched_at: DateTime.utc_now(),
      request_fingerprint: :crypto.hash(:sha256, result.issue_id) |> Base.encode16(case: :lower) |> String.slice(0, 16)
    }
  end

  defp build_test_artifact(result) do
    raw_data = Jason.encode!(result.test_results)
    hash = :crypto.hash(:sha256, raw_data) |> Base.encode16(case: :lower)

    %{
      id: "test_results_#{System.system_time(:microsecond)}",
      source_id: :test_suite,
      entity_ref: %{type: :test_execution, name: "implementation_tests"},
      content_hash: hash,
      content_type: "application/json",
      raw_data: raw_data,
      fetched_at: DateTime.utc_now(),
      request_fingerprint: :crypto.hash(:sha256, "test_execution") |> Base.encode16(case: :lower) |> String.slice(0, 16)
    }
  end

  defp build_quality_artifact(result) do
    raw_data = Jason.encode!(result.quality_gates)
    hash = :crypto.hash(:sha256, raw_data) |> Base.encode16(case: :lower)

    %{
      id: "quality_gates_#{System.system_time(:microsecond)}",
      source_id: :quality_system,
      entity_ref: %{type: :quality_assessment, name: "implementation_quality"},
      content_hash: hash,
      content_type: "application/json",
      raw_data: raw_data,
      fetched_at: DateTime.utc_now(),
      request_fingerprint: :crypto.hash(:sha256, "quality_gates") |> Base.encode16(case: :lower) |> String.slice(0, 16)
    }
  end

  defp build_implementation_assertion([code_artifact | _]) do
    %{
      id: "implementation_assertion_#{System.system_time(:microsecond)}",
      claim: :implementation_successful,
      subject: %{type: :code_change, name: "autonomous_implementation"},
      value: "implemented",
      source_id: :autoevolve_engine,
      artifact_hash: code_artifact.content_hash,
      confidence: 0.95,
      created_at: DateTime.utc_now()
    }
  end

  defp build_quality_assertion([_, _, quality_artifact]) do
    %{
      id: "quality_assertion_#{System.system_time(:microsecond)}",
      claim: :quality_gates_passed,
      subject: %{type: :code_quality, name: "implementation_quality"},
      value: "passed",
      source_id: :quality_system,
      artifact_hash: quality_artifact.content_hash,
      confidence: 0.9,
      created_at: DateTime.utc_now()
    }
  end

  defp build_test_assertion([_, test_artifact | _]) do
    %{
      id: "test_assertion_#{System.system_time(:microsecond)}",
      claim: :tests_passing,
      subject: %{type: :test_suite, name: "implementation_tests"},
      value: "all_passed",
      source_id: :test_suite,
      artifact_hash: test_artifact.content_hash,
      confidence: 1.0,
      created_at: DateTime.utc_now()
    }
  end

  defp calculate_quality_score(result) do
    base_score = 85
    coverage_bonus = result.test_results.coverage * 0.1
    quality_bonus = if all_quality_gates_passed?(result.quality_gates), do: 10, else: 0

    base_score + coverage_bonus + quality_bonus
  end

  defp all_quality_gates_passed?(quality_gates) do
    Enum.all?(quality_gates, fn {_gate, status} -> status == :passed end)
  end
end

# Usage
case AutoevolveValidationExample.validate_autonomous_implementation("ISSUE-123") do
  {:ok, :implementation_approved, result} ->
    IO.puts("✅ Implementation approved! Quality score: #{result.quality_score}")

  {:error, :implementation_rejected, result} ->
    IO.puts("❌ Implementation rejected: #{length(result.violations)} violations")
end
```

### 4. LLM Reasoning Chain Validation

```elixir
defmodule LLMReasoningExample do
  alias Prismatic.Epistemic.{VerdictSchema, VerdictArtifactEnforcer}

  def validate_reasoning_chain(prompt, model_output) do
    # Simulate LLM reasoning result
    llm_result = %{
      reasoning_claim: "Logical reasoning about user query",
      model: "claude-3-sonnet",
      prompt: prompt,
      model_output: model_output,
      reasoning_steps: [
        "1. Analyze user intent from prompt",
        "2. Identify relevant knowledge domains",
        "3. Apply logical reasoning",
        "4. Synthesize coherent response"
      ],
      steps_count: 4,
      reasoning_complete: true,
      hallucination_detected: false,
      context: %{
        session_id: "session_#{System.system_time(:microsecond)}",
        conversation_length: 3,
        reasoning_type: "deductive"
      }
    }

    # Create LLM reasoning verdict
    verdict = VerdictSchema.from_llm_reasoning(llm_result, 0.82)

    # Build reasoning artifacts
    artifacts = [
      build_prompt_artifact(llm_result),
      build_reasoning_artifact(llm_result),
      build_output_artifact(llm_result)
    ]

    # Generate reasoning assertions
    assertions = [
      build_coherence_assertion(artifacts),
      build_completeness_assertion(artifacts)
    ]

    # Standard enforcement for LLM reasoning
    case VerdictArtifactEnforcer.enforce(verdict,
      artifacts: artifacts,
      assertions: assertions,
      level: :standard
    ) do
      {:ok, %{status: status}} when status in [:passed, :warned] ->
        {:ok, :reasoning_valid, %{
          verdict: verdict,
          quality_score: assess_reasoning_quality(llm_result),
          hallucination_risk: :low
        }}

      {:error, %{violations: violations}} ->
        {:error, :reasoning_invalid, %{
          violations: violations,
          recommendation: "Review reasoning chain"
        }}
    end
  end

  defp build_prompt_artifact(result) do
    raw_data = result.prompt
    hash = :crypto.hash(:sha256, raw_data) |> Base.encode16(case: :lower)

    %{
      id: "prompt_#{System.system_time(:microsecond)}",
      source_id: :user_input,
      entity_ref: %{type: :llm_prompt, name: "user_query"},
      content_hash: hash,
      content_type: "text/plain",
      raw_data: raw_data,
      fetched_at: DateTime.utc_now(),
      request_fingerprint: :crypto.hash(:sha256, "prompt") |> Base.encode16(case: :lower) |> String.slice(0, 16)
    }
  end

  defp build_reasoning_artifact(result) do
    raw_data = Jason.encode!(result.reasoning_steps)
    hash = :crypto.hash(:sha256, raw_data) |> Base.encode16(case: :lower)

    %{
      id: "reasoning_steps_#{System.system_time(:microsecond)}",
      source_id: :llm_reasoning,
      entity_ref: %{type: :reasoning_chain, name: "logical_steps"},
      content_hash: hash,
      content_type: "application/json",
      raw_data: raw_data,
      fetched_at: DateTime.utc_now(),
      request_fingerprint: :crypto.hash(:sha256, "reasoning") |> Base.encode16(case: :lower) |> String.slice(0, 16)
    }
  end

  defp build_output_artifact(result) do
    raw_data = result.model_output
    hash = :crypto.hash(:sha256, raw_data) |> Base.encode16(case: :lower)

    %{
      id: "model_output_#{System.system_time(:microsecond)}",
      source_id: :llm_engine,
      entity_ref: %{type: :llm_response, name: result.model},
      content_hash: hash,
      content_type: "text/plain",
      raw_data: raw_data,
      fetched_at: DateTime.utc_now(),
      request_fingerprint: :crypto.hash(:sha256, "output") |> Base.encode16(case: :lower) |> String.slice(0, 16)
    }
  end

  defp build_coherence_assertion([prompt_artifact, reasoning_artifact | _]) do
    %{
      id: "coherence_assertion_#{System.system_time(:microsecond)}",
      claim: :reasoning_coherent,
      subject: %{type: :reasoning_chain, name: "logical_coherence"},
      value: "coherent",
      source_id: :llm_reasoning,
      artifact_hash: reasoning_artifact.content_hash,
      confidence: 0.85,
      created_at: DateTime.utc_now()
    }
  end

  defp build_completeness_assertion([_, reasoning_artifact, output_artifact]) do
    %{
      id: "completeness_assertion_#{System.system_time(:microsecond)}",
      claim: :reasoning_complete,
      subject: %{type: :reasoning_process, name: "completeness_check"},
      value: "complete",
      source_id: :llm_engine,
      artifact_hash: output_artifact.content_hash,
      confidence: 0.8,
      created_at: DateTime.utc_now()
    }
  end

  defp assess_reasoning_quality(result) do
    base_score = 75
    steps_bonus = min(result.steps_count * 5, 20)
    completion_bonus = if result.reasoning_complete, do: 10, else: 0
    hallucination_penalty = if result.hallucination_detected, do: -15, else: 0

    base_score + steps_bonus + completion_bonus + hallucination_penalty
  end
end

# Usage
prompt = "Explain the benefits of functional programming"
output = "Functional programming offers immutability, composability, and easier testing..."

case LLMReasoningExample.validate_reasoning_chain(prompt, output) do
  {:ok, :reasoning_valid, result} ->
    IO.puts("✅ Reasoning valid! Quality score: #{result.quality_score}")

  {:error, :reasoning_invalid, result} ->
    IO.puts("❌ Reasoning issues: #{length(result.violations)} violations")
end
```

---

## Advanced Usage Patterns

### 1. Batch Validation

```elixir
defmodule BatchValidationExample do
  alias Prismatic.Epistemic.VerdictArtifactEnforcer

  def validate_verdict_batch(verdicts, opts \\ []) do
    max_concurrency = Keyword.get(opts, :max_concurrency, 5)
    timeout = Keyword.get(opts, :timeout, 30_000)

    results = verdicts
      |> Task.async_stream(fn verdict ->
        artifacts = load_verdict_artifacts(verdict.id)
        assertions = load_verdict_assertions(verdict.id)

        VerdictArtifactEnforcer.enforce(verdict,
          artifacts: artifacts,
          assertions: assertions,
          level: :standard
        )
      end,
      max_concurrency: max_concurrency,
      timeout: timeout
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, reason} -> {:error, {:timeout, reason}}
    end)

    # Aggregate results
    {successes, failures} = Enum.split_with(results, fn
      {:ok, %{status: status}} when status in [:passed, :warned] -> true
      _ -> false
    end)

    %{
      total: length(verdicts),
      passed: length(successes),
      failed: length(failures),
      results: results
    }
  end

  defp load_verdict_artifacts(verdict_id) do
    # Implementation to load artifacts for verdict
    # This would typically query your storage system
    []
  end

  defp load_verdict_assertions(verdict_id) do
    # Implementation to load assertions for verdict
    # This would typically query your storage system
    []
  end
end
```

### 2. Custom Enforcement Levels

```elixir
defmodule CustomEnforcementExample do
  alias Prismatic.Epistemic.VerdictArtifactEnforcer

  def enforce_with_custom_rules(verdict, custom_level) do
    # First run standard enforcement
    case VerdictArtifactEnforcer.enforce(verdict, level: :permissive) do
      {:ok, %{violations: violations}} ->
        # Apply custom filtering based on your business rules
        filtered_violations = apply_custom_filters(violations, custom_level)

        if blocking_violations?(filtered_violations, custom_level) do
          {:error, %{
            status: :failed,
            violations: filtered_violations,
            custom_level: custom_level
          }}
        else
          {:ok, %{
            status: if(Enum.empty?(filtered_violations), do: :passed, else: :warned),
            violations: filtered_violations,
            custom_level: custom_level
          }}
        end

      {:error, result} ->
        {:error, result}
    end
  end

  defp apply_custom_filters(violations, :security_focused) do
    # Only security-related violations matter
    Enum.filter(violations, fn violation ->
      violation.check in [:provenance_chain, :artifact_integrity, :assertion_linking]
    end)
  end

  defp apply_custom_filters(violations, :high_confidence_only) do
    # Only violations for high-confidence verdicts
    Enum.filter(violations, fn violation ->
      violation.check in [:evidence_count_threshold, :source_diversity]
    end)
  end

  defp apply_custom_filters(violations, _custom_level), do: violations

  defp blocking_violations?(violations, :security_focused) do
    # Block on any security violations
    not Enum.empty?(violations)
  end

  defp blocking_violations?(violations, :high_confidence_only) do
    # Block only on critical evidence violations
    Enum.any?(violations, &(&1.severity == :critical))
  end

  defp blocking_violations?(violations, _), do: not Enum.empty?(violations)
end
```

### 3. Evidence Chain Analysis

```elixir
defmodule EvidenceChainExample do
  alias Prismatic.Epistemic.VerdictArtifactEnforcer

  def analyze_evidence_chain_integrity(artifacts, assertions) do
    case VerdictArtifactEnforcer.validate_evidence_chain(artifacts, assertions) do
      {:ok, %{valid: true, coverage: coverage}} ->
        analysis = %{
          status: :valid,
          coverage: coverage,
          artifacts_count: length(artifacts),
          assertions_count: length(assertions),
          integrity_score: calculate_integrity_score(coverage, artifacts, assertions)
        }

        {:ok, analysis}

      {:error, violations} ->
        analysis = %{
          status: :invalid,
          violations: violations,
          broken_links: count_broken_links(violations),
          recommendation: generate_fix_recommendation(violations)
        }

        {:error, analysis}
    end
  end

  defp calculate_integrity_score(coverage, artifacts, assertions) do
    base_score = coverage * 100
    diversity_bonus = min(length(artifacts) * 2, 10)
    assertion_bonus = min(length(assertions) * 1, 5)

    round(base_score + diversity_bonus + assertion_bonus)
  end

  defp count_broken_links(violations) do
    violations
    |> Enum.count(&(&1.check == :broken_evidence_link))
  end

  defp generate_fix_recommendation(violations) do
    broken_links = count_broken_links(violations)

    cond do
      broken_links > 0 ->
        "Fix #{broken_links} broken artifact references in assertions"

      Enum.any?(violations, &(&1.check == :artifact_integrity)) ->
        "Verify artifact content hashes and recompute if necessary"

      true ->
        "Review evidence chain structure and dependencies"
    end
  end
end

# Usage
artifacts = [build_artifact("data1"), build_artifact("data2")]
assertions = [build_assertion("assert1", "hash1"), build_assertion("assert2", "hash2")]

case EvidenceChainExample.analyze_evidence_chain_integrity(artifacts, assertions) do
  {:ok, analysis} ->
    IO.puts("Evidence chain valid: #{analysis.integrity_score}% integrity")

  {:error, analysis} ->
    IO.puts("Evidence chain broken: #{analysis.recommendation}")
end
```

---

## Integration Testing Examples

### Testing with ExUnit

```elixir
defmodule VerdictEnforcementIntegrationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Epistemic.{VerdictSchema, VerdictArtifactEnforcer}

  describe "enforcement integration" do
    test "enforces Trinity Bridge verdict with complete evidence chain" do
      # Arrange
      trinity_result = build_trinity_result()
      verdict = VerdictSchema.from_trinity_bridge(trinity_result, 0.9)
      artifacts = build_trinity_artifacts(trinity_result)
      assertions = build_trinity_assertions(artifacts)

      # Act
      result = VerdictArtifactEnforcer.enforce(verdict,
        artifacts: artifacts,
        assertions: assertions,
        level: :strict
      )

      # Assert
      assert {:ok, %{status: :passed}} = result
    end

    test "handles OSINT verdict with missing artifacts gracefully" do
      # Arrange
      osint_result = build_osint_result()
      verdict = VerdictSchema.from_osint(osint_result, 0.7)
      # Intentionally missing artifacts

      # Act
      result = VerdictArtifactEnforcer.enforce(verdict, level: :standard)

      # Assert
      assert {:ok, %{status: status}} = result
      assert status in [:passed, :warned]
    end

    test "rejects autoevolve verdict with failed quality gates" do
      # Arrange
      autoevolve_result = build_failed_autoevolve_result()
      verdict = VerdictSchema.from_autoevolve(autoevolve_result, 0.3)

      # Act
      result = VerdictArtifactEnforcer.enforce(verdict, level: :strict)

      # Assert
      assert {:error, %{status: :failed, violations: violations}} = result
      assert length(violations) > 0
    end
  end

  # Test data builders
  defp build_trinity_result do
    %{
      claim: "Test claim for Trinity Bridge",
      kuzu_result: %{nodes: 5, edges: 8, valid: true},
      prolog_result: %{consistent: true, proofs: 3},
      lean4_result: %{proof_valid: true, theorem: "test_theorem"}
    }
  end

  defp build_trinity_artifacts(result) do
    [
      build_test_artifact("kuzu_data", Jason.encode!(result.kuzu_result)),
      build_test_artifact("prolog_data", Jason.encode!(result.prolog_result)),
      build_test_artifact("lean4_data", Jason.encode!(result.lean4_result))
    ]
  end

  defp build_trinity_assertions(artifacts) do
    Enum.map(artifacts, fn artifact ->
      %{
        id: "assertion_#{System.system_time(:microsecond)}",
        claim: :verification_result,
        subject: %{type: :trinity_bridge, name: "verification"},
        value: "valid",
        source_id: :trinity_bridge,
        artifact_hash: artifact.content_hash,
        confidence: 0.9,
        created_at: DateTime.utc_now()
      }
    end)
  end

  defp build_test_artifact(name, data) do
    hash = :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
    fingerprint = :crypto.hash(:sha256, name) |> Base.encode16(case: :lower) |> String.slice(0, 16)

    %{
      id: "artifact_#{name}_#{System.system_time(:microsecond)}",
      source_id: :test_source,
      entity_ref: %{type: :test_data, name: name},
      content_hash: hash,
      content_type: "application/json",
      raw_data: data,
      fetched_at: DateTime.utc_now(),
      request_fingerprint: fingerprint
    }
  end
end
```

---

This comprehensive examples document demonstrates how to integrate VerdictArtifactEnforcer across all major platform components with practical, working code examples.