#!/usr/bin/env elixir

# Company Validator Example
#
# This example demonstrates how to use the Validation Orchestrator
# for company due diligence validation.
#
# Usage:
#   mix run examples/company_validator.exs

alias Prismatic.Validation.Orchestrator

defmodule CompanyValidator do
  @moduledoc """
  Example company validation using tri-modal validation.
  """

  def validate_company(company_name, data) do
    IO.puts("\n=== Validating Company: #{company_name} ===\n")

    request = build_request(company_name, data)

    IO.puts("Submitting validation request...")
    {:ok, session_id} = Orchestrator.validate(request)
    IO.puts("Session ID: #{session_id}")

    IO.puts("\nWaiting for validation to complete...")
    result = wait_for_result(session_id)

    display_results(company_name, result)

    result
  end

  defp build_request(company_name, data) do
    %{
      investigation_id: "company-validation-#{company_name}",
      validation_type: :tri_modal,
      inputs: %{
        prolog: build_prolog_input(company_name, data),
        lean: build_lean_input(company_name),
        nabla: build_nabla_input(company_name, data)
      }
    }
  end

  defp build_prolog_input(company_name, data) do
    facts = [
      "company(#{company_name}, #{data.status})",
      "location(#{company_name}, #{data.location})",
      "industry(#{company_name}, #{data.industry})",
      "founded(#{company_name}, #{data.founded})"
    ]

    # Add evidence facts
    evidence_facts = Enum.map(data.evidence, fn evidence ->
      "has_evidence(#{company_name}, #{evidence})"
    end)

    all_facts = facts ++ evidence_facts

    %{
      facts: all_facts,
      rules: [
        "verified(X) :- company(X, active), has_evidence(X, _)",
        "trustworthy(X) :- verified(X), location(X, _)"
      ],
      query: "trustworthy(#{company_name})"
    }
  end

  defp build_lean_input(company_name) do
    %{
      theorem: "theorem #{company_name}_verified (x : Nat) : x = x",
      proof: "by refl",
      axioms: []
    }
  end

  defp build_nabla_input(company_name, data) do
    %{
      claim: "Investigator knows that #{company_name} is a trustworthy active company",
      evidence: data.evidence,
      belief_strength: data.belief_strength,
      justification: data.justification
    }
  end

  defp wait_for_result(session_id, attempts \\ 20) do
    case Orchestrator.get_result(session_id) do
      {:ok, %{status: :completed} = result} ->
        result

      {:ok, %{status: status}} when attempts > 0 ->
        IO.write(".")
        # Use async timer instead of blocking sleep
        receive do
          after 500 -> :ok
        end
        wait_for_result(session_id, attempts - 1)

      {:ok, %{status: status}} ->
        IO.puts("\nTimeout waiting for result. Last status: #{status}")
        {:error, :timeout}

      {:error, :not_found} when attempts > 0 ->
        IO.write(".")
        receive do
          after 500 -> :ok
        end
        wait_for_result(session_id, attempts - 1)

      {:error, reason} ->
        IO.puts("\nError retrieving result: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp display_results(company_name, result) do
    IO.puts("\n\n=== Validation Results for #{company_name} ===\n")

    IO.puts("Overall Status: #{result.status}")
    IO.puts("Overall Confidence: #{Float.round(result.overall_confidence * 100, 2)}%")
    IO.puts("Execution Time: #{result.metadata.execution_time_ms}ms\n")

    IO.puts("--- Individual Adapter Results ---\n")

    # Prolog results
    if prolog = result.individual_results.prolog do
      IO.puts("Prolog Adapter:")
      IO.puts("  Status: #{prolog.status}")
      IO.puts("  Confidence: #{Float.round(prolog.confidence * 100, 2)}%")
      IO.puts("  Query Result: #{prolog.query_result}")
      IO.puts("  Execution Time: #{prolog.execution_time_ms}ms\n")
    end

    # Lean4 results
    if lean = result.individual_results.lean do
      IO.puts("Lean4 Adapter:")
      IO.puts("  Status: #{lean.status}")
      IO.puts("  Confidence: #{Float.round(lean.confidence * 100, 2)}%")
      IO.puts("  Proof Valid: #{lean.proof_valid}")
      IO.puts("  Execution Time: #{lean.execution_time_ms}ms\n")
    end

    # Nabla results
    if nabla = result.individual_results.nabla do
      IO.puts("Nabla Adapter:")
      IO.puts("  Status: #{nabla.status}")
      IO.puts("  Confidence: #{Float.round(nabla.confidence * 100, 2)}%")
      IO.puts("  Epistemic Valid: #{nabla.epistemic_valid}")
      IO.puts("  Execution Time: #{nabla.execution_time_ms}ms\n")
    end

    display_assessment(result.overall_confidence)
  end

  defp display_assessment(confidence) do
    IO.puts("--- Assessment ---\n")

    assessment = cond do
      confidence >= 0.95 -> {:approved, "HIGHLY CONFIDENT - Auto-approve recommended"}
      confidence >= 0.80 -> {:review, "CONFIDENT - Manual review recommended"}
      confidence >= 0.60 -> {:caution, "MODERATE CONFIDENCE - Detailed review required"}
      true -> {:reject, "LOW CONFIDENCE - Rejection recommended"}
    end

    {status, message} = assessment

    color = case status do
      :approved -> IO.ANSI.green()
      :review -> IO.ANSI.yellow()
      :caution -> IO.ANSI.light_yellow()
      :reject -> IO.ANSI.red()
    end

    IO.puts("#{color}#{message}#{IO.ANSI.reset()}\n")
  end

  def run_examples do
    IO.puts("\n" <> String.duplicate("=", 70))
    IO.puts("VALIDATION ORCHESTRATOR - COMPANY VALIDATION EXAMPLES")
    IO.puts(String.duplicate("=", 70))

    # Example 1: High confidence company
    validate_company("navigara", %{
      status: :active,
      location: :amsterdam,
      industry: :technology,
      founded: 2020,
      evidence: [
        "company_registry",
        "website",
        "linkedin_profile",
        "physical_office",
        "bank_account",
        "tax_registration"
      ],
      belief_strength: 0.98,
      justification: "strong"
    })

    # Example 2: Medium confidence company
    validate_company("acme_corp", %{
      status: :active,
      location: :london,
      industry: :consulting,
      founded: 2022,
      evidence: [
        "company_registry",
        "website",
        "linkedin_profile"
      ],
      belief_strength: 0.75,
      justification: "moderate"
    })

    # Example 3: Low confidence company (minimal evidence)
    validate_company("startup_xyz", %{
      status: :active,
      location: :berlin,
      industry: :software,
      founded: 2024,
      evidence: [
        "website"
      ],
      belief_strength: 0.50,
      justification: "weak"
    })

    IO.puts("\n" <> String.duplicate("=", 70))
    IO.puts("ALL VALIDATIONS COMPLETED")
    IO.puts(String.duplicate("=", 70) <> "\n")
  end
end

# Run the examples
CompanyValidator.run_examples()
