#!/usr/bin/env elixir

# CONTRACT COMPLIANCE AUDIT SCRIPT
# Tests stratified counterfactuals implementation against v1.5.0 contract

defmodule StratifiedAudit do
  def audit do
    # Set environment variable
    System.put_env("STRATIFIED_COUNTERFACTUALS", "true")

    # Load minimal dependencies
    Code.require_file("lib/sparkline_web/controllers/api/v1/analysis_json.ex")

    # Create test response data
    test_response = %{
      "analysis" => %{"decision" => "post", "score" => 0.65, "confidence" => 0.75},
      "counterfactuals" => [
        %{
          "change" => "headline",
          "delta" => 0.24,
          "confidence" => 0.86,
          "explanation" => "Add specific numbers to headline"
        },
        %{
          "change" => "timing",
          "delta" => 0.20,
          "confidence" => 0.85,
          "explanation" => "Post between 9-10am local time"
        },
        %{
          "change" => "format",
          "delta" => 0.22,
          "confidence" => 0.87,
          "explanation" => "Convert to bullet points"
        }
      ],
      "analysis_traits" => %{
        "trait_profile" => %{
          "openness" => 0.65,
          "engagement_optimization" => 0.72
        }
      },
      "platform_intelligence" => %{
        "decision_gates" => %{
          "x" => %{"gate_pass_probability" => 0.45},
          "linkedin" => %{"probability" => 0.38}
        }
      },
      "meta" => %{"deterministic" => true}
    }

    # Apply the extension function
    result =
      apply(
        SparklineWeb.Api.V1.AnalysisJSON,
        :add_stratified_counterfactuals_extension,
        [test_response, nil, nil]
      )

    IO.puts("\n=== CONTRACT COMPLIANCE AUDIT RESULTS ===\n")

    # Check 1: Extensions field exists
    has_extensions = Map.has_key?(result, "extensions")
    IO.puts("✓ Rule 1: Extensions field exists: #{has_extensions}")

    # Check 2: Counterfactuals in extensions
    has_cf_extension = get_in(result, ["extensions", "counterfactuals"]) != nil
    IO.puts("✓ Rule 2: Counterfactuals in extensions: #{has_cf_extension}")

    if has_cf_extension do
      cf_ext = get_in(result, ["extensions", "counterfactuals"])

      # Check 3: Stratified structure exists
      has_stratified = Map.has_key?(cf_ext, "stratified")
      IO.puts("✓ Rule 3: Stratified structure exists: #{has_stratified}")

      if has_stratified do
        stratified = cf_ext["stratified"]

        # Check 4: All field exists
        has_all = Map.has_key?(stratified, "all")
        IO.puts("✓ Rule 4: 'all' field exists: #{has_all}")

        # Check 5: Tiers exist
        has_tiers = Map.has_key?(stratified, "tiers")
        IO.puts("✓ Rule 5: Tiers structure exists: #{has_tiers}")

        # Check 6: Tier 3 items marked as EXPERIMENT
        if has_all and is_list(stratified["all"]) do
          tier_3_items = Enum.filter(stratified["all"], &(&1["tier"] == "experimental"))

          all_marked =
            Enum.all?(tier_3_items, fn item ->
              String.starts_with?(item["content"] || "", "EXPERIMENT:")
            end)

          IO.puts("✓ Rule 6: Tier 3 items marked as EXPERIMENT: #{all_marked}")
        end

        # Check 7: No psychometric language in signal_source
        if has_all and is_list(stratified["all"]) do
          no_psych =
            Enum.all?(stratified["all"], fn item ->
              source = item["signal_source"] || ""
              not String.contains?(source, "trait_profile")
            end)

          IO.puts("✓ Rule 7: No psychometric language in signal_source: #{no_psych}")
        end

        # Check 8: Ordering documented
        has_contract = Map.has_key?(cf_ext, "contract")
        IO.puts("✓ Rule 8: Contract documentation exists: #{has_contract}")

        if has_contract do
          contract = cf_ext["contract"]
          IO.inspect(contract, label: "\nContract details")
        end
      end
    end

    # Check canonical fields still exist
    has_canonical_cf = Map.has_key?(result, "counterfactuals")

    IO.puts(
      "\n✓ Backward compatibility: Legacy counterfactuals field exists: #{has_canonical_cf}"
    )

    # Check deprecation markers
    has_deprecations = get_in(result, ["meta", "deprecations"]) != nil
    IO.puts("✓ Deprecation markers present: #{has_deprecations}")

    IO.puts("\n=== AUDIT COMPLETE ===\n")
  end
end

# Run the audit
StratifiedAudit.audit()
