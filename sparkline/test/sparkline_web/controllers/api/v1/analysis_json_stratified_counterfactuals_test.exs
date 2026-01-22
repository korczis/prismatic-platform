defmodule SparklineWeb.Api.V1.AnalysisJSONStratifiedCounterfactualsTest do
  use ExUnit.Case, async: true
  alias SparklineWeb.Api.V1.AnalysisJSON

  describe "stratified counterfactuals extension - all tiers" do
    test "existing JSON identical when extension disabled" do
      analysis = create_full_analysis()

      # Ensure STRATIFIED_COUNTERFACTUALS is disabled
      System.put_env("STRATIFIED_COUNTERFACTUALS", "false")

      # Generate canonical JSON response
      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      # Verify no stratified counterfactuals extension present
      assert is_nil(get_in(result, ["extensions", "counterfactuals"]))

      # Verify existing structure unchanged
      assert result["meta"]["deterministic"] == true
      assert result["analysis"]["decision"] == "post"
      assert length(result["counterfactuals"]) == 3
      assert result["platform_intelligence"]["platform"] == "x"
      assert result["interpretation"]["confidence"] == 0.8
    end

    test "all tiers present when extension enabled with qualifying signals" do
      analysis = create_full_analysis()

      # Enable extension
      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")

      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      # Verify extension structure
      extension = get_in(result, ["extensions", "counterfactuals"])
      # Step 3.2: Polish phase
      assert extension["version"] == "v1.3"
      assert extension["enabled"] == true
      assert extension["status"] == "tier_1_2_3_active"
      assert String.contains?(extension["message"], "All tiers active")

      # Verify stratified structure
      stratified = extension["stratified"]
      assert is_list(stratified["tier_1"])
      assert is_list(stratified["tier_2"])
      assert is_list(stratified["tier_3"])
      assert is_list(stratified["all"])

      # Verify Tier 1 (from legacy counterfactuals)
      tier_1 = stratified["tier_1"]
      assert length(tier_1) <= 3

      assert Enum.all?(tier_1, fn item ->
               item["tier"] == "fundamentals" and
                 Map.has_key?(item, "source_index") and
                 Map.has_key?(item, "type")
             end)

      # Verify Tier 2 (from traits and gates)
      tier_2 = stratified["tier_2"]
      assert length(tier_2) <= 3

      assert Enum.any?(tier_2, fn item ->
               item["tier"] == "strategic" and
                 item["type"] in ["trait_optimization", "platform_gate_optimization"]
             end)

      # Verify Tier 3 (experiments)
      tier_3 = stratified["tier_3"]
      assert length(tier_3) <= 2

      if length(tier_3) > 0 do
        assert Enum.all?(tier_3, fn item ->
                 item["tier"] == "experimental" and
                   String.contains?(item["content"], "EXPERIMENT") and
                   Map.has_key?(item, "effort_level") and
                   Map.has_key?(item, "risk_level")
               end)
      end

      # Verify all array combines all tiers with ui_priority
      all_items = stratified["all"]
      assert length(all_items) == length(tier_1) + length(tier_2) + length(tier_3)

      # ISSUE 2 FIX TEST: Verify ui_priority field on all items
      assert Enum.all?(all_items, fn item ->
               Map.has_key?(item, "ui_priority") and item["ui_priority"] in [1, 2, 3]
             end)

      # STEP 3.2 TESTS: Verify neutral proxy mapping and semantic field names
      # Test that Big Five traits are mapped to neutral proxies
      tier_2_signals =
        Enum.flat_map(tier_2, fn item ->
          [item["signal_source"] || "", item["signal_key"] || ""]
        end)

      # Verify NO Big Five trait names in signals
      refute Enum.any?(tier_2_signals, &String.contains?(&1, "neuroticism"))
      refute Enum.any?(tier_2_signals, &String.contains?(&1, "openness"))
      refute Enum.any?(tier_2_signals, &String.contains?(&1, "conscientiousness"))
      refute Enum.any?(tier_2_signals, &String.contains?(&1, "extraversion"))
      refute Enum.any?(tier_2_signals, &String.contains?(&1, "agreeableness"))

      # Verify gate items use semantic field name
      gate_items =
        Enum.filter(tier_2, fn item ->
          item["type"] == "platform_gate_optimization"
        end)

      if length(gate_items) > 0 do
        assert Enum.all?(gate_items, fn item ->
                 Map.has_key?(item, "near_miss_probability_threshold") and
                   not Map.has_key?(item, "gate_threshold")
               end)
      end
    end

    test "tier 1 selection from legacy counterfactuals works correctly" do
      analysis = create_analysis_with_legacy_counterfactuals()

      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      tier_1 = get_in(result, ["extensions", "counterfactuals", "stratified", "tier_1"])

      # Should have items from legacy counterfactuals
      assert length(tier_1) > 0
      assert length(tier_1) <= 3

      # Check deduplication - only one item per type
      types = Enum.map(tier_1, & &1["type"])
      assert length(types) == length(Enum.uniq(types))

      # Check sorting - highest delta first
      deltas = Enum.map(tier_1, & &1["delta"])
      assert deltas == Enum.sort(deltas, :desc)

      # All items should have required fields
      Enum.each(tier_1, fn item ->
        assert item["tier"] == "fundamentals"
        assert is_integer(item["source_index"])
        assert is_binary(item["content"])
        assert Map.has_key?(item, "category")
      end)
    end

    test "tier 2 generates from low traits and near-miss gates" do
      analysis = create_analysis_with_tier2_signals()

      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      tier_2 = get_in(result, ["extensions", "counterfactuals", "stratified", "tier_2"])

      # Should have items from traits and/or gates
      assert length(tier_2) > 0

      # Check for trait optimizations
      trait_items = Enum.filter(tier_2, &(&1["type"] == "trait_optimization"))

      if length(trait_items) > 0 do
        Enum.each(trait_items, fn item ->
          assert item["tier"] == "strategic"
          assert item["category"] == "content_optimization"
          assert String.contains?(item["signal_source"], "analysis_traits")
          # Expanded range for traits
          assert item["signal_value"] < 0.85
          # Look for metrics instead
          assert String.contains?(item["content"], ["+", "%"])
        end)
      end

      # Check for gate optimizations
      gate_items = Enum.filter(tier_2, &(&1["type"] == "platform_gate_optimization"))

      if length(gate_items) > 0 do
        Enum.each(gate_items, fn item ->
          assert item["tier"] == "strategic"
          assert item["category"] == "platform_optimization"
          assert String.contains?(item["signal_source"], "decision_gates")
          # Expanded range
          assert item["signal_value"] >= 0.3 and item["signal_value"] <= 0.8
          # Look for metrics
          assert String.contains?(item["content"], ["+", "%"])
        end)
      end
    end

    test "tier 3 generates experiments when conditions are met" do
      analysis = create_analysis_with_tier3_conditions()

      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      tier_3 = get_in(result, ["extensions", "counterfactuals", "stratified", "tier_3"])

      # Experiments are optional based on conditions
      assert length(tier_3) <= 2

      if length(tier_3) > 0 do
        Enum.each(tier_3, fn item ->
          assert item["tier"] == "experimental"
          assert item["category"] == "controlled_experiment"

          assert String.starts_with?(
                   item["content"],
                   "To optimize current content performance, EXPERIMENT:"
                 )

          assert item["type"] in ["experimental_modality", "experimental_platform"]
          assert item["effort_level"] in ["low", "medium", "high"]
          assert item["risk_level"] in ["low", "medium", "high"]
        end)
      end
    end

    test "decision framing respects canonical decision for all tiers" do
      # Test do_not_post decision
      analysis = create_analysis_with_decision("do_not_post")
      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      stratified = get_in(result, ["extensions", "counterfactuals", "stratified"])

      all_items =
        (stratified["tier_1"] || []) ++
          (stratified["tier_2"] || []) ++ (stratified["tier_3"] || [])

      Enum.each(all_items, fn item ->
        assert String.starts_with?(item["content"], "If revising content for future use,")
      end)

      # Test revise_content decision
      analysis = create_analysis_with_decision("revise_content")
      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      stratified = get_in(result, ["extensions", "counterfactuals", "stratified"])

      all_items =
        (stratified["tier_1"] || []) ++
          (stratified["tier_2"] || []) ++ (stratified["tier_3"] || [])

      Enum.each(all_items, fn item ->
        assert String.starts_with?(item["content"], "To improve content before posting,")
      end)

      # Test post decision
      analysis = create_analysis_with_decision("post")
      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      stratified = get_in(result, ["extensions", "counterfactuals", "stratified"])

      all_items =
        (stratified["tier_1"] || []) ++
          (stratified["tier_2"] || []) ++ (stratified["tier_3"] || [])

      Enum.each(all_items, fn item ->
        assert String.starts_with?(item["content"], "To optimize current content performance,")
      end)
    end

    test "extension respects feature flag environment variable" do
      analysis = create_full_analysis()
      assigns = %{analysis: analysis}

      # Test with flag explicitly set to "true"
      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
      result_true = AnalysisJSON.canonical(assigns)
      assert get_in(result_true, ["extensions", "counterfactuals", "enabled"]) == true

      # Test with flag set to "false"
      System.put_env("STRATIFIED_COUNTERFACTUALS", "false")
      result_false = AnalysisJSON.canonical(assigns)
      assert is_nil(get_in(result_false, ["extensions", "counterfactuals"]))

      # Test with flag unset
      System.delete_env("STRATIFIED_COUNTERFACTUALS")
      result_unset = AnalysisJSON.canonical(assigns)
      assert is_nil(get_in(result_unset, ["extensions", "counterfactuals"]))

      # Test with flag set to "1" (should not enable, only "true" enables)
      System.put_env("STRATIFIED_COUNTERFACTUALS", "1")
      result_one = AnalysisJSON.canonical(assigns)
      assert is_nil(get_in(result_one, ["extensions", "counterfactuals"]))
    end

    test "deterministic output across multiple requests" do
      analysis = create_full_analysis()

      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
      assigns = %{analysis: analysis}

      # Generate response for identical input multiple times
      result_1 = AnalysisJSON.canonical(assigns)
      result_2 = AnalysisJSON.canonical(assigns)
      result_3 = AnalysisJSON.canonical(assigns)

      # Extract stratified data from all responses
      stratified_1 = get_in(result_1, ["extensions", "counterfactuals", "stratified"])
      stratified_2 = get_in(result_2, ["extensions", "counterfactuals", "stratified"])
      stratified_3 = get_in(result_3, ["extensions", "counterfactuals", "stratified"])

      # Assert all stratified data is identical
      assert stratified_1 == stratified_2
      assert stratified_2 == stratified_3
    end

    test "ISSUE 1: Tier 1 has concrete actionable content from legacy explanations" do
      # Create analysis with legacy counterfactuals that have explanations
      analysis = %{
        id: "test-issue-1",
        status: "completed",
        result_data: %{
          "meta" => %{"deterministic" => true},
          "analysis" => %{"decision" => "post"},
          "counterfactuals" => [
            %{
              "type" => "headline",
              "explanation" =>
                "Transform to: Add specific numbers like '5 ways' or '73% of users'",
              "delta" => 0.15,
              "confidence" => 0.85
            },
            %{
              "type" => "timing",
              # No explanation, should get concrete content
              "content" => "Generic timing advice",
              "delta" => 0.10,
              "confidence" => 0.70
            }
          ],
          "counterfactuals_all" => [],
          "analysis_traits" => %{},
          "platform_intelligence" => %{},
          "interpretation" => %{},
          "explanations" => %{},
          "debug_available" => false
        }
      }

      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      tier_1 = get_in(result, ["extensions", "counterfactuals", "stratified", "tier_1"])

      # Check that explanations are used when available and are concrete
      headline_item = Enum.find(tier_1, &(&1["type"] == "headline"))

      if headline_item do
        assert String.contains?(headline_item["content"], "Add specific numbers")
        # Prefix stripped
        assert not String.contains?(headline_item["content"], "Transform to:")
      end

      # Check that missing explanations get concrete generated content
      timing_item = Enum.find(tier_1, &(&1["type"] == "timing"))

      if timing_item do
        # Specific times
        assert String.contains?(timing_item["content"], "9-10am or 7-8pm")
        assert not String.contains?(timing_item["content"], "generic")
      end

      # At least one of them should be present
      assert headline_item || timing_item
    end

    test "ISSUE 2: All contract provides UI-ready flattened list with ui_priority" do
      analysis = create_full_analysis()
      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      extension = get_in(result, ["extensions", "counterfactuals"])
      contract = extension["contract"]
      all_items = get_in(extension, ["stratified", "all"])

      # Verify contract metadata
      assert contract["all_format"] == "ui_ready_flattened_list"
      assert contract["ui_priority_contract"] == "1=fundamentals, 2=strategic, 3=experimental"
      assert contract["no_duplication"] == true

      # Verify all items have ui_priority field
      assert Enum.all?(all_items, &Map.has_key?(&1, "ui_priority"))

      # Verify stable ordering: tier 1 before tier 2 before tier 3
      priorities = Enum.map(all_items, & &1["ui_priority"])
      # Should be sorted
      assert priorities == Enum.sort(priorities)

      # Verify no duplication (unique items)
      contents = Enum.map(all_items, & &1["content"])
      assert length(contents) == length(Enum.uniq(contents))
    end

    test "STEP 3.2: Tier 2 provides fully actionable content language" do
      analysis = create_analysis_with_tier2_signals()
      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      tier_2 = get_in(result, ["extensions", "counterfactuals", "stratified", "tier_2"])

      # Check trait optimization items
      trait_items = Enum.filter(tier_2, &(&1["type"] == "trait_optimization"))

      assert Enum.all?(trait_items, fn item ->
               content = item["content"]
               # Must have concrete actions that answer "What exactly do I type or change?"
               String.contains?(content, [
                 "Add",
                 "Include",
                 "Use",
                 "Create",
                 "Replace",
                 "Break into",
                 "Start with",
                 "End with",
                 "Format:",
                 "Example:",
                 "+",
                 "%"
               ])
             end)

      # STEP 3.2 REQUIREMENT: NO vague optimization language
      assert not Enum.any?(trait_items, fn item ->
               content = item["content"]

               String.contains?(content, [
                 "optimize trait",
                 "optimize element",
                 "optimize profile",
                 "enhance trait",
                 "improve element"
               ])
             end)

      # Check gate optimization items
      gate_items = Enum.filter(tier_2, &(&1["type"] == "platform_gate_optimization"))

      assert Enum.all?(gate_items, fn item ->
               content = item["content"]
               # Should have platform-specific actions with examples
               String.contains?(content, [
                 "hashtags",
                 "carousel",
                 "trending",
                 "Example:",
                 "+",
                 "%",
                 "hook",
                 "visual",
                 "audio"
               ])
             end)
    end

    test "ISSUE 4: Tier 3 uses safe content modality framing, not Big Five labels" do
      # Create analysis with Big Five traits that could trigger experiments
      analysis = %{
        id: "test-issue-4",
        status: "completed",
        result_data: %{
          "meta" => %{"deterministic" => true},
          "analysis" => %{"decision" => "post", "confidence" => 0.7},
          "analysis_traits" => %{
            # Mid-range for experiment
            "openness" => 0.45,
            # Big Five trait - should be reframed
            "neuroticism" => 0.55,
            "extraversion" => 0.40
          },
          "platform_intelligence" => %{
            "decision_gates" => %{
              "x" => %{"probability" => 0.50}
            }
          },
          "counterfactuals" => [],
          "counterfactuals_all" => [],
          "interpretation" => %{},
          "explanations" => %{},
          "debug_available" => false
        }
      }

      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
      assigns = %{analysis: analysis}
      result = AnalysisJSON.canonical(assigns)

      tier_3 = get_in(result, ["extensions", "counterfactuals", "stratified", "tier_3"])

      if length(tier_3) > 0 do
        # Verify no Big Five labels appear in content
        assert not Enum.any?(tier_3, fn item ->
                 content = String.downcase(item["content"])

                 String.contains?(content, [
                   "neuroticism",
                   "openness",
                   "conscientiousness",
                   "extraversion",
                   "agreeableness",
                   "big five"
                 ])
               end)

        # Verify safe content modality language is used
        assert Enum.all?(tier_3, fn item ->
                 # Check type is safe
                 assert item["type"] in ["experimental_modality", "experimental_platform"]

                 # Check content uses safe framing
                 content = item["content"]

                 String.contains?(content, [
                   "EXPERIMENT:",
                   "content",
                   "modality",
                   "performance",
                   "engagement",
                   "optimization",
                   "testing"
                 ])
               end)

        # Check signal sources don't reference psychological traits
        assert Enum.all?(tier_3, fn item ->
                 source = item["signal_source"]

                 String.contains?(source, "content_signals") or
                   String.contains?(source, "platform_intelligence")
               end)
      end
    end

    test "legacy fields preservation with extension enabled" do
      analysis = create_full_analysis()

      # Generate response with extension disabled
      System.put_env("STRATIFIED_COUNTERFACTUALS", "false")
      assigns = %{analysis: analysis}
      baseline_response = AnalysisJSON.canonical(assigns)

      # Generate response with extension enabled
      System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
      extended_response = AnalysisJSON.canonical(assigns)

      # Remove extension from extended response
      modified_extended = Map.delete(extended_response, "extensions")

      # Assert all legacy fields are identical
      assert modified_extended == Map.delete(baseline_response, "extensions")
      assert extended_response["counterfactuals"] == baseline_response["counterfactuals"]
      assert extended_response["analysis"] == baseline_response["analysis"]
      assert extended_response["analysis_traits"] == baseline_response["analysis_traits"]

      assert extended_response["platform_intelligence"] ==
               baseline_response["platform_intelligence"]
    end
  end

  # Helper functions to create test data

  defp create_full_analysis() do
    %{
      id: "test-full-analysis",
      status: "completed",
      result_data: %{
        "meta" => %{"deterministic" => true},
        "analysis" => %{"decision" => "post", "confidence" => 0.8},
        "analysis_traits" => %{
          # Low for Tier 2
          "headline_attention" => 0.45,
          # Low for Tier 2
          "emotional_hooks" => 0.35,
          # Very low for Tier 2
          "urgency_signals" => 0.25,
          # Medium for potential Tier 3 experiment
          "curiosity_gaps" => 0.55,
          # Above threshold, shouldn't trigger
          "social_proof" => 0.65
        },
        "platform_intelligence" => %{
          "platform" => "x",
          "platform_gates_mode" => "decision_gates",
          "decision_gates" => %{
            "x" => %{
              # Near miss for Tier 2
              "probability" => 0.68,
              "score" => 6.8,
              "passed" => false
            },
            "linkedin" => %{
              # Potential Tier 3 experiment
              "probability" => 0.72,
              "score" => 7.2,
              "passed" => true
            }
          }
        },
        "interpretation" => %{
          "confidence" => 0.8,
          "signal_strength" => "strong"
        },
        "counterfactuals" => [
          %{
            "type" => "headline",
            "content" => "Try a stronger hook",
            "delta" => 0.12,
            "confidence" => 0.85
          },
          %{
            "type" => "timing",
            "content" => "Post during peak hours",
            "delta" => 0.10,
            "confidence" => 0.80
          },
          %{
            "type" => "format",
            "content" => "Add visual elements",
            "delta" => 0.05,
            "confidence" => 0.65
          }
        ],
        "counterfactuals_all" => [
          %{
            "type" => "headline",
            "content" => "Try a stronger hook",
            "delta" => 0.12,
            "confidence" => 0.85
          },
          %{
            "type" => "timing",
            "content" => "Post during peak hours",
            "delta" => 0.10,
            "confidence" => 0.80
          },
          %{
            "type" => "format",
            "content" => "Add visual elements",
            "delta" => 0.05,
            "confidence" => 0.65
          },
          %{
            "type" => "cta",
            "content" => "Add call to action",
            "delta" => 0.03,
            "confidence" => 0.60
          }
        ],
        "explanations" => %{
          "decision_reasoning" => "Content meets posting criteria"
        },
        "debug_available" => false
      }
    }
  end

  defp create_analysis_with_legacy_counterfactuals() do
    %{
      id: "test-legacy-cf",
      status: "completed",
      result_data: %{
        "meta" => %{"deterministic" => true},
        "analysis" => %{"decision" => "post"},
        "analysis_traits" => %{},
        "platform_intelligence" => %{},
        "interpretation" => %{},
        "counterfactuals" => [
          %{
            "type" => "headline",
            "content" => "First headline",
            "delta" => 0.15,
            "confidence" => 0.85
          },
          %{
            "type" => "headline",
            "content" => "Second headline",
            "delta" => 0.10,
            "confidence" => 0.80
          },
          %{
            "type" => "timing",
            "content" => "Better timing",
            "delta" => 0.12,
            "confidence" => 0.75
          },
          %{
            "type" => "format",
            "content" => "Format change",
            "delta" => 0.08,
            "confidence" => 0.70
          }
        ],
        "counterfactuals_all" => [],
        "explanations" => %{},
        "debug_available" => false
      }
    }
  end

  defp create_analysis_with_tier2_signals() do
    %{
      id: "test-tier2-signals",
      status: "completed",
      result_data: %{
        "meta" => %{"deterministic" => true},
        "analysis" => %{"decision" => "post"},
        "analysis_traits" => %{
          # Low - should trigger Tier 2
          "headline_attention" => 0.35,
          # Low - should trigger Tier 2
          "emotional_hooks" => 0.42,
          # High - should not trigger
          "social_proof" => 0.75
        },
        "platform_intelligence" => %{
          "decision_gates" => %{
            "x" => %{
              # Near miss - should trigger Tier 2
              "probability" => 0.67,
              "passed" => false
            },
            "instagram" => %{
              # High - should not trigger
              "probability" => 0.85
            }
          }
        },
        "interpretation" => %{},
        "counterfactuals" => [
          %{
            "type" => "general",
            "content" => "Generic advice",
            "delta" => 0.05,
            "confidence" => 0.50
          }
        ],
        "counterfactuals_all" => [],
        "explanations" => %{},
        "debug_available" => false
      }
    }
  end

  defp create_analysis_with_tier3_conditions() do
    %{
      id: "test-tier3-conditions",
      status: "completed",
      result_data: %{
        "meta" => %{"deterministic" => true},
        "analysis" => %{"decision" => "post"},
        "analysis_traits" => %{
          # In experimental range (0.3-0.6)
          "curiosity_gaps" => 0.45,
          # In experimental range
          "engagement_potential" => 0.52
        },
        "platform_intelligence" => %{
          "decision_gates" => %{
            "linkedin" => %{
              # In experimental range (0.60-0.80)
              "probability" => 0.75
            }
          }
        },
        "interpretation" => %{},
        "counterfactuals" => [
          %{
            "type" => "general",
            "content" => "Basic advice",
            "delta" => 0.03,
            "confidence" => 0.60
          }
        ],
        "counterfactuals_all" => [],
        "explanations" => %{},
        "debug_available" => false
      }
    }
  end

  defp create_analysis_with_decision(decision) do
    %{
      id: "test-decision-#{decision}",
      status: "completed",
      result_data: %{
        "meta" => %{"deterministic" => true},
        "analysis" => %{"decision" => decision},
        "analysis_traits" => %{
          # Low enough to trigger advice
          "headline_attention" => 0.40
        },
        "platform_intelligence" => %{
          "decision_gates" => %{
            "x" => %{
              # Near miss
              "probability" => 0.67
            }
          }
        },
        "interpretation" => %{},
        "counterfactuals" => [
          %{
            "type" => "headline",
            "content" => "Basic headline advice",
            "delta" => 0.08,
            "confidence" => 0.70
          }
        ],
        "counterfactuals_all" => [],
        "explanations" => %{},
        "debug_available" => false
      }
    }
  end
end
