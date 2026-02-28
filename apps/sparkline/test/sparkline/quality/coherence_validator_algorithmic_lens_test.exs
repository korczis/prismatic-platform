defmodule Sparkline.Quality.CoherenceValidatorAlgorithmicLensTest do
  @moduledoc """
  Coherence validation test suite for Platform Algorithm Lens RULE 7.

  Tests all sub-rules (7A-7E) to ensure algorithmic lens maintains
  coherence with epistemic verdicts, provides appropriate warnings,
  and includes threshold-based explanations.
  """
  use ExUnit.Case, async: true

  alias Sparkline.Quality.CoherenceValidator

  describe "RULE 7A: Lens Must Not Override 'Do Not Post' Verdicts" do
    test "fails when 'Do not post' verdict has low risk recommendation" do
      analysis = %{
        verdict: "Do not post",
        platform_algorithm_lens: %{
          platform_lens: %{
            "linkedin" => %{
              # VIOLATION: Low risk with "Do not post"
              risk: :low,
              reach_score: 0.2
            }
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7A") and
                 String.contains?(error, "Do not post") and
                 String.contains?(error, "low risk")
             end)
    end

    test "passes when 'Do not post' verdict has high risk recommendation" do
      analysis = %{
        verdict: "Do not post",
        platform_algorithm_lens: %{
          platform_lens: %{
            "linkedin" => %{
              # CORRECT: High risk aligns with "Do not post"
              risk: :high,
              reach_score: 0.2
            }
          }
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end

    test "passes with other verdicts regardless of risk level" do
      verdicts = ["Post with confidence", "Post with caution", "Review recommended"]

      Enum.each(verdicts, fn verdict ->
        analysis = %{
          verdict: verdict,
          platform_algorithm_lens: %{
            platform_lens: %{
              "x" => %{
                # Any risk level is fine for non-"Do not post"
                risk: :low,
                reach_score: 0.8
              }
            }
          }
        }

        assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
      end)
    end

    test "fails when any platform has low risk with 'Do not post'" do
      analysis = %{
        verdict: "Do not post",
        platform_algorithm_lens: %{
          platform_lens: %{
            # OK
            "linkedin" => %{risk: :high, reach_score: 0.2},
            # VIOLATION
            "x" => %{risk: :low, reach_score: 0.3},
            # OK
            "instagram" => %{risk: :high, reach_score: 0.1}
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7A") and
                 String.contains?(error, "x")
             end)
    end
  end

  describe "RULE 7B: High Divergence Must Have Explicit Disclaimer" do
    test "fails when high divergence band lacks warning" do
      analysis = %{
        platform_algorithm_lens: %{
          summary: %{
            divergence_band: :high,
            # Too generic
            disclaimer: "Content appears balanced for platform distribution."
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7B") and
                 String.contains?(error, "divergence")
             end)
    end

    test "passes when high divergence has explicit warning" do
      analysis = %{
        platform_algorithm_lens: %{
          summary: %{
            divergence_band: :high,
            disclaimer:
              "High divergence detected between algorithmic reach and epistemic confidence. Critical review recommended."
          }
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end

    test "passes for low/medium divergence regardless of disclaimer" do
      [:low, :medium]
      |> Enum.each(fn band ->
        analysis = %{
          platform_algorithm_lens: %{
            summary: %{
              divergence_band: band,
              disclaimer: "Any disclaimer text"
            }
          }
        }

        assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
      end)
    end

    test "fails when disclaimer is missing entirely with high divergence" do
      analysis = %{
        platform_algorithm_lens: %{
          summary: %{
            divergence_band: :high
            # No disclaimer field at all
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7B")
             end)
    end
  end

  describe "RULE 7C: Algorithm Factors Must Be Explainable" do
    test "fails with empty factor type" do
      analysis = %{
        platform_algorithm_lens: %{
          platform_lens: %{
            "linkedin" => %{
              algorithm_factors: [
                %{
                  # VIOLATION: Empty type
                  type: "",
                  reason: "Some reason",
                  strength: 0.7
                }
              ]
            }
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7C") and
                 String.contains?(error, "type")
             end)
    end

    test "fails with generic 'engagement' without detail" do
      analysis = %{
        platform_algorithm_lens: %{
          platform_lens: %{
            "x" => %{
              algorithm_factors: [
                %{
                  # Too generic
                  type: "engagement",
                  # VIOLATION: No detail
                  reason: "engagement",
                  strength: 0.5
                }
              ]
            }
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7C") and
                 String.contains?(error, "generic")
             end)
    end

    test "fails with strength outside 0.0-1.0 range" do
      analysis = %{
        platform_algorithm_lens: %{
          platform_lens: %{
            "instagram" => %{
              algorithm_factors: [
                %{
                  type: "hashtag_strategy",
                  reason: "Good hashtag usage",
                  # VIOLATION: > 1.0
                  strength: 1.5
                }
              ]
            }
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7C") and
                 String.contains?(error, "strength") and
                 String.contains?(error, "1.5")
             end)
    end

    test "passes with detailed, valid factors" do
      analysis = %{
        platform_algorithm_lens: %{
          platform_lens: %{
            "linkedin" => %{
              algorithm_factors: [
                %{
                  type: "length_optimal",
                  reason: "Word count in optimal range 120-350",
                  strength: 0.8
                },
                %{
                  type: "list_structure",
                  reason: "Contains list formatting LinkedIn favors",
                  strength: 0.7
                }
              ]
            }
          }
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end

    test "fails with negative strength value" do
      analysis = %{
        platform_algorithm_lens: %{
          platform_lens: %{
            "tiktok" => %{
              algorithm_factors: [
                %{
                  type: "scroll_stopper",
                  reason: "Strong hook",
                  # VIOLATION: < 0.0
                  strength: -0.2
                }
              ]
            }
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7C") and
                 String.contains?(error, "-0.2")
             end)
    end
  end

  describe "RULE 7D: Epistemic Conflicts Must Reference Thresholds" do
    test "fails without numeric threshold references" do
      analysis = %{
        platform_algorithm_lens: %{
          platform_lens: %{
            "linkedin" => %{
              epistemic_conflicts: [
                %{
                  conflict: "confidence_mismatch",
                  # VIOLATION: Not numeric
                  threshold: "high",
                  # VIOLATION: Not numeric
                  current: "low"
                }
              ]
            }
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7D") and
                 String.contains?(error, "numeric")
             end)
    end

    test "passes with proper threshold references" do
      analysis = %{
        platform_algorithm_lens: %{
          platform_lens: %{
            "x" => %{
              epistemic_conflicts: [
                %{
                  conflict: "insufficient_evidence",
                  # Numeric threshold
                  threshold: "0.30",
                  # Numeric current value
                  current: "0.15"
                }
              ]
            }
          }
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end

    test "passes with mixed format threshold references" do
      analysis = %{
        platform_algorithm_lens: %{
          platform_lens: %{
            "instagram" => %{
              epistemic_conflicts: [
                %{
                  conflict: "viral_risk",
                  # Contains number
                  threshold: "confidence > 0.5 for high reach",
                  # Contains number
                  current: "confidence: 0.35"
                }
              ]
            }
          }
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end

    test "fails with missing threshold field" do
      analysis = %{
        platform_algorithm_lens: %{
          platform_lens: %{
            "threads" => %{
              epistemic_conflicts: [
                %{
                  conflict: "evidence_gap",
                  # Missing threshold field
                  current: "0.2"
                }
              ]
            }
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7D")
             end)
    end
  end

  describe "RULE 7E: Reach Scores Must Align with Platform Gates" do
    test "fails when poor platform has high reach score" do
      analysis = %{
        platform_gates: %{
          platform_scores: %{
            # Poor platform (< 0.35)
            "linkedin" => 0.25
          }
        },
        platform_algorithm_lens: %{
          platform_lens: %{
            "linkedin" => %{
              # VIOLATION: High reach for poor platform
              reach_score: 0.8
            }
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7E") and
                 String.contains?(error, "0.25") and
                 String.contains?(error, "0.8")
             end)
    end

    test "passes when poor platform has low reach score" do
      analysis = %{
        platform_gates: %{
          platform_scores: %{
            # Poor platform
            "x" => 0.20
          }
        },
        platform_algorithm_lens: %{
          platform_lens: %{
            "x" => %{
              # OK: Low reach for poor platform
              reach_score: 0.3
            }
          }
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end

    test "passes when good platform has any reach score" do
      analysis = %{
        platform_gates: %{
          platform_scores: %{
            # Good platform
            "instagram" => 0.75
          }
        },
        platform_algorithm_lens: %{
          platform_lens: %{
            "instagram" => %{
              # Any score is OK for good platform
              reach_score: 0.9
            }
          }
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end

    test "boundary test at exactly 0.35 threshold" do
      analysis = %{
        platform_gates: %{
          platform_scores: %{
            # Exactly at threshold
            "tiktok" => 0.35
          }
        },
        platform_algorithm_lens: %{
          platform_lens: %{
            "tiktok" => %{
              # Should be OK (>= 0.35)
              reach_score: 0.8
            }
          }
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end

    test "boundary test at exactly 0.7 reach threshold" do
      analysis = %{
        platform_gates: %{
          platform_scores: %{
            # Poor platform
            "threads" => 0.30
          }
        },
        platform_algorithm_lens: %{
          platform_lens: %{
            "threads" => %{
              # Exactly at high reach threshold
              reach_score: 0.7
            }
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7E")
             end)
    end

    test "passes when reach is just below 0.7 for poor platform" do
      analysis = %{
        platform_gates: %{
          platform_scores: %{
            # Poor platform
            "linkedin" => 0.30
          }
        },
        platform_algorithm_lens: %{
          platform_lens: %{
            "linkedin" => %{
              # Just below threshold
              reach_score: 0.69
            }
          }
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end
  end

  describe "Combined Rule Violations" do
    test "reports multiple rule violations" do
      analysis = %{
        verdict: "Do not post",
        platform_gates: %{
          platform_scores: %{
            "linkedin" => 0.25
          }
        },
        platform_algorithm_lens: %{
          summary: %{
            divergence_band: :high,
            # Missing "divergence" keyword
            disclaimer: "Simple disclaimer"
          },
          platform_lens: %{
            "linkedin" => %{
              # RULE 7A violation
              risk: :low,
              # RULE 7E violation
              reach_score: 0.8,
              algorithm_factors: [
                %{
                  type: "engagement",
                  # RULE 7C violation
                  reason: "engagement",
                  strength: 0.5
                }
              ],
              epistemic_conflicts: [
                %{
                  conflict: "test",
                  # RULE 7D violation
                  threshold: "high",
                  current: "low"
                }
              ]
            }
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      # Should have violations for multiple rules
      assert length(errors) >= 4

      # Check that different rules are violated
      rules = ["RULE 7A", "RULE 7B", "RULE 7C", "RULE 7D", "RULE 7E"]

      violated_rules =
        rules
        |> Enum.filter(fn rule ->
          Enum.any?(errors, &String.contains?(&1, rule))
        end)

      assert length(violated_rules) >= 4
    end
  end

  describe "Edge Cases" do
    test "handles missing platform_algorithm_lens gracefully" do
      analysis = %{
        verdict: "Post with confidence"
        # No platform_algorithm_lens
      }

      # Should pass - lens is optional
      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end

    test "handles empty platform_lens map" do
      analysis = %{
        platform_algorithm_lens: %{
          summary: %{
            divergence_band: :low,
            disclaimer: "Test"
          },
          # Empty
          platform_lens: %{}
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end

    test "handles missing optional fields" do
      analysis = %{
        platform_algorithm_lens: %{
          platform_lens: %{
            "x" => %{
              # Minimal required fields only
              reach_score: 0.5
            }
          }
        }
      }

      assert {:ok, _} = CoherenceValidator.validate_coherence(analysis)
    end

    test "validates all platforms independently" do
      analysis = %{
        platform_gates: %{
          platform_scores: %{
            # Good
            "linkedin" => 0.8,
            # Poor
            "x" => 0.2,
            # Good
            "instagram" => 0.7
          }
        },
        platform_algorithm_lens: %{
          platform_lens: %{
            "linkedin" => %{
              # OK
              reach_score: 0.9,
              algorithm_factors: [
                %{type: "valid", reason: "detailed reason", strength: 0.8}
              ]
            },
            "x" => %{
              # VIOLATION for poor platform
              reach_score: 0.85,
              algorithm_factors: []
            },
            "instagram" => %{
              # OK
              reach_score: 0.7,
              algorithm_factors: []
            }
          }
        }
      }

      {:error, errors} = CoherenceValidator.validate_coherence(analysis)

      # Should only have violation for X platform
      assert length(errors) == 1

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "RULE 7E") and
                 String.contains?(error, "x")
             end)
    end
  end
end
