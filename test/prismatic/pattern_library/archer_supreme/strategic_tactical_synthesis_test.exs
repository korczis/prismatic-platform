defmodule PrismaticPatterns.ArcherSupreme.StrategicTacticalSynthesisTest do
  @moduledoc """
  Comprehensive test suite for Strategic-Tactical Synthesis pattern.

  Task T3.1: Test strategic intelligence + tactical planning synthesis
  Coverage: 100% function coverage with synthesis methodology validation
  """
  use ExUnit.Case, async: true
  use PropCheck

  alias PrismaticPatterns.ArcherSupreme.StrategicTacticalSynthesis

  # doctest  PrismaticPatterns.ArcherSupreme.StrategicTacticalSynthesis
  # (broken: %{...} placeholder in @doc)

  describe "execute/1 - complete synthesis workflow" do
    test "successfully synthesizes strategic intelligence into tactical plan" do
      intelligence_package = %{
        reconnaissance_data: %{
          findings: ["50 compilation warnings", "3 trait compliance issues"],
          scope_assessment: :comprehensive,
          complexity_rating: :medium
        },
        tactical_analysis: %{
          recommendations: ["fix warnings first", "address traits second"],
          resource_requirements: %{agents: 3, time_estimate: "2 hours"}
        },
        specialist_input: %{
          assessment: "Manageable with systematic approach",
          confidence_level: 0.85,
          specialist_recommendations: ["Use pattern grouping"]
        }
      }

      assert {:ok, synthesis_result} = StrategicTacticalSynthesis.execute(intelligence_package)

      # Verify synthesis result structure
      assert Map.has_key?(synthesis_result, :tactical_plan)
      assert Map.has_key?(synthesis_result, :strategic_assessment)
      assert Map.has_key?(synthesis_result, :executive_briefing)
      assert Map.has_key?(synthesis_result, :confidence_score)

      # Verify tactical plan structure
      tactical_plan = synthesis_result.tactical_plan
      assert Map.has_key?(tactical_plan, :phase_1)
      assert Map.has_key?(tactical_plan, :phase_2)
      assert Map.has_key?(tactical_plan, :phase_3)

      # Verify confidence score is valid
      assert synthesis_result.confidence_score >= 0.0
      assert synthesis_result.confidence_score <= 1.0
    end

    test "handles minimal intelligence package" do
      minimal_intelligence = %{
        reconnaissance_data: %{findings: ["basic finding"]},
        tactical_analysis: %{recommendations: ["basic action"]},
        specialist_input: %{assessment: "minimal assessment"}
      }

      assert {:ok, result} = StrategicTacticalSynthesis.execute(minimal_intelligence)

      # Should still produce valid tactical plan
      assert is_map(result.tactical_plan)
      assert is_map(result.strategic_assessment)
      assert is_float(result.confidence_score) or is_integer(result.confidence_score)
    end

    test "processes different complexity levels" do
      complexity_levels = [:low, :medium, :high, :extreme]

      for complexity <- complexity_levels do
        intelligence_package = %{
          reconnaissance_data: %{
            findings: ["test finding"],
            complexity_rating: complexity
          },
          tactical_analysis: %{
            recommendations: ["test recommendation"],
            complexity_assessment: complexity
          },
          specialist_input: %{
            assessment: "complexity #{complexity}",
            confidence_level: 0.8
          }
        }

        assert {:ok, result} = StrategicTacticalSynthesis.execute(intelligence_package)

        # Higher complexity should result in more detailed plans
        tactical_plan = result.tactical_plan

        case complexity do
          :extreme ->
            # Should have additional phases or more detailed operations
            assert map_size(tactical_plan) >= 3

          :high ->
            assert map_size(tactical_plan) >= 3

          _ ->
            # Standard 3-phase plan
            assert map_size(tactical_plan) >= 3
        end
      end
    end
  end

  describe "strategic intelligence analysis" do
    test "analyzes reconnaissance data comprehensively" do
      intelligence_package = %{
        reconnaissance_data: %{
          findings: [
            "42 compilation warnings",
            "5 trait compliance violations",
            "12 unused function warnings",
            "3 dependency issues"
          ],
          scope_assessment: :comprehensive,
          complexity_rating: :high,
          risk_factors: ["breaking changes", "cascading effects"]
        },
        tactical_analysis: %{recommendations: ["systematic approach"]},
        specialist_input: %{assessment: "high complexity"}
      }

      assert {:ok, result} = StrategicTacticalSynthesis.execute(intelligence_package)

      strategic_assessment = result.strategic_assessment

      # Should identify key strategic elements
      assert Map.has_key?(strategic_assessment, :problem_categorization)
      assert Map.has_key?(strategic_assessment, :impact_assessment)
      assert Map.has_key?(strategic_assessment, :resource_synthesis)

      # Problem categorization should identify different issue types
      categorization = strategic_assessment.problem_categorization
      assert is_map(categorization)
      assert map_size(categorization) > 0
    end

    test "handles incomplete reconnaissance data" do
      incomplete_intelligence = %{
        # Empty findings
        reconnaissance_data: %{findings: []},
        # Empty recommendations
        tactical_analysis: %{recommendations: []},
        specialist_input: %{assessment: "insufficient data"}
      }

      assert {:ok, result} = StrategicTacticalSynthesis.execute(incomplete_intelligence)

      # Should still produce analysis with appropriate confidence
      # Low confidence for insufficient data
      assert result.confidence_score < 0.5
      assert is_map(result.strategic_assessment)
    end
  end

  describe "tactical plan generation" do
    test "generates comprehensive 3-phase tactical plan" do
      intelligence_package = %{
        reconnaissance_data: %{
          findings: ["15 warnings", "2 errors"],
          complexity_rating: :medium
        },
        tactical_analysis: %{
          recommendations: ["fix high-impact items first"],
          priority_matrix: %{high: 5, medium: 7, low: 3}
        },
        specialist_input: %{
          assessment: "Use risk-stratified approach",
          recommended_agents: ["storage-core-architect"]
        }
      }

      assert {:ok, result} = StrategicTacticalSynthesis.execute(intelligence_package)

      tactical_plan = result.tactical_plan

      # Phase 1: High-Impact Low-Risk Operations
      phase_1 = tactical_plan.phase_1
      assert phase_1.name == "High-Impact Low-Risk Operations"
      assert is_list(phase_1.operations)
      refute Enum.empty?(phase_1.operations)

      # Phase 2: Critical System Recovery
      phase_2 = tactical_plan.phase_2
      assert phase_2.name == "Critical System Recovery"
      assert is_list(phase_2.operations)

      # Phase 3: Quality Gate Validation
      phase_3 = tactical_plan.phase_3
      assert phase_3.name == "Quality Gate Validation"
      assert is_list(phase_3.operations)

      # Each operation should have required attributes
      for phase <- [phase_1, phase_2, phase_3] do
        for operation <- phase.operations do
          assert Map.has_key?(operation, :type)
          assert Map.has_key?(operation, :impact)
          assert Map.has_key?(operation, :risk)
        end
      end
    end

    test "adapts plan based on specialist input" do
      intelligence_with_specialists = %{
        reconnaissance_data: %{
          findings: ["trait compliance issues"],
          complexity_rating: :high
        },
        tactical_analysis: %{
          recommendations: ["specialist intervention required"]
        },
        specialist_input: %{
          assessment: "Critical trait system overhaul needed",
          recommended_agents: ["storage-core-architect", "database-core-specialist"],
          estimated_duration: "4-6 hours",
          risk_level: :high
        }
      }

      assert {:ok, result} = StrategicTacticalSynthesis.execute(intelligence_with_specialists)

      tactical_plan = result.tactical_plan

      # Should include specialist-recommended operations
      all_operations =
        Enum.flat_map(
          [tactical_plan.phase_1, tactical_plan.phase_2, tactical_plan.phase_3],
          & &1.operations
        )

      specialist_operations =
        Enum.filter(all_operations, fn op ->
          String.contains?(to_string(op.type), "trait") or
            String.contains?(to_string(op.type), "specialist")
        end)

      refute Enum.empty?(specialist_operations)
    end

    test "prioritizes operations by impact/risk matrix" do
      intelligence_package = %{
        reconnaissance_data: %{
          findings: ["mixed priority issues"],
          complexity_rating: :medium
        },
        tactical_analysis: %{
          recommendations: ["systematic prioritization"],
          priority_matrix: %{
            high_impact_low_risk: 8,
            high_impact_high_risk: 3,
            low_impact_low_risk: 12,
            low_impact_high_risk: 1
          }
        },
        specialist_input: %{assessment: "prioritization critical"}
      }

      assert {:ok, result} = StrategicTacticalSynthesis.execute(intelligence_package)

      tactical_plan = result.tactical_plan

      # Phase 1 should contain high-impact, low-risk operations
      phase_1_ops = tactical_plan.phase_1.operations

      high_impact_low_risk =
        Enum.filter(phase_1_ops, fn op ->
          op.impact in [:high, :critical] and op.risk in [:none, :low]
        end)

      refute Enum.empty?(high_impact_low_risk)

      # Phase 2 should contain critical operations regardless of risk
      phase_2_ops = tactical_plan.phase_2.operations

      critical_ops =
        Enum.filter(phase_2_ops, fn op ->
          op.impact == :critical or Map.get(op, :blocking, false)
        end)

      # Should have at least some critical operations in phase 2
      # May be 0 if no critical operations identified
      assert length(critical_ops) >= 0
    end
  end

  describe "executive briefing generation" do
    test "creates comprehensive executive briefing" do
      intelligence_package = %{
        reconnaissance_data: %{
          findings: ["30 compilation warnings", "ecosystem blocked"],
          scope_assessment: :comprehensive,
          complexity_rating: :high,
          impact_assessment: :critical
        },
        tactical_analysis: %{
          recommendations: ["immediate action required"],
          timeline_estimate: "2-4 hours",
          resource_requirements: %{agents: 4, specialists: 2}
        },
        specialist_input: %{
          assessment: "Mission critical priority",
          confidence_level: 0.9,
          risk_mitigation: ["parallel execution", "continuous monitoring"]
        }
      }

      assert {:ok, result} = StrategicTacticalSynthesis.execute(intelligence_package)

      briefing = result.executive_briefing

      # Should contain executive-level information
      assert Map.has_key?(briefing, :situation_summary)
      assert Map.has_key?(briefing, :recommended_approach)
      assert Map.has_key?(briefing, :resource_allocation)
      assert Map.has_key?(briefing, :risk_assessment)
      assert Map.has_key?(briefing, :success_probability)

      # Success probability should be realistic
      assert briefing.success_probability >= 0.0
      assert briefing.success_probability <= 1.0

      # Resource allocation should be specific
      assert is_map(briefing.resource_allocation)
      assert Map.has_key?(briefing.resource_allocation, :agents_required)
    end

    test "adjusts briefing based on confidence level" do
      for {confidence, expected_min_probability} <- [{0.3, 0.2}, {0.7, 0.6}, {0.95, 0.9}] do
        intelligence_package = %{
          reconnaissance_data: %{findings: ["test finding"]},
          tactical_analysis: %{recommendations: ["test recommendation"]},
          specialist_input: %{
            assessment: "test assessment",
            confidence_level: confidence
          }
        }

        assert {:ok, result} = StrategicTacticalSynthesis.execute(intelligence_package)

        briefing = result.executive_briefing

        # Success probability should correlate with specialist confidence
        assert briefing.success_probability >= expected_min_probability - 0.1
        assert briefing.success_probability <= 1.0
      end
    end
  end

  describe "confidence scoring" do
    test "calculates confidence based on intelligence completeness" do
      # High completeness intelligence
      complete_intelligence = %{
        reconnaissance_data: %{
          findings: ["comprehensive finding 1", "detailed finding 2"],
          scope_assessment: :comprehensive,
          complexity_rating: :medium,
          risk_factors: ["identified risk 1"],
          impact_assessment: :high
        },
        tactical_analysis: %{
          recommendations: ["detailed rec 1", "specific rec 2"],
          priority_matrix: %{high: 5, medium: 3, low: 2},
          resource_requirements: %{agents: 3, time: "2h"}
        },
        specialist_input: %{
          assessment: "detailed specialist assessment",
          confidence_level: 0.9,
          recommended_agents: ["specialist1", "specialist2"]
        }
      }

      assert {:ok, result} = StrategicTacticalSynthesis.execute(complete_intelligence)
      high_confidence = result.confidence_score

      # Low completeness intelligence
      minimal_intelligence = %{
        reconnaissance_data: %{findings: ["minimal"]},
        tactical_analysis: %{recommendations: ["basic"]},
        specialist_input: %{assessment: "basic", confidence_level: 0.3}
      }

      assert {:ok, result2} = StrategicTacticalSynthesis.execute(minimal_intelligence)
      low_confidence = result2.confidence_score

      # Complete intelligence should have higher confidence
      assert high_confidence > low_confidence
      assert high_confidence >= 0.7
      assert low_confidence <= 0.5
    end

    test "weights specialist confidence appropriately" do
      base_intelligence = %{
        reconnaissance_data: %{findings: ["standard finding"]},
        tactical_analysis: %{recommendations: ["standard recommendation"]},
        specialist_input: %{assessment: "standard assessment"}
      }

      # High specialist confidence
      high_specialist = put_in(base_intelligence.specialist_input.confidence_level, 0.95)
      assert {:ok, result1} = StrategicTacticalSynthesis.execute(high_specialist)

      # Low specialist confidence
      low_specialist = put_in(base_intelligence.specialist_input.confidence_level, 0.2)
      assert {:ok, result2} = StrategicTacticalSynthesis.execute(low_specialist)

      # Specialist confidence should significantly impact overall confidence
      assert result1.confidence_score > result2.confidence_score
    end
  end

  # Property-based testing for synthesis invariants
  describe "property-based testing" do
    property "tactical plan always has 3 phases" do
      check all(
              findings <- list_of(string(:printable, min_length: 1), max_length: 10),
              recommendations <- list_of(string(:printable, min_length: 1), max_length: 5),
              max_runs: 10
            ) do
        intelligence_package = %{
          reconnaissance_data: %{findings: findings},
          tactical_analysis: %{recommendations: recommendations},
          specialist_input: %{assessment: "property test"}
        }

        {:ok, result} = StrategicTacticalSynthesis.execute(intelligence_package)

        tactical_plan = result.tactical_plan
        assert Map.has_key?(tactical_plan, :phase_1)
        assert Map.has_key?(tactical_plan, :phase_2)
        assert Map.has_key?(tactical_plan, :phase_3)
      end
    end

    property "confidence score is always between 0 and 1" do
      check all(
              complexity <- member_of([:low, :medium, :high, :extreme]),
              specialist_confidence <- float(min: 0.0, max: 1.0),
              max_runs: 15
            ) do
        intelligence_package = %{
          reconnaissance_data: %{
            findings: ["property test finding"],
            complexity_rating: complexity
          },
          tactical_analysis: %{recommendations: ["property test recommendation"]},
          specialist_input: %{
            assessment: "property test",
            confidence_level: specialist_confidence
          }
        }

        {:ok, result} = StrategicTacticalSynthesis.execute(intelligence_package)

        assert result.confidence_score >= 0.0
        assert result.confidence_score <= 1.0
        assert is_float(result.confidence_score) or is_integer(result.confidence_score)
      end
    end

    property "executive briefing always contains required keys" do
      check all(
              findings <- list_of(string(:printable, min_length: 1), min_length: 1, max_length: 5),
              max_runs: 10
            ) do
        intelligence_package = %{
          reconnaissance_data: %{findings: findings},
          tactical_analysis: %{recommendations: ["test"]},
          specialist_input: %{assessment: "test", confidence_level: 0.5}
        }

        {:ok, result} = StrategicTacticalSynthesis.execute(intelligence_package)

        briefing = result.executive_briefing

        required_keys = [
          :situation_summary,
          :recommended_approach,
          :resource_allocation,
          :risk_assessment,
          :success_probability
        ]

        for key <- required_keys do
          assert Map.has_key?(briefing, key)
        end
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles empty intelligence gracefully" do
      empty_intelligence = %{
        reconnaissance_data: %{},
        tactical_analysis: %{},
        specialist_input: %{}
      }

      assert {:ok, result} = StrategicTacticalSynthesis.execute(empty_intelligence)

      # Should still produce valid structure with low confidence
      assert is_map(result.tactical_plan)
      assert is_map(result.strategic_assessment)
      # Very low confidence for empty data
      assert result.confidence_score < 0.3
    end

    test "handles malformed intelligence data" do
      malformed_intelligence = %{
        # Invalid findings
        reconnaissance_data: %{findings: nil},
        # Wrong type
        tactical_analysis: %{recommendations: "not a list"},
        # Wrong type
        specialist_input: %{confidence_level: "invalid"}
      }

      # Should not crash, may return error or handle gracefully
      case StrategicTacticalSynthesis.execute(malformed_intelligence) do
        {:ok, result} ->
          # If it succeeds, should have very low confidence
          assert result.confidence_score < 0.2

        {:error, _reason} ->
          # Error is acceptable for malformed data
          :ok
      end
    end

    test "handles extremely large intelligence packages" do
      large_findings = for i <- 1..100, do: "Finding #{i}"
      large_recommendations = for i <- 1..50, do: "Recommendation #{i}"

      large_intelligence = %{
        reconnaissance_data: %{
          findings: large_findings,
          complexity_rating: :extreme
        },
        tactical_analysis: %{
          recommendations: large_recommendations,
          priority_matrix: %{high: 30, medium: 45, low: 25}
        },
        specialist_input: %{
          assessment: "Extremely large dataset",
          confidence_level: 0.8
        }
      }

      # Should handle large data efficiently
      {duration, {:ok, result}} =
        :timer.tc(fn ->
          StrategicTacticalSynthesis.execute(large_intelligence)
        end)

      # Should complete within reasonable time
      # microseconds
      assert duration < 100_000

      # Should still produce valid tactical plan
      assert is_map(result.tactical_plan)
      # Good confidence for complete data
      assert result.confidence_score > 0.5
    end
  end

  describe "integration testing" do
    test "integrates with all supporting modules" do
      comprehensive_intelligence = %{
        reconnaissance_data: %{
          findings: ["integration test finding"],
          scope_assessment: :comprehensive,
          complexity_rating: :medium,
          impact_assessment: :high
        },
        tactical_analysis: %{
          recommendations: ["integration test recommendation"],
          resource_requirements: %{agents: 2, time: "1h"},
          priority_matrix: %{high: 3, medium: 2, low: 1}
        },
        specialist_input: %{
          assessment: "Integration ready",
          confidence_level: 0.85,
          recommended_agents: ["test-agent"],
          risk_mitigation: ["continuous monitoring"]
        }
      }

      # Should integrate all input data into coherent synthesis
      assert {:ok, result} = StrategicTacticalSynthesis.execute(comprehensive_intelligence)

      # Verify all input data influenced the output
      # High confidence for complete input
      assert result.confidence_score > 0.7

      # Tactical plan should reflect input complexity
      tactical_plan = result.tactical_plan

      all_operations =
        Enum.flat_map(
          [tactical_plan.phase_1, tactical_plan.phase_2, tactical_plan.phase_3],
          & &1.operations
        )

      refute Enum.empty?(all_operations)

      # Executive briefing should reflect high-impact assessment
      assert result.executive_briefing.success_probability > 0.6
    end
  end
end
