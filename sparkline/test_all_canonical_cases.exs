#!/usr/bin/env elixir

Code.append_path("_build/dev/lib/sparkline/ebin")

defmodule TestAllCanonicalCases do
  def run do
    IO.puts("\n🔍 Testing All Canonical Decision Cases\n")
    IO.puts(String.duplicate("=", 80))

    test_cases = [
      {"do_not_post with high engagement", "do_not_post", 0.75, 0.72},
      {"revise_content with moderate engagement", "revise_content", 0.55, 0.48},
      {"post with good engagement", "post", 0.68, 0.65},
      {"do_not_post with low engagement", "do_not_post", 0.25, 0.30},
      {"revise_content with baseline", "revise_content", 0.50, 0.50}
    ]

    results =
      Enum.map(test_cases, fn {name, canonical, confidence, viral} ->
        IO.puts("\n📋 Test: #{name}")
        IO.puts("-" <> String.duplicate("-", 79))

        input = build_input(canonical, confidence, viral)
        result = Sparkline.Analysis.DecisionLayerV2.interpret(input)

        why_not_low = result["interpretation"]["why_this_is_not_low"]
        posting_rec = result["engagement_confidence"]["posting_recommendation"]

        IO.puts("Canonical: #{canonical}")
        IO.puts("Viral: #{Float.round(viral, 2)} | Confidence: #{Float.round(confidence, 2)}")
        IO.puts("\nwhy_this_is_not_low:")
        IO.puts("  #{why_not_low}")
        IO.puts("\nposting_recommendation:")
        IO.puts("  #{posting_rec}")

        # Check for forbidden phrases
        forbidden_found = check_forbidden_phrases(why_not_low, posting_rec)

        # Check canonical-specific requirements
        canonical_correct = check_canonical_requirements(canonical, why_not_low, posting_rec)

        passed = !forbidden_found && canonical_correct

        if passed do
          IO.puts("\n✅ PASSED")
        else
          IO.puts("\n❌ FAILED")
        end

        {name, passed}
      end)

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("\n📊 SUMMARY")

    total = length(results)
    passed = Enum.count(results, fn {_, p} -> p end)
    failed = total - passed

    IO.puts("  Total: #{total} | Passed: #{passed} | Failed: #{failed}")

    if failed == 0 do
      IO.puts("\n🎉 ALL TESTS PASSED! UX Truth bug is completely fixed.")
    else
      IO.puts("\n⚠️ #{failed} test(s) failed. Issues remain.")

      Enum.each(results, fn {name, passed} ->
        if !passed, do: IO.puts("  - Failed: #{name}")
      end)
    end
  end

  defp build_input(canonical, confidence, viral) do
    %{
      "analysis" => %{
        "decision" => canonical,
        "confidence" => confidence,
        "score" => viral
      },
      "analysis_traits" => %{
        "virality_scores" => %{
          "viral_potential" => viral,
          "subscores" => %{
            "emotional_contagion" => viral * 0.9,
            "social_amplification" => viral * 0.95,
            "content_shareability" => viral * 1.05,
            "engagement_triggers" => viral * 1.02
          }
        }
      },
      "platform_intelligence" => %{"platform" => "x", "optimal_platform" => "x"},
      "meta" => %{"confidence" => confidence}
    }
  end

  defp check_forbidden_phrases(why_not_low, posting_rec) do
    forbidden = [
      "posting confidence",
      "safe to post",
      "post with confidence",
      "recommend posting",
      "confidence to post"
    ]

    combined = String.downcase(why_not_low <> " " <> posting_rec)

    found =
      Enum.filter(forbidden, fn phrase ->
        String.contains?(combined, phrase)
      end)

    if Enum.empty?(found) do
      IO.puts("  ✓ No forbidden phrases")
      false
    else
      IO.puts("  ✗ Found: #{Enum.join(found, ", ")}")
      true
    end
  end

  defp check_canonical_requirements(canonical, why_not_low, posting_rec) do
    case canonical do
      "do_not_post" ->
        has_block =
          String.contains?(why_not_low, "quality assessment prevents") ||
            String.contains?(why_not_low, "However")

        not_rec =
          String.contains?(posting_rec, "Not recommended") ||
            String.contains?(posting_rec, "does not meet")

        if has_block && not_rec do
          IO.puts("  ✓ Properly blocks posting")
          true
        else
          IO.puts("  ✗ Should block posting more clearly")
          false
        end

      "revise_content" ->
        has_revision =
          String.contains?(why_not_low, "refinement") ||
            String.contains?(why_not_low, "strengthen") ||
            String.contains?(why_not_low, "could")

        rec_revision =
          String.contains?(String.downcase(posting_rec), "revis") ||
            String.contains?(posting_rec, "Consider")

        if has_revision || rec_revision do
          IO.puts("  ✓ Suggests revision appropriately")
          true
        else
          IO.puts("  ✗ Should suggest revision")
          false
        end

      "post" ->
        has_positive =
          String.contains?(why_not_low, "engagement readiness") ||
            String.contains?(why_not_low, "factors indicate") ||
            String.contains?(why_not_low, "measurable engagement")

        if has_positive do
          IO.puts("  ✓ Positive framing for post")
          true
        else
          IO.puts("  ✗ Should be more positive for post")
          false
        end

      _ ->
        IO.puts("  ? Unknown canonical")
        true
    end
  end
end

TestAllCanonicalCases.run()
