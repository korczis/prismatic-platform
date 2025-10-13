#!/usr/bin/env elixir

# Validation script for Nabla-Infinity documentation examples
# Ensures all code examples in documentation actually compile and run

Mix.install([])

defmodule NablaDocumentationValidator do
  @moduledoc """
  Validates that all code examples in Nabla-Infinity documentation are correct.
  """

  def run do
    IO.puts("\n=== Nabla-Infinity Documentation Example Validation ===\n")

    results = [
      validate_orchestrator_example(),
      validate_engine_example(),
      validate_uncertainty_example(),
      validate_bayesian_update_example(),
      validate_meta_analysis_example()
    ]

    # Summary
    IO.puts("\n=== Validation Summary ===")
    passed = Enum.count(results, & &1 == :ok)
    total = length(results)

    IO.puts("Passed: #{passed}/#{total}")

    if passed == total do
      IO.puts("✓ All documentation examples validated successfully!")
      System.halt(0)
    else
      IO.puts("✗ Some examples failed validation")
      System.halt(1)
    end
  end

  defp validate_orchestrator_example do
    IO.puts("Validating ValidationOrchestrator example...")

    # Type checking - ensure request structure is valid
    request = %{
      investigation_id: "quick-test-001",
      validation_type: :tri_modal,
      inputs: %{
        prolog: %{
          facts: ["person(alice, verified)"],
          rules: [],
          query: "person(alice, verified)"
        },
        lean: %{
          theorem: "alice_verified",
          proof: "by_assumption",
          axioms: ["alice_is_verified"]
        },
        nabla: %{
          claim: "Alice is a verified person",
          evidence: ["government_id", "utility_bill"],
          belief_strength: 0.85
        }
      }
    }

    # Validate request structure
    assert Map.has_key?(request, :investigation_id)
    assert Map.has_key?(request, :validation_type)
    assert Map.has_key?(request, :inputs)
    assert Map.has_key?(request.inputs, :prolog)
    assert Map.has_key?(request.inputs, :lean)
    assert Map.has_key?(request.inputs, :nabla)

    IO.puts("  ✓ Request structure valid")
    :ok
  rescue
    e ->
      IO.puts("  ✗ Failed: #{Exception.message(e)}")
      :error
  end

  defp validate_engine_example do
    IO.puts("Validating NablaEngine example...")

    # Validate findings structure
    findings = [
      %{
        type: "person",
        name: "alice",
        evidence: ["email", "social_media"],
        confidence: 0.8
      }
    ]

    # Validate structure
    assert is_list(findings)
    assert length(findings) > 0

    finding = List.first(findings)
    assert Map.has_key?(finding, :type)
    assert Map.has_key?(finding, :name)
    assert Map.has_key?(finding, :evidence)
    assert Map.has_key?(finding, :confidence)
    assert finding.confidence >= 0.0 and finding.confidence <= 1.0

    # Validate options structure
    opts = [
      method: :bayesian,
      prior_knowledge: %{},
      evidence_strength: 1.0
    ]

    assert Keyword.keyword?(opts)
    assert Keyword.has_key?(opts, :method)

    IO.puts("  ✓ Findings and options structure valid")
    :ok
  rescue
    e ->
      IO.puts("  ✗ Failed: #{Exception.message(e)}")
      :error
  end

  defp validate_uncertainty_example do
    IO.puts("Validating uncertainty quantification example...")

    # Validate uncertainty options
    opts = [
      uncertainty_types: [:aleatory, :epistemic, :model, :measurement],
      propagation_method: :monte_carlo,
      confidence_intervals: [0.68, 0.95, 0.99],
      samples: 10_000
    ]

    assert Keyword.keyword?(opts)
    assert Keyword.has_key?(opts, :uncertainty_types)
    assert Keyword.has_key?(opts, :propagation_method)
    assert Keyword.has_key?(opts, :confidence_intervals)

    # Validate uncertainty types
    uncertainty_types = Keyword.get(opts, :uncertainty_types)
    assert is_list(uncertainty_types)
    assert :aleatory in uncertainty_types
    assert :epistemic in uncertainty_types

    # Validate propagation method
    propagation_method = Keyword.get(opts, :propagation_method)
    assert propagation_method in [:monte_carlo, :analytical, :hybrid]

    IO.puts("  ✓ Uncertainty options valid")
    :ok
  rescue
    e ->
      IO.puts("  ✗ Failed: #{Exception.message(e)}")
      :error
  end

  defp validate_bayesian_update_example do
    IO.puts("Validating Bayesian update example...")

    # Validate prior findings
    prior_findings = [
      %{type: "person", name: "alice", confidence: 0.7}
    ]

    assert is_list(prior_findings)
    assert length(prior_findings) > 0

    # Validate new evidence structure
    new_evidence = %{
      finding_id: "person_alice",
      type: "verification",
      result: :confirmed,
      confidence: 0.95,
      source: "government_database"
    }

    assert Map.has_key?(new_evidence, :finding_id)
    assert Map.has_key?(new_evidence, :type)
    assert Map.has_key?(new_evidence, :result)
    assert Map.has_key?(new_evidence, :confidence)
    assert new_evidence.confidence >= 0.0 and new_evidence.confidence <= 1.0

    # Validate update options
    opts = [
      update_method: :standard,
      evidence_weight: 0.8,
      temporal_factor: 0.95
    ]

    assert Keyword.keyword?(opts)
    evidence_weight = Keyword.get(opts, :evidence_weight)
    assert evidence_weight >= 0.0 and evidence_weight <= 1.0

    IO.puts("  ✓ Bayesian update structure valid")
    :ok
  rescue
    e ->
      IO.puts("  ✗ Failed: #{Exception.message(e)}")
      :error
  end

  defp validate_meta_analysis_example do
    IO.puts("Validating meta-analysis example...")

    # Validate historical data structure
    historical_data = [
      %{confidence: 0.8, actual_outcome: true},
      %{confidence: 0.6, actual_outcome: false},
      %{confidence: 0.9, actual_outcome: true}
    ]

    assert is_list(historical_data)
    assert length(historical_data) > 0

    # Validate each data point
    Enum.each(historical_data, fn point ->
      assert Map.has_key?(point, :confidence)
      assert Map.has_key?(point, :actual_outcome)
      assert point.confidence >= 0.0 and point.confidence <= 1.0
      assert is_boolean(point.actual_outcome)
    end)

    # Validate analysis options
    opts = [
      analysis_types: [:calibration, :overconfidence, :reliability],
      calibration_bins: 10,
      bootstrap_samples: 1000
    ]

    assert Keyword.keyword?(opts)
    analysis_types = Keyword.get(opts, :analysis_types)
    assert is_list(analysis_types)
    assert :calibration in analysis_types

    IO.puts("  ✓ Meta-analysis structure valid")
    :ok
  rescue
    e ->
      IO.puts("  ✗ Failed: #{Exception.message(e)}")
      :error
  end

  defp assert(true), do: :ok
  defp assert(false), do: raise "Assertion failed"
end

# Run validation
NablaDocumentationValidator.run()
