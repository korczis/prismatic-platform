defmodule Sparkline.Quality.CoherenceValidatorTest do
  use ExUnit.Case, async: true

  alias Sparkline.Quality.CoherenceValidator
  alias Sparkline.Analysis.{Analysis, Analyzer}

  describe "Coherence Validation" do
    test "detects platform score/reasoning contradictions" do
      # Create contradictory analysis result
      analysis_result = %{
        platform_gates: %{
          platform_analyses: %{
            "instagram" => %{
              # High score
              total_score: 0.85,
              # Negative reasoning
              reasoning: "Poor fit for Instagram due to lack of visual elements"
            }
          }
        }
      }

      {:error, %{contradictions: issues}} = CoherenceValidator.validate_coherence(analysis_result)

      # Should detect score/reasoning mismatch
      assert Enum.any?(issues, fn issue ->
               issue.type == :score_reasoning_mismatch and
                 issue.platform == "instagram" and
                 String.contains?(issue.issue, "High score") and
                 String.contains?(issue.issue, "negative language")
             end)
    end

    test "detects unjustified limitations" do
      analysis_result = %{
        decision_brief: %{
          limitations: [
            # No threshold mentioned
            "Content is too brief",
            # Has threshold - OK
            "Platform score below 0.35 indicates poor fit"
          ]
        }
      }

      {:error, %{contradictions: issues}} = CoherenceValidator.validate_coherence(analysis_result)

      # Should detect unjustified limitation
      unjustified_issues = Enum.filter(issues, &(&1.type == :unjustified_limitation))
      assert length(unjustified_issues) == 1
      assert hd(unjustified_issues).limitation == "Content is too brief"
    end

    test "detects emoji signal misalignment" do
      analysis_result = %{
        emoji_signal: %{
          # No emojis detected
          emojis: []
        },
        platform_gates: %{
          platform_analyses: %{
            "instagram" => %{
              # Claims emojis present
              reasoning: "Emojis enhance engagement and create an excellent fit for Instagram"
            }
          }
        }
      }

      {:error, %{contradictions: issues}} = CoherenceValidator.validate_coherence(analysis_result)

      # Should detect emoji mismatch
      emoji_issues = Enum.filter(issues, &(&1.type == :emoji_signal_mismatch))
      assert length(emoji_issues) == 1
      assert hd(emoji_issues).actual_count == 0
      assert String.contains?(hd(emoji_issues).issue, "no emojis detected")
    end

    test "detects confidence band mismatches" do
      analysis_result = %{
        # High confidence
        confidence_score: 0.85,
        decision_brief: %{
          summary: "Analysis completed with low confidence due to insufficient data"
        }
      }

      {:error, %{contradictions: issues}} = CoherenceValidator.validate_coherence(analysis_result)

      # Should detect confidence band mismatch
      confidence_issues = Enum.filter(issues, &(&1.type == :confidence_band_mismatch))
      assert length(confidence_issues) == 1
      assert hd(confidence_issues).numeric_confidence == 0.85
      assert hd(confidence_issues).expected_band == :high
    end

    test "detects platform optimization contradictions" do
      analysis_result = %{
        platform_gates: %{
          platform_analyses: %{
            "linkedin" => %{
              reasoning: "Content is perfectly optimized for LinkedIn professional audience"
            }
          }
        },
        decision_brief: %{
          limitations: [
            "Poor fit for linkedin - content lacks professional depth"
          ]
        }
      }

      {:error, %{contradictions: issues}} = CoherenceValidator.validate_coherence(analysis_result)

      # Should detect optimization contradiction
      optimization_issues = Enum.filter(issues, &(&1.type == :optimization_contradiction))
      assert length(optimization_issues) == 1
      assert hd(optimization_issues).platform == "linkedin"
      assert String.contains?(hd(optimization_issues).issue, "both optimized and poor fit")
    end

    test "passes coherent analysis without contradictions" do
      analysis_result = %{
        confidence_score: 0.75,
        platform_gates: %{
          platform_analyses: %{
            "instagram" => %{
              total_score: 0.78,
              reasoning: "Good fit for Instagram with engaging visual elements"
            },
            "linkedin" => %{
              total_score: 0.45,
              reasoning: "Moderate fit for LinkedIn, could benefit from more professional tone"
            }
          }
        },
        decision_brief: %{
          summary: "Analysis completed with good confidence",
          limitations: [
            "Content length below 60 words may reduce LinkedIn engagement"
          ]
        },
        emoji_signal: %{
          emojis: ["✨", "🎯"]
        }
      }

      {:ok, validated_result} = CoherenceValidator.validate_coherence(analysis_result)
      assert validated_result == analysis_result
    end

    test "CRITICAL: fails on contradictory language in real analysis" do
      # Test that runs actual analysis and validates coherence
      analysis = %Analysis{
        workspace_id: "test",
        input_content: "Amazing launch! 🚀",
        input_type: "text",
        analysis_type: "core",
        input_metadata: %{"platform" => "instagram"}
      }

      # Run actual analysis
      {:ok, result} = Analyzer.analyze(analysis)

      # Validate coherence
      case CoherenceValidator.validate_coherence(result) do
        {:ok, _} ->
          # Analysis is coherent - good!
          assert true

        {:error, %{contradictions: issues}} ->
          # Debug: Show what limitations are being produced
          decision_brief = get_in(result, [:decision_brief]) || %{}
          limitations = decision_brief[:limitations] || []

          IO.inspect(limitations, label: "DEBUG - Actual limitations found")

          # Analysis has contradictions - this should fail the test
          formatted_issues =
            Enum.map(issues, fn issue ->
              case issue.type do
                :unjustified_limitation -> "#{issue.type}: #{issue.limitation}"
                _ -> "#{issue.type}: #{issue.issue}"
              end
            end)

          flunk("""
          COHERENCE FAILURE: Analysis contains contradictory language:

          #{Enum.join(formatted_issues, "\n")}

          This indicates the analysis engine is producing inconsistent outputs
          that could confuse users. All contradictions must be resolved.
          """)
      end
    end

    test "validates coherence for multiple platforms simultaneously" do
      analysis_result = %{
        confidence_score: 0.65,
        platform_gates: %{
          platform_analyses: %{
            "instagram" => %{
              total_score: 0.82,
              reasoning: "Excellent fit with strong visual appeal"
            },
            "x" => %{
              total_score: 0.45,
              reasoning: "Moderate fit, could be more concise"
            },
            "linkedin" => %{
              # Low score
              total_score: 0.25,
              # Appropriately negative
              reasoning: "Poor professional fit, too casual for business audience"
            }
          }
        },
        decision_brief: %{
          limitations: [
            "Platform score for linkedin below 0.35 indicates poor fit"
          ]
        }
      }

      {:ok, validated_result} = CoherenceValidator.validate_coherence(analysis_result)
      assert validated_result == analysis_result
    end

    test "edge case: empty analysis result" do
      analysis_result = %{}

      {:ok, validated_result} = CoherenceValidator.validate_coherence(analysis_result)
      assert validated_result == analysis_result
    end

    test "edge case: missing nested fields" do
      analysis_result = %{
        platform_gates: %{},
        decision_brief: %{},
        emoji_signal: nil
      }

      {:ok, validated_result} = CoherenceValidator.validate_coherence(analysis_result)
      assert validated_result == analysis_result
    end

    test "detects platform edits threshold contradiction (RULE 6)" do
      analysis_result = %{
        platform_gates: %{
          platform_analyses: %{
            "x" => %{
              total_score: 0.45,
              reasoning: "Reasonable fit for x platform with good engagement potential"
            }
          },
          platform_specific_edits: %{
            "x" => [
              "Add hashtags",
              # CONTRADICTION!
              "Consider different platform - low compatibility score"
            ]
          }
        }
      }

      {:error, %{contradictions: issues}} = CoherenceValidator.validate_coherence(analysis_result)

      # Should detect platform edits threshold contradiction
      platform_contradiction =
        Enum.find(issues, &(&1.type == :platform_edits_threshold_contradiction))

      assert platform_contradiction != nil
      assert platform_contradiction.platform == "x"

      assert String.contains?(
               platform_contradiction.issue,
               "good fit but edits suggest switching platforms"
             )
    end

    test "detects algorithmic lens coherence violations (RULE 7)" do
      # Test RULE 7A: Lens must not override "Do not post" verdicts
      do_not_post_result = %{
        decision_brief: %{
          verdict: "Do not post"
        },
        algorithmic_lens: %{
          platform_lens: %{
            # Violation - says low risk when verdict is "do not post"
            "instagram" => %{risk: :low},
            # OK - high risk aligns with do not post
            "linkedin" => %{risk: :high}
          }
        }
      }

      {:error, %{contradictions: issues_7a}} =
        CoherenceValidator.validate_coherence(do_not_post_result)

      rule_7a_violation =
        Enum.find(issues_7a, fn issue ->
          issue.type == :algorithmic_lens_coherence and issue.rule == "7A"
        end)

      assert rule_7a_violation != nil
      assert rule_7a_violation.platform == "instagram"

      assert String.contains?(
               rule_7a_violation.issue,
               "suggests posting when epistemic says don't post"
             )

      # Test RULE 7B: High divergence must have explicit disclaimer
      high_divergence_result = %{
        algorithmic_lens: %{
          divergence_band: :high,
          # Missing required warning language
          disclaimer: "Results may vary"
        }
      }

      {:error, %{contradictions: issues_7b}} =
        CoherenceValidator.validate_coherence(high_divergence_result)

      rule_7b_violation =
        Enum.find(issues_7b, fn issue ->
          issue.type == :algorithmic_lens_coherence and issue.rule == "7B"
        end)

      assert rule_7b_violation != nil
      assert String.contains?(rule_7b_violation.issue, "High divergence lacks explicit warning")

      # Test RULE 7C: Algorithm factors must be explainable
      bad_factors_result = %{
        algorithmic_lens: %{
          algorithm_factors: [
            %{
              # Missing type
              type: "",
              # Too generic
              reason: "engagement",
              # Out of range
              strength: 1.5
            },
            %{
              type: "timing",
              reason: "Optimal posting time based on historical engagement patterns",
              # Valid factor
              strength: 0.75
            }
          ]
        }
      }

      {:error, %{contradictions: issues_7c}} =
        CoherenceValidator.validate_coherence(bad_factors_result)

      rule_7c_violations =
        Enum.filter(issues_7c, fn issue ->
          issue.type == :algorithmic_lens_coherence and issue.rule == "7C"
        end)

      # Only the bad factor should trigger
      assert length(rule_7c_violations) == 1
      assert String.contains?(hd(rule_7c_violations).issue, "not properly explainable")

      # Test RULE 7D: Epistemic conflicts must reference thresholds
      no_threshold_result = %{
        algorithmic_lens: %{
          epistemic_conflicts: [
            # No specific threshold
            "Confidence is too low",
            # Valid - has numbers
            "Confidence 0.45 < 0.6 threshold required"
          ]
        }
      }

      {:error, %{contradictions: issues_7d}} =
        CoherenceValidator.validate_coherence(no_threshold_result)

      rule_7d_violations =
        Enum.filter(issues_7d, fn issue ->
          issue.type == :algorithmic_lens_coherence and issue.rule == "7D"
        end)

      assert length(rule_7d_violations) == 1
      assert String.contains?(hd(rule_7d_violations).issue, "lacks specific threshold reference")

      # Test RULE 7E: Reach scores must align with platform gates
      misaligned_reach_result = %{
        platform_gates: %{
          platform_analyses: %{
            "twitter" => %{
              # Low platform score
              total_score: 0.25
            }
          }
        },
        algorithmic_lens: %{
          platform_lens: %{
            "twitter" => %{
              # High reach score - contradictory
              reach_score: 0.85
            }
          }
        }
      }

      {:error, %{contradictions: issues_7e}} =
        CoherenceValidator.validate_coherence(misaligned_reach_result)

      rule_7e_violation =
        Enum.find(issues_7e, fn issue ->
          issue.type == :algorithmic_lens_coherence and issue.rule == "7E"
        end)

      assert rule_7e_violation != nil
      assert rule_7e_violation.platform == "twitter"

      assert String.contains?(
               rule_7e_violation.issue,
               "Reach score contradicts low platform compatibility"
             )

      # Test valid algorithmic lens (no violations)
      valid_result = %{
        decision_brief: %{
          verdict: "Post with confidence"
        },
        platform_gates: %{
          platform_analyses: %{
            "instagram" => %{
              total_score: 0.75
            }
          }
        },
        algorithmic_lens: %{
          divergence_band: :high,
          disclaimer: "There is significant disagreement in the analysis. Proceed with caution.",
          platform_lens: %{
            "instagram" => %{
              risk: :low,
              reach_score: 0.65
            }
          },
          algorithm_factors: [
            %{
              type: "engagement",
              reason:
                "Historical data shows 3x higher engagement for similar content on weekday mornings",
              strength: 0.8
            }
          ],
          epistemic_conflicts: [
            "Confidence 0.55 falls below 0.7 threshold for high certainty"
          ]
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(valid_result)
    end
  end
end
