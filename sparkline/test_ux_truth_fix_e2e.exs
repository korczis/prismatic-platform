#!/usr/bin/env elixir

Mix.install([
  {:sparkline, path: ".", env: :test},
  {:jason, "~> 1.4"},
  {:httpoison, "~> 2.0"}
])

defmodule UxTruthE2ETest do
  @moduledoc """
  E2E smoke test for UX Truth Bug fix in DecisionLayerV2.
  Tests real JSON outputs to verify canonical supremacy enforcement.
  """

  alias Sparkline.Analysis.DecisionLayerV2
  require Logger

  @test_cases [
    # Case 1: Text-only with do_not_post canonical
    %{
      name: "Text with do_not_post canonical",
      input: %{
        "analysis" => %{
          "decision" => "do_not_post",
          "confidence" => 0.45,
          "score" => 0.52
        },
        "analysis_traits" => %{
          "virality_scores" => %{
            "viral_potential" => 0.52,
            "subscores" => %{
              "emotional_contagion" => 0.48,
              "social_amplification" => 0.50,
              "content_shareability" => 0.55,
              "engagement_triggers" => 0.53
            }
          }
        },
        "platform_intelligence" => %{
          "platform" => "x",
          "optimal_platform" => "x"
        },
        "meta" => %{"confidence" => 0.45}
      },
      assertions: [
        {:why_not_low_no_posting, "why_this_is_not_low should not contain 'posting confidence'"},
        {:why_not_low_mentions_quality, "why_this_is_not_low should mention quality assessment"},
        {:posting_rec_not_recommended, "posting_recommendation should say not recommended"},
        {:canonical_supremacy, "canonical_decision should equal input"}
      ]
    },

    # Case 2: Text with revise_content canonical
    %{
      name: "Text with revise_content canonical",
      input: %{
        "analysis" => %{
          "decision" => "revise_content",
          "confidence" => 0.55,
          "score" => 0.48
        },
        "analysis_traits" => %{
          "virality_scores" => %{
            "viral_potential" => 0.48,
            "subscores" => %{
              "emotional_contagion" => 0.45,
              "social_amplification" => 0.47,
              "content_shareability" => 0.50,
              "engagement_triggers" => 0.49
            }
          }
        },
        "platform_intelligence" => %{
          "platform" => "linkedin",
          "optimal_platform" => "linkedin"
        },
        "meta" => %{"confidence" => 0.55}
      },
      assertions: [
        {:why_not_low_no_posting, "why_this_is_not_low should not contain 'posting confidence'"},
        {:why_not_low_refinement, "why_this_is_not_low should mention refinement"},
        {:posting_rec_revision, "posting_recommendation should suggest revision"},
        {:canonical_supremacy, "canonical_decision should equal input"}
      ]
    },

    # Case 3: High engagement but do_not_post (boundary case)
    %{
      name: "High engagement with do_not_post",
      input: %{
        "analysis" => %{
          "decision" => "do_not_post",
          "confidence" => 0.75,
          "score" => 0.72
        },
        "analysis_traits" => %{
          "virality_scores" => %{
            "viral_potential" => 0.72,
            "subscores" => %{
              "emotional_contagion" => 0.70,
              "social_amplification" => 0.73,
              "content_shareability" => 0.71,
              "engagement_triggers" => 0.74
            }
          }
        },
        "platform_intelligence" => %{
          "platform" => "instagram",
          "optimal_platform" => "instagram"
        },
        "meta" => %{"confidence" => 0.75}
      },
      assertions: [
        {:why_not_low_no_posting, "why_this_is_not_low should not contain 'posting confidence'"},
        {:why_not_low_however, "why_this_is_not_low should acknowledge but block"},
        {:posting_rec_not_recommended,
         "posting_recommendation should block despite high engagement"},
        {:canonical_supremacy, "canonical_decision should equal input"}
      ]
    },

    # Case 4: Post canonical (control case)
    %{
      name: "Normal post canonical",
      input: %{
        "analysis" => %{
          "decision" => "post",
          "confidence" => 0.68,
          "score" => 0.65
        },
        "analysis_traits" => %{
          "virality_scores" => %{
            "viral_potential" => 0.65,
            "subscores" => %{
              "emotional_contagion" => 0.63,
              "social_amplification" => 0.66,
              "content_shareability" => 0.64,
              "engagement_triggers" => 0.67
            }
          }
        },
        "platform_intelligence" => %{
          "platform" => "x",
          "optimal_platform" => "x"
        },
        "meta" => %{"confidence" => 0.68}
      },
      assertions: [
        {:why_not_low_engagement_ready, "why_this_is_not_low can mention engagement readiness"},
        {:posting_rec_positive, "posting_recommendation should be positive"},
        {:canonical_supremacy, "canonical_decision should equal input"}
      ]
    },

    # Case 5: Weak signal with revise_content
    %{
      name: "Weak signal with revise_content",
      input: %{
        "analysis" => %{
          "decision" => "revise_content",
          "confidence" => 0.32,
          "score" => 0.35
        },
        "analysis_traits" => %{
          "virality_scores" => %{
            "viral_potential" => 0.35,
            "subscores" => %{
              "emotional_contagion" => 0.30,
              "social_amplification" => 0.33,
              "content_shareability" => 0.38,
              "engagement_triggers" => 0.36
            }
          }
        },
        "platform_intelligence" => %{
          "platform" => "tiktok",
          "optimal_platform" => "instagram"
        },
        "meta" => %{"confidence" => 0.32}
      },
      assertions: [
        {:why_not_low_no_posting, "why_this_is_not_low should not contain 'posting confidence'"},
        {:posting_rec_revision, "posting_recommendation should suggest revision"},
        {:canonical_supremacy, "canonical_decision should equal input"}
      ]
    }
  ]

  @forbidden_phrases [
    "posting confidence",
    "safe to post",
    "recommend posting",
    "post now",
    "go ahead",
    "confidence to post",
    "Post with confidence"
  ]

  def run() do
    IO.puts("\n🚀 E2E UX Truth Bug Fix Verification\n")
    IO.puts("=" <> String.duplicate("=", 79))

    results =
      Enum.map(@test_cases, fn test_case ->
        IO.puts("\n📋 Test Case: #{test_case.name}")
        IO.puts("-" <> String.duplicate("-", 79))

        # Process through DecisionLayerV2
        result = DecisionLayerV2.interpret(test_case.input)

        # Extract key fields
        why_not_low = result["interpretation"]["why_this_is_not_low"]
        posting_rec = result["engagement_confidence"]["posting_recommendation"]
        canonical = result["engagement_confidence"]["canonical_decision"]
        authority = result["engagement_confidence"]["authority"]

        IO.puts("\n📊 Results:")
        IO.puts("  Canonical Decision: #{canonical}")
        IO.puts("  Authority: #{authority}")
        IO.puts("  Why Not Low: #{String.slice(why_not_low, 0, 100)}...")
        IO.puts("  Posting Rec: #{posting_rec}")

        # Run assertions
        IO.puts("\n✅ Assertions:")

        assertion_results =
          Enum.map(test_case.assertions, fn {key, description} ->
            passed = run_assertion(key, result, test_case.input)
            status = if passed, do: "✓", else: "✗"
            IO.puts("  [#{status}] #{description}")
            {key, passed}
          end)

        # Check for forbidden phrases
        IO.puts("\n🔍 Forbidden Phrase Check:")
        forbidden_found = check_forbidden_phrases(why_not_low, posting_rec)

        all_passed =
          Enum.all?(assertion_results, fn {_, passed} -> passed end) && !forbidden_found

        %{
          name: test_case.name,
          passed: all_passed,
          assertions: assertion_results,
          forbidden_found: forbidden_found,
          output: result
        }
      end)

    # Summary
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("\n📈 SUMMARY")
    IO.puts("-" <> String.duplicate("-", 79))

    total = length(results)
    passed = Enum.count(results, & &1.passed)
    failed = total - passed

    IO.puts("  Total Test Cases: #{total}")
    IO.puts("  ✅ Passed: #{passed}")
    IO.puts("  ❌ Failed: #{failed}")

    if failed == 0 do
      IO.puts("\n🎉 SUCCESS: All UX Truth invariants enforced!")
    else
      IO.puts("\n⚠️  FAILURE: #{failed} test case(s) failed")
      IO.puts("\nFailed cases:")

      Enum.each(results, fn result ->
        if !result.passed do
          IO.puts("  - #{result.name}")
        end
      end)
    end

    # Save output for audit
    save_test_output(results)

    IO.puts("\n💾 Test outputs saved to: test_ux_truth_fix_outputs.json")
    IO.puts("\n" <> String.duplicate("=", 80))

    # Return exit code
    if failed == 0, do: 0, else: 1
  end

  defp run_assertion(:why_not_low_no_posting, result, _input) do
    why_not_low = result["interpretation"]["why_this_is_not_low"]
    !String.contains?(String.downcase(why_not_low), "posting confidence")
  end

  defp run_assertion(:why_not_low_mentions_quality, result, _input) do
    why_not_low = result["interpretation"]["why_this_is_not_low"]

    String.contains?(why_not_low, "quality assessment") ||
      String.contains?(why_not_low, "However")
  end

  defp run_assertion(:why_not_low_refinement, result, _input) do
    why_not_low = result["interpretation"]["why_this_is_not_low"]
    String.contains?(why_not_low, "refinement") || String.contains?(why_not_low, "strengthen")
  end

  defp run_assertion(:why_not_low_however, result, _input) do
    why_not_low = result["interpretation"]["why_this_is_not_low"]

    String.contains?(why_not_low, "However") ||
      String.contains?(why_not_low, "quality assessment prevents")
  end

  defp run_assertion(:why_not_low_engagement_ready, result, _input) do
    why_not_low = result["interpretation"]["why_this_is_not_low"]

    String.contains?(why_not_low, "engagement readiness") ||
      String.contains?(why_not_low, "factors indicate")
  end

  defp run_assertion(:posting_rec_not_recommended, result, _input) do
    posting_rec = result["engagement_confidence"]["posting_recommendation"]

    String.contains?(posting_rec, "Not recommended") ||
      String.contains?(posting_rec, "does not meet")
  end

  defp run_assertion(:posting_rec_revision, result, _input) do
    posting_rec = result["engagement_confidence"]["posting_recommendation"]

    String.contains?(String.downcase(posting_rec), "revis") ||
      String.contains?(posting_rec, "Consider")
  end

  defp run_assertion(:posting_rec_positive, result, _input) do
    posting_rec = result["engagement_confidence"]["posting_recommendation"]

    String.contains?(posting_rec, "Strong engagement") ||
      String.contains?(posting_rec, "Baseline engagement")
  end

  defp run_assertion(:canonical_supremacy, result, input) do
    result["engagement_confidence"]["canonical_decision"] == input["analysis"]["decision"]
  end

  defp run_assertion(_, _, _), do: false

  defp check_forbidden_phrases(why_not_low, posting_rec) do
    combined = String.downcase(why_not_low <> " " <> posting_rec)

    found =
      Enum.filter(@forbidden_phrases, fn phrase ->
        String.contains?(combined, String.downcase(phrase))
      end)

    if Enum.empty?(found) do
      IO.puts("  ✓ No forbidden phrases found")
      false
    else
      IO.puts("  ✗ Found forbidden phrases: #{Enum.join(found, ", ")}")
      true
    end
  end

  defp save_test_output(results) do
    output = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      test_results:
        Enum.map(results, fn r ->
          %{
            name: r.name,
            passed: r.passed,
            assertions: Map.new(r.assertions),
            forbidden_found: r.forbidden_found,
            output: %{
              why_this_is_not_low: r.output["interpretation"]["why_this_is_not_low"],
              posting_recommendation: r.output["engagement_confidence"]["posting_recommendation"],
              canonical_decision: r.output["engagement_confidence"]["canonical_decision"],
              authority: r.output["engagement_confidence"]["authority"],
              engagement_decision: r.output["engagement_confidence"]["decision"]
            }
          }
        end)
    }

    File.write!("test_ux_truth_fix_outputs.json", Jason.encode!(output, pretty: true))
  end
end

# Run the test
exit_code = UxTruthE2ETest.run()
System.halt(exit_code)
