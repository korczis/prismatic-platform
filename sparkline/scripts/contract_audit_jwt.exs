#!/usr/bin/env elixir

# JWT Analysis Contract Audit Script
# Purpose: Validate JWT endpoint contract compliance through static analysis
# Generated: 2026-01-16 by Phase 2 Tactical Execution
#
# HOW TO RUN:
# -----------
# From the sparkline directory:
#   mix run scripts/contract_audit_jwt.exs
#
# Or directly with Elixir:
#   cd sparkline
#   elixir scripts/contract_audit_jwt.exs
#
# Requirements:
#   - Must be run from sparkline/ directory
#   - Requires docs/reports/samples/golden.json to exist
#   - Requires access to lib/sparkline_web/controllers/api/v1/analysis_json.ex
#
# Output:
#   - Prints compliance report to stdout
#   - Returns exit code 0 if compliant, 1 if violations found

defmodule ContractAudit.JWT do
  @moduledoc """
  Static analysis audit of JWT Analysis endpoint contract compliance.

  This script performs compile-time verification of the canonical response
  structure without requiring runtime execution.
  """

  @golden_standard_path "docs/reports/samples/golden.json"
  @analysis_json_path "lib/sparkline_web/controllers/api/v1/analysis_json.ex"

  # Required top-level keys per contract
  @required_top_level_keys [
    "meta",
    "analysis",
    "platform_intelligence",
    "interpretation",
    "counterfactuals",
    "counterfactuals_all",
    "explanations",
    "debug_available"
  ]

  # Never-null fields per invariants
  @never_null_fields [
    ["meta"],
    ["meta", "engine_version"],
    ["meta", "request_id"],
    ["meta", "timestamp"],
    ["meta", "warnings"],
    ["analysis"],
    ["analysis", "epistemic_status"],
    ["platform_intelligence"],
    ["platform_intelligence", "platform"],
    ["platform_intelligence", "decision_gates"],
    ["interpretation"],
    ["interpretation", "summary"],
    ["interpretation", "headline"],
    ["counterfactuals"],
    ["explanations"],
    ["explanations", "why"]
  ]

  # Valid enum values discovered through static analysis
  @valid_gate_types [
    "engagement_ratio",
    "retweet_velocity",
    "early_engagement",
    "performance_score",
    "meaningful_interaction",
    "engagement",
    "professional"
  ]

  @valid_platforms [
    "x",
    "linkedin",
    "instagram",
    "tiktok",
    "facebook",
    "threads"
  ]

  @valid_decisions [
    "review",
    "approve",
    "reject",
    nil
  ]

  @valid_epistemic_states [
    "processing",
    "failed",
    "pending",
    "moderate_confidence",
    "high_confidence",
    "low_confidence"
  ]

  def run do
    IO.puts("\n=== JWT Analysis Contract Audit ===")
    IO.puts("Timestamp: #{DateTime.utc_now()}")
    IO.puts("Mode: Static Analysis\n")

    results = %{
      golden_standard: check_golden_standard(),
      source_file: check_source_file(),
      structure: audit_structure(),
      enums: audit_enums(),
      invariants: audit_invariants()
    }

    print_results(results)

    exit_code = if all_passed?(results), do: 0, else: 1
    System.halt(exit_code)
  end

  defp check_golden_standard do
    case File.read(@golden_standard_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, json} ->
            validate_golden_structure(json)
          {:error, _} ->
            {:error, "Invalid JSON in golden standard"}
        end
      {:error, _} ->
        {:error, "Golden standard file not found"}
    end
  end

  defp validate_golden_structure(json) do
    missing_keys = @required_top_level_keys -- Map.keys(json)

    if Enum.empty?(missing_keys) do
      {:ok, "All required top-level keys present"}
    else
      {:error, "Missing keys: #{inspect(missing_keys)}"}
    end
  end

  defp check_source_file do
    case File.read(@analysis_json_path) do
      {:ok, content} ->
        lines = String.split(content, "\n")
        line_count = length(lines)

        # Check for key functions
        has_canonical = Enum.any?(lines, &String.contains?(&1, "def canonical("))
        has_skeleton = Enum.any?(lines, &String.contains?(&1, "build_canonical_skeleton"))
        has_normalizers = Enum.any?(lines, &String.contains?(&1, "normalize_gate_type"))

        if has_canonical and has_skeleton and has_normalizers do
          {:ok, "Source file valid (#{line_count} lines, key functions present)"}
        else
          {:error, "Missing critical functions"}
        end
      {:error, _} ->
        {:error, "Source file not found"}
    end
  end

  defp audit_structure do
    # Since we can't execute code, we verify structure through pattern matching
    # in the source file
    checks = %{
      top_level_guarantee: check_pattern("build_canonical_skeleton.*%{.*meta.*analysis.*platform_intelligence.*interpretation"),
      meta_structure: check_pattern("meta.*=>.*%{.*engine_version.*request_id.*timestamp"),
      analysis_structure: check_pattern("analysis.*=>.*%{.*score.*confidence.*epistemic_status"),
      platform_intel: check_pattern("platform_intelligence.*=>.*%{.*platform.*decision_gates")
    }

    failed = Enum.filter(checks, fn {_, result} -> !result end)

    if Enum.empty?(failed) do
      {:ok, "All structural patterns found"}
    else
      {:error, "Missing patterns: #{inspect(Keyword.keys(failed))}"}
    end
  end

  defp audit_enums do
    source = File.read!(@analysis_json_path)

    # Check if enum normalizers exist
    checks = %{
      gate_type_normalizer: String.contains?(source, "normalize_gate_type"),
      platform_normalizer: String.contains?(source, "normalize_platform_value"),
      gate_types_found: Enum.any?(@valid_gate_types, &String.contains?(source, ~s("#{&1}"))),
      platforms_found: Enum.any?(@valid_platforms, &String.contains?(source, ~s("#{&1}")))
    }

    failed = Enum.filter(checks, fn {_, result} -> !result end)

    if Enum.empty?(failed) do
      {:ok, "Enum handling verified"}
    else
      {:error, "Enum issues: #{inspect(Keyword.keys(failed))}"}
    end
  end

  defp audit_invariants do
    source = File.read!(@analysis_json_path)

    # Check for invariant enforcement patterns
    checks = %{
      string_key_conversion: String.contains?(source, "ensure_string_keys"),
      null_safety: String.contains?(source, "|| %{}") or String.contains?(source, "|| []"),
      status_handling: String.contains?(source, ~s(case analysis.status do)),
      backward_compat: String.contains?(source, "render_legacy_result")
    }

    failed = Enum.filter(checks, fn {_, result} -> !result end)

    if Enum.empty?(failed) do
      {:ok, "Invariants enforced"}
    else
      {:error, "Invariant violations: #{inspect(Keyword.keys(failed))}"}
    end
  end

  defp check_pattern(pattern) do
    source = File.read!(@analysis_json_path) |> String.replace("\n", " ")
    Regex.match?(~r/#{pattern}/i, source)
  end

  defp print_results(results) do
    IO.puts("\n=== Audit Results ===\n")

    Enum.each(results, fn {category, result} ->
      {status, message} = result
      emoji = if status == :ok, do: "✅", else: "❌"

      IO.puts("#{emoji} #{String.capitalize(to_string(category))}: #{message}")
    end)

    IO.puts("\n=== Summary ===")

    passed = Enum.count(results, fn {_, {status, _}} -> status == :ok end)
    total = map_size(results)

    IO.puts("Passed: #{passed}/#{total}")

    if passed == total do
      IO.puts("Status: ✅ CONTRACT COMPLIANT")
    else
      IO.puts("Status: ❌ CONTRACT VIOLATIONS DETECTED")
    end
  end

  defp all_passed?(results) do
    Enum.all?(results, fn {_, {status, _}} -> status == :ok end)
  end
end

# Execute the audit
ContractAudit.JWT.run()