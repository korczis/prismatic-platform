#!/usr/bin/env elixir

# Test script to verify counterfactual sanitization
# Run with: mix run test_sanitized_counterfactuals.exs

# Enable STRATIFIED_COUNTERFACTUALS for testing
System.put_env("STRATIFIED_COUNTERFACTUALS", "true")

alias Sparkline.Analysis.{ResponseFormatter, CounterfactualSanitizer}
alias Sparkline.Core.{Orchestrator, CounterfactualEngine}

defmodule TestRunner do
  def run do
    IO.puts("\n=== TESTING COUNTERFACTUAL SANITIZATION ===\n")

    # Test input
    input = %{
      request_id: "test_#{:rand.uniform(10000)}",
      content: """
      Big Tech companies are investing billions in AI infrastructure.
      The race to develop AGI is accelerating rapidly.
      #AI #Tech #Innovation
      """,
      platform: "x",
      input_type: :text,
      input_metadata: %{"platform" => "x"}
    }

    IO.puts("Testing with content:")
    IO.puts(input.content)
    IO.puts("\nPlatform: #{input.platform}\n")

    # Run analysis
    IO.puts("Running analysis...")

    result =
      Orchestrator.analyze(%{
        content: input.content,
        platform: input.platform,
        timing: DateTime.utc_now()
      })

    # Format response
    IO.puts("Formatting response...")
    formatted = ResponseFormatter.format_response(result, input, false)

    # Check legacy counterfactuals
    IO.puts("\n=== LEGACY COUNTERFACTUALS ===\n")
    legacy = formatted[:counterfactuals] || []

    if Enum.empty?(legacy) do
      IO.puts("No legacy counterfactuals generated")
    else
      Enum.each(legacy, fn cf ->
        IO.puts("Change: #{cf[:change] || cf["change"]}")
        IO.puts("Explanation: #{cf[:explanation] || cf["explanation"]}")

        # Check for percentage claims
        explanation = cf[:explanation] || cf["explanation"] || ""

        if String.contains?(explanation, "%") do
          IO.puts("⚠️  VIOLATION: Contains percentage claim!")
        else
          IO.puts("✅ No percentage claims")
        end

        IO.puts("---")
      end)
    end

    # Check stratified counterfactuals if enabled
    stratified =
      get_in(formatted, [:extensions, "counterfactuals", "stratified"]) ||
        get_in(formatted, [:extensions, :counterfactuals, :stratified])

    if stratified do
      IO.puts("\n=== STRATIFIED COUNTERFACTUALS ===\n")

      # Check Tier 1
      tier1 = stratified["tier_1"] || stratified[:tier_1] || []
      IO.puts("TIER 1 (Fundamentals): #{length(tier1)} items")
      check_tier_items(tier1, "Tier 1")

      # Check Tier 2
      tier2 = stratified["tier_2"] || stratified[:tier_2] || []
      IO.puts("\nTIER 2 (Strategic): #{length(tier2)} items")
      check_tier_items(tier2, "Tier 2")

      # Check Tier 3
      tier3 = stratified["tier_3"] || stratified[:tier_3] || []
      IO.puts("\nTIER 3 (Experimental): #{length(tier3)} items")
      check_tier_items(tier3, "Tier 3")

      # Check all items
      all_items = stratified["all"] || stratified[:all] || []
      IO.puts("\n=== ALL ITEMS (Flattened): #{length(all_items)} items ===\n")

      # Check for violations in all items
      violations =
        Enum.filter(all_items, fn item ->
          has_percentage_violation?(item) || has_psychometric_violation?(item)
        end)

      if Enum.empty?(violations) do
        IO.puts("✅ ALL ITEMS COMPLIANT - No violations found!")
      else
        IO.puts("⚠️  #{length(violations)} VIOLATIONS FOUND:")
        Enum.each(violations, &report_violation/1)
      end
    else
      IO.puts("\n=== STRATIFIED COUNTERFACTUALS NOT ENABLED ===\n")
      IO.puts("Set STRATIFIED_COUNTERFACTUALS=true to test")
    end

    IO.puts("\n=== TEST COMPLETE ===\n")
  end

  defp check_tier_items(items, tier_name) do
    Enum.each(items, fn item ->
      content = item["content"] || item[:content] || ""
      signal_source = item["signal_source"] || item[:signal_source] || ""

      IO.puts("\n• Content: #{String.slice(content, 0, 60)}...")
      IO.puts("  Signal: #{signal_source}")

      # Check violations
      if has_percentage_violation?(item) do
        IO.puts("  ⚠️  PERCENTAGE VIOLATION")
      end

      if has_psychometric_violation?(item) do
        IO.puts("  ⚠️  PSYCHOMETRIC VIOLATION")
      end

      if not has_percentage_violation?(item) and not has_psychometric_violation?(item) do
        IO.puts("  ✅ Compliant")
      end
    end)
  end

  defp has_percentage_violation?(item) do
    content = item["content"] || item[:content] || ""
    explanation = item["explanation"] || item[:explanation] || ""

    String.contains?(content, "%") || String.contains?(explanation, "%")
  end

  defp has_psychometric_violation?(item) do
    signal_source = item["signal_source"] || item[:signal_source] || ""
    signal_key = item["signal_key"] || item[:signal_key] || ""
    content = item["content"] || item[:content] || ""

    psychometric_terms = [
      "openness",
      "conscientiousness",
      "extraversion",
      "neuroticism",
      "agreeableness",
      "trait_profile",
      "personality",
      "psychometric",
      "big_five"
    ]

    Enum.any?(psychometric_terms, fn term ->
      String.contains?(String.downcase(signal_source), term) ||
        String.contains?(String.downcase(signal_key), term) ||
        String.contains?(String.downcase(content), term)
    end)
  end

  defp report_violation(item) do
    content = item["content"] || item[:content] || ""
    signal_source = item["signal_source"] || item[:signal_source] || ""

    IO.puts("\nVIOLATION:")
    IO.puts("  Content: #{String.slice(content, 0, 60)}...")
    IO.puts("  Signal: #{signal_source}")

    if has_percentage_violation?(item) do
      IO.puts("  Issue: Contains percentage claims")
    end

    if has_psychometric_violation?(item) do
      IO.puts("  Issue: Contains psychometric language")
    end
  end
end

TestRunner.run()
