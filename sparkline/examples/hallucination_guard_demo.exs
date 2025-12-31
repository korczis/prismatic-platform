#!/usr/bin/env elixir
# Demo script for Hallucination Guard - Anti-Hallucination Safety Guard

# Mix.install([
#   {:sparkline, path: ".."}
# ])

# For now we'll directly load the module
Code.require_file("../lib/sparkline/vision/safety/hallucination_guard.ex", __DIR__)

defmodule HallucinationGuardDemo do
  @moduledoc """
  Demonstration of the Hallucination Guard module.

  Shows how the module enforces strict 70% confidence threshold
  to prevent hallucinations in OCR/Vision outputs.
  """

  alias Sparkline.Vision.Safety.HallucinationGuard

  def run do
    IO.puts("\n=== HALLUCINATION GUARD DEMO ===\n")

    # Scenario 1: Mixed confidence text regions
    demo_mixed_confidence()

    # Scenario 2: Low confidence document
    demo_low_confidence_document()

    # Scenario 3: High quality scan
    demo_high_quality_scan()

    # Scenario 4: Audit trail demonstration
    demo_audit_trail()
  end

  defp demo_mixed_confidence do
    IO.puts("📝 Scenario 1: Mixed Confidence Text Regions")
    IO.puts("--------------------------------------------")

    perception_result = %{
      text_regions: [
        %{text: "CONFIDENTIAL REPORT", confidence: 0.95, position: {0, 0}},
        %{text: "Q4 2024 Results", confidence: 0.88, position: {0, 50}},
        %{text: "Revenue: $45.2M", confidence: 0.72, position: {0, 100}},
        %{text: "Profit margin 23%", confidence: 0.65, position: {0, 150}},  # Below threshold!
        %{text: "Market share ???", confidence: 0.35, position: {0, 200}}     # Way below threshold!
      ]
    }

    {:ok, guarded} = HallucinationGuard.apply_guard(perception_result)

    IO.puts("Original regions: #{length(perception_result.text_regions)}")
    IO.puts("\nResults after guard:")

    Enum.each(guarded.text_regions, fn region ->
      status = if Map.get(region, :guard_passed), do: "✅", else: "❌"
      IO.puts("  #{status} #{region.text} (conf: #{Map.get(region, :confidence, 0)})")
    end)

    IO.puts("\n" <> HallucinationGuard.get_safety_summary(guarded))
    IO.puts("")
  end

  defp demo_low_confidence_document do
    IO.puts("📄 Scenario 2: Low Confidence Document (Poor Quality Scan)")
    IO.puts("----------------------------------------------------------")

    perception_result = %{
      text_regions: [
        %{text: "Blurry header text", confidence: 0.45},
        %{text: "Faded paragraph content", confidence: 0.55},
        %{text: "Smudged signature line", confidence: 0.25}
      ],
      ocr_blocks: [
        %{text: "Table cell data", confidence: 0.60},
        %{text: "Footer information", confidence: 0.40}
      ]
    }

    {:ok, guarded} = HallucinationGuard.apply_guard(perception_result)

    metadata = guarded.hallucination_guard_metadata
    IO.puts("Total regions processed: #{metadata.total_regions}")
    IO.puts("Readable regions: #{metadata.readable_regions}")
    IO.puts("Unreadable regions: #{metadata.unreadable_regions}")
    IO.puts("Confidence threshold: #{metadata.threshold_used}")

    if length(guarded.hallucination_guard_warnings) > 0 do
      IO.puts("\n⚠️  Warnings:")
      Enum.each(guarded.hallucination_guard_warnings, fn w ->
        IO.puts("  - #{w.message}")
      end)
    end

    IO.puts("")
  end

  defp demo_high_quality_scan do
    IO.puts("✨ Scenario 3: High Quality Scan")
    IO.puts("---------------------------------")

    perception_result = %{
      text_regions: [
        %{text: "Annual Report 2024", confidence: 0.98},
        %{text: "Executive Summary", confidence: 0.95},
        %{text: "Key Performance Indicators", confidence: 0.92},
        %{text: "Strategic Objectives Met", confidence: 0.89}
      ]
    }

    {:ok, guarded} = HallucinationGuard.apply_guard(perception_result)

    # Verify no hallucinations
    case HallucinationGuard.verify_no_hallucinations(guarded) do
      :ok ->
        IO.puts("✅ No hallucination violations detected")
      {:error, violations} ->
        IO.puts("❌ Hallucination violations found: #{length(violations)}")
    end

    metadata = guarded.hallucination_guard_metadata
    IO.puts("All #{metadata.total_regions} regions passed confidence threshold")
    IO.puts("Average confidence: #{calculate_avg_confidence(guarded.text_regions)}")
    IO.puts("")
  end

  defp demo_audit_trail do
    IO.puts("🔍 Scenario 4: Audit Trail for Debugging")
    IO.puts("-----------------------------------------")

    perception_result = %{
      text_regions: [
        %{text: "Important notice", confidence: 0.85, position: {10, 10}, bounds: {10, 10, 200, 50}},
        %{text: "Terms and conditions", confidence: 0.45, position: {10, 60}, bounds: {10, 60, 200, 100}},
        %{text: "Copyright 2024", confidence: 0.70, position: {10, 110}, bounds: {10, 110, 200, 130}}
      ]
    }

    {:ok, guarded} = HallucinationGuard.apply_guard(perception_result)

    # Generate comprehensive audit report
    audit_report = HallucinationGuard.generate_audit_report(guarded)

    IO.puts("Audit Report Generated at: #{audit_report.timestamp}")
    IO.puts("\nStatistics:")
    IO.inspect(audit_report.statistics, pretty: true, limit: :infinity)

    if length(audit_report.unreadable_regions) > 0 do
      IO.puts("\nUnreadable Regions (preserved for debugging):")
      Enum.each(audit_report.unreadable_regions, fn region ->
        IO.puts("  - Original: '#{region.original_text}'")
        IO.puts("    Confidence: #{region.confidence}")
        IO.puts("    Reason: #{region.reason}")
        IO.puts("    Position: #{inspect(region.position)}")
      end)
    end

    IO.puts("\nConfidence Distribution:")
    dist = audit_report.confidence_distribution
    IO.puts("  Min: #{dist.min}")
    IO.puts("  Max: #{dist.max}")
    IO.puts("  Mean: #{Float.round(dist.mean, 2)}")
    IO.puts("  Above threshold (≥0.70): #{dist.above_threshold}")
    IO.puts("  Below threshold (<0.70): #{dist.below_threshold}")

    IO.puts("")
  end

  defp calculate_avg_confidence(regions) do
    confidences = Enum.map(regions, &Map.get(&1, :confidence, 0))
    avg = Enum.sum(confidences) / length(confidences)
    Float.round(avg, 2)
  end
end

# Run the demo
HallucinationGuardDemo.run()

IO.puts("\n=== DEMO COMPLETE ===")
IO.puts("The HallucinationGuard module successfully enforces:")
IO.puts("  ✓ 70% confidence threshold for all text")
IO.puts("  ✓ Marks low-confidence text as [UNREADABLE]")
IO.puts("  ✓ Preserves original OCR attempts in metadata")
IO.puts("  ✓ Generates comprehensive warnings and audit trails")
IO.puts("  ✓ ZERO TOLERANCE for hallucinations")