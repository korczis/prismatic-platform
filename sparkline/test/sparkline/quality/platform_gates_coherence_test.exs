defmodule Sparkline.Quality.PlatformGatesCoherenceTest do
  @moduledoc """
  Regression tests for platform gates coherence - ensuring consistent messaging
  between platform scores, reasoning, and platform_specific_edits.
  """
  use ExUnit.Case, async: true

  alias Sparkline.Quality.CoherenceValidator

  describe "Platform Score vs Edits Coherence" do
    test "Case A: platform_score = 0.45 for 'x' => edits MUST NOT include 'Consider different platform'" do
      # This tests that scores >= 0.35 don't trigger "consider different platform" edits
      analysis_result = %{
        platform_gates: %{
          platform_analyses: %{
            "x" => %{
              total_score: 0.45,
              reasoning: "Reasonable fit for x platform - content aligns with format expectations"
            }
          },
          platform_specific_edits: %{
            "x" => [
              "Add relevant hashtags",
              "Include clear call-to-action"
              # MUST NOT include "Consider different platform - low compatibility score"
            ]
          }
        }
      }

      {:ok, validated_result} = CoherenceValidator.validate_coherence(analysis_result)
      assert validated_result == analysis_result

      # Verify edits do not contain the problematic suggestion
      x_edits = get_in(analysis_result, [:platform_gates, :platform_specific_edits, "x"]) || []

      refute Enum.any?(x_edits, fn edit ->
               String.contains?(edit, "Consider different platform - low compatibility score")
             end)
    end

    test "Case B: platform_score = 0.30 for 'linkedin' => edits MUST include 'Consider different platform'" do
      # This tests that scores < 0.35 DO trigger "consider different platform" edits
      analysis_result = %{
        platform_gates: %{
          platform_analyses: %{
            "linkedin" => %{
              total_score: 0.30,
              reasoning: "Limited fit for LinkedIn - content lacks professional depth"
            }
          },
          platform_specific_edits: %{
            "linkedin" => [
              "Add professional insights",
              "Include industry context",
              # This SHOULD be here
              "Consider different platform - low compatibility score"
            ]
          }
        }
      }

      {:ok, validated_result} = CoherenceValidator.validate_coherence(analysis_result)
      assert validated_result == analysis_result

      # Verify edits DO contain the suggestion for low scores
      linkedin_edits =
        get_in(analysis_result, [:platform_gates, :platform_specific_edits, "linkedin"]) || []

      assert Enum.any?(linkedin_edits, fn edit ->
               String.contains?(edit, "Consider different platform - low compatibility score")
             end)
    end

    test "detects contradiction when 'Reasonable fit' reasoning conflicts with 'Consider different platform' edit" do
      # This tests the new coherence validator rule
      analysis_result = %{
        platform_gates: %{
          platform_analyses: %{
            "instagram" => %{
              total_score: 0.45,
              reasoning: "Reasonable fit for instagram platform with good engagement potential"
            }
          },
          platform_specific_edits: %{
            "instagram" => [
              "Add visual elements",
              # CONTRADICTION!
              "Consider different platform - low compatibility score"
            ]
          }
        }
      }

      {:error, %{contradictions: issues}} = CoherenceValidator.validate_coherence(analysis_result)

      # Should detect platform edits threshold contradiction
      contradiction_issue =
        Enum.find(issues, &(&1.type == :platform_edits_threshold_contradiction))

      assert contradiction_issue != nil
      assert contradiction_issue.platform == "instagram"

      assert String.contains?(
               contradiction_issue.issue,
               "good fit but edits suggest switching platforms"
             )
    end

    test "no contradiction when low score reasoning aligns with 'Consider different platform' edit" do
      # This should NOT trigger the coherence validator
      analysis_result = %{
        platform_gates: %{
          platform_analyses: %{
            "tiktok" => %{
              total_score: 0.25,
              reasoning: "Poor fit for TikTok - content lacks viral hooks and trend references"
            }
          },
          platform_specific_edits: %{
            "tiktok" => [
              "Add trending hashtags",
              "Create engaging hook",
              # This is OK for low scores
              "Consider different platform - low compatibility score"
            ]
          }
        }
      }

      {:ok, validated_result} = CoherenceValidator.validate_coherence(analysis_result)
      assert validated_result == analysis_result
    end

    test "threshold consistency across all platforms" do
      # Test all major platforms with the 0.35 threshold
      platforms_and_scores = [
        # Just above threshold - should NOT suggest switching
        {"x", 0.36},
        # Just below threshold - should suggest switching
        {"instagram", 0.34},
        # Exactly at threshold - should NOT suggest switching
        {"linkedin", 0.35},
        # Well below threshold - should suggest switching
        {"threads", 0.25},
        # Well above threshold - should NOT suggest switching
        {"tiktok", 0.40}
      ]

      for {platform, score} <- platforms_and_scores do
        should_suggest_switching = score < 0.35

        analysis_result = %{
          platform_gates: %{
            platform_analyses: %{
              platform => %{
                total_score: score,
                reasoning:
                  if(should_suggest_switching,
                    do: "Limited compatibility with #{platform} format",
                    else: "Reasonable fit for #{platform} platform"
                  )
              }
            },
            platform_specific_edits: %{
              platform =>
                if(should_suggest_switching,
                  do: ["Consider different platform - low compatibility score"],
                  else: ["Optimize content formatting"]
                )
            }
          }
        }

        {:ok, validated_result} = CoherenceValidator.validate_coherence(analysis_result)
        assert validated_result == analysis_result

        edits =
          get_in(analysis_result, [:platform_gates, :platform_specific_edits, platform]) || []

        has_switch_suggestion =
          Enum.any?(edits, fn edit ->
            String.contains?(edit, "Consider different platform - low compatibility score")
          end)

        if should_suggest_switching do
          assert has_switch_suggestion,
                 "Platform #{platform} with score #{score} should suggest switching but doesn't"
        else
          refute has_switch_suggestion,
                 "Platform #{platform} with score #{score} should NOT suggest switching but does"
        end
      end
    end
  end
end
