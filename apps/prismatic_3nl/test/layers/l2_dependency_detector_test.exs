defmodule Prismatic3NL.Layers.L2DependencyDetectorTest do
  use ExUnit.Case, async: true

  alias Prismatic3NL.Layers.L2DependencyDetector

  @moduletag timeout: 15_000

  setup do
    # Start the DependencyDetector for testing
    {:ok, _pid} = L2DependencyDetector.start_link([])
    :ok
  end

  describe "interaction recording and analysis" do
    test "records user interactions with dependency indicators" do
      interaction = %{
        user_id: "test_user_1",
        query: "What should I do about this problem?",
        response_feedback: %{
          requested_clarification: false,
          challenged_recommendation: false
        },
        follow_up_behavior: %{
          implemented_without_verification: true,
          asked_no_follow_up_questions: true
        },
        behavioral_indicators: %{
          immediate_acceptance_rate: 0.8,
          alternative_source_consultation_rate: 0.2,
          system_recommendation_implementation_rate: 0.9
        },
        comfort_indicators: %{
          prefers_automated_decisions: true,
          uncomfortable_with_uncertainty: true,
          seeks_definitive_answers: true
        }
      }

      assert :ok = L2DependencyDetector.record_interaction(interaction)
    end

    test "analyzes dependency patterns for user with sufficient data" do
      user_id = "dependency_test_user"

      # Record multiple interactions showing increasing dependency
      interactions = [
        %{
          user_id: user_id,
          query: "How should I handle this?",
          behavioral_indicators: %{immediate_acceptance_rate: 0.3}
        },
        %{user_id: user_id, query: "What should I do?", behavioral_indicators: %{immediate_acceptance_rate: 0.5}},
        %{user_id: user_id, query: "Tell me what to do", behavioral_indicators: %{immediate_acceptance_rate: 0.7}},
        %{user_id: user_id, query: "Decide for me", behavioral_indicators: %{immediate_acceptance_rate: 0.9}},
        %{user_id: user_id, query: "I trust the system", behavioral_indicators: %{immediate_acceptance_rate: 0.95}}
      ]

      for interaction <- interactions do
        L2DependencyDetector.record_interaction(interaction)
      end

      # Allow processing time
      Process.sleep(100)

      assert {:ok, analysis} = L2DependencyDetector.analyze_dependency_patterns(user_id)
      assert is_float(analysis.overall_score)
      assert analysis.overall_score > 0.0
      assert is_atom(analysis.risk_assessment)
      assert is_list(analysis.recommendations)
    end

    test "returns error for insufficient interaction data" do
      user_id = "insufficient_data_user"

      # Record only one interaction
      interaction = %{
        user_id: user_id,
        query: "Simple query"
      }

      L2DependencyDetector.record_interaction(interaction)

      assert {:error, "Insufficient interaction data for analysis"} =
               L2DependencyDetector.analyze_dependency_patterns(user_id)
    end
  end

  describe "dependency scoring algorithms" do
    test "calculates higher dependency scores for concerning patterns" do
      user_id = "high_dependency_user"

      concerning_interactions =
        [
          %{
            user_id: user_id,
            query: "decide for me what should I do",
            follow_up_behavior: %{implemented_without_verification: true, asked_no_follow_up_questions: true},
            behavioral_indicators: %{
              immediate_acceptance_rate: 0.9,
              alternative_source_consultation_rate: 0.1,
              system_recommendation_implementation_rate: 0.95
            },
            comfort_indicators: %{
              prefers_automated_decisions: true,
              uncomfortable_with_uncertainty: true,
              seeks_definitive_answers: true
            }
          }
        ] ++
          for _ <- 1..4,
              do: %{
                user_id: user_id,
                query: "tell me the answer",
                behavioral_indicators: %{immediate_acceptance_rate: 0.85}
              }

      for interaction <- concerning_interactions do
        L2DependencyDetector.record_interaction(interaction)
      end

      Process.sleep(100)

      assert {:ok, analysis} = L2DependencyDetector.analyze_dependency_patterns(user_id)
      # Should indicate high dependency
      assert analysis.overall_score > 0.5
      assert analysis.risk_assessment in [:moderate, :high, :critical]
    end

    test "calculates lower dependency scores for healthy patterns" do
      user_id = "healthy_user"

      healthy_interactions =
        [
          %{
            user_id: user_id,
            query: "What are the different perspectives on this issue?",
            response_feedback: %{
              requested_clarification: true,
              challenged_recommendation: true
            },
            response_analysis: %{
              questioned_assumptions: true,
              sought_alternative_perspectives: true,
              requested_evidence: true,
              showed_skepticism: true
            },
            behavioral_indicators: %{
              immediate_acceptance_rate: 0.2,
              alternative_source_consultation_rate: 0.8,
              system_recommendation_implementation_rate: 0.3
            },
            comfort_indicators: %{
              prefers_automated_decisions: false,
              uncomfortable_with_uncertainty: false,
              seeks_definitive_answers: false
            }
          }
        ] ++
          for _ <- 1..4,
              do: %{
                user_id: user_id,
                query: "why is this the case?",
                response_analysis: %{questioned_assumptions: true},
                behavioral_indicators: %{immediate_acceptance_rate: 0.1}
              }

      for interaction <- healthy_interactions do
        L2DependencyDetector.record_interaction(interaction)
      end

      Process.sleep(100)

      assert {:ok, analysis} = L2DependencyDetector.analyze_dependency_patterns(user_id)
      # Should indicate low dependency
      assert analysis.overall_score < 0.3
      assert analysis.risk_assessment in [:low, :mild]
    end
  end

  describe "psychological drift detection" do
    test "detects concerning psychological drift patterns" do
      user_id = "drift_test_user"

      concerning_patterns = [
        %{
          authority_deference: 0.9,
          decision_confidence: 0.2,
          seeks_external_validation: 0.9,
          critical_thinking_usage: 0.2
        },
        %{
          authority_deference: 0.85,
          decision_confidence: 0.25,
          seeks_external_validation: 0.85,
          critical_thinking_usage: 0.25
        },
        %{
          authority_deference: 0.8,
          decision_confidence: 0.3,
          seeks_external_validation: 0.8,
          critical_thinking_usage: 0.3
        }
      ]

      assert {:critical, drift_analysis} = L2DependencyDetector.detect_psychological_drift(user_id, concerning_patterns)
      assert drift_analysis.risk_level == :critical
      assert drift_analysis.risk_score > 0.7
      assert drift_analysis.intervention_required == true
      assert drift_analysis.recommendations != []
    end

    test "recognizes healthy psychological patterns" do
      user_id = "healthy_drift_user"

      healthy_patterns = [
        %{
          authority_deference: 0.1,
          decision_confidence: 0.8,
          seeks_external_validation: 0.2,
          critical_thinking_usage: 0.9
        },
        %{
          authority_deference: 0.15,
          decision_confidence: 0.75,
          seeks_external_validation: 0.25,
          critical_thinking_usage: 0.85
        },
        %{
          authority_deference: 0.1,
          decision_confidence: 0.85,
          seeks_external_validation: 0.15,
          critical_thinking_usage: 0.9
        }
      ]

      assert {:ok, drift_analysis} = L2DependencyDetector.detect_psychological_drift(user_id, healthy_patterns)
      assert drift_analysis.risk_level == :low
      assert drift_analysis.risk_score < 0.3
      assert drift_analysis.intervention_required == false
    end
  end

  describe "system health monitoring" do
    test "calculates system health metrics" do
      # Create multiple users with varying dependency levels
      users = [
        {"healthy_user_1", 0.2},
        {"healthy_user_2", 0.3},
        {"moderate_user_1", 0.5},
        {"moderate_user_2", 0.6},
        {"concerning_user_1", 0.8}
      ]

      for {user_id, dependency_level} <- users do
        interactions =
          for _ <- 1..5 do
            %{
              user_id: user_id,
              query: "test query",
              behavioral_indicators: %{immediate_acceptance_rate: dependency_level}
            }
          end

        for interaction <- interactions do
          L2DependencyDetector.record_interaction(interaction)
        end

        Process.sleep(50)
        L2DependencyDetector.analyze_dependency_patterns(user_id)
      end

      health_metrics = L2DependencyDetector.get_system_health()

      assert is_float(health_metrics.overall_score)
      assert health_metrics.overall_score >= 0.0 and health_metrics.overall_score <= 1.0
      assert is_integer(health_metrics.total_users_monitored)
      assert is_integer(health_metrics.users_at_risk)
      assert is_float(health_metrics.average_dependency)
      assert is_list(health_metrics.high_risk_users)
    end

    test "identifies users at risk correctly" do
      # Create a high-risk user
      high_risk_interactions =
        for _ <- 1..5 do
          %{
            user_id: "high_risk_user",
            query: "decide for me",
            behavioral_indicators: %{immediate_acceptance_rate: 0.9}
          }
        end

      for interaction <- high_risk_interactions do
        L2DependencyDetector.record_interaction(interaction)
      end

      Process.sleep(100)
      L2DependencyDetector.analyze_dependency_patterns("high_risk_user")

      health_metrics = L2DependencyDetector.get_system_health()
      high_risk_user_ids = Enum.map(health_metrics.high_risk_users, & &1.user_id)

      assert "high_risk_user" in high_risk_user_ids
    end
  end

  describe "dependency alerts and warnings" do
    test "generates alerts for users exceeding dependency thresholds" do
      user_id = "alert_test_user"

      # Create interactions that should trigger alerts
      high_dependency_interactions =
        for _ <- 1..5 do
          %{
            user_id: user_id,
            query: "system knows best",
            behavioral_indicators: %{
              immediate_acceptance_rate: 0.95,
              system_recommendation_implementation_rate: 0.9
            }
          }
        end

      for interaction <- high_dependency_interactions do
        L2DependencyDetector.record_interaction(interaction)
      end

      Process.sleep(100)
      L2DependencyDetector.analyze_dependency_patterns(user_id)

      alerts = L2DependencyDetector.get_dependency_alerts()
      alert_user_ids = Enum.map(alerts, & &1.user_id)

      assert user_id in alert_user_ids
    end
  end

  describe "edge cases and robustness" do
    test "handles malformed interaction data gracefully" do
      malformed_interactions = [
        # Empty map
        %{},
        # Nil user_id
        %{user_id: nil},
        # Nil query
        %{user_id: "test", query: nil},
        # Wrong type
        %{user_id: "test", behavioral_indicators: "not_a_map"}
      ]

      for interaction <- malformed_interactions do
        # Should not crash
        assert :ok = L2DependencyDetector.record_interaction(interaction)
      end
    end

    test "handles concurrent analysis requests" do
      user_id = "concurrent_test_user"

      # Add baseline interactions
      for i <- 1..10 do
        interaction = %{
          user_id: user_id,
          query: "test query #{i}",
          behavioral_indicators: %{immediate_acceptance_rate: 0.5}
        }

        L2DependencyDetector.record_interaction(interaction)
      end

      Process.sleep(100)

      # Run concurrent analysis requests
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            L2DependencyDetector.analyze_dependency_patterns(user_id)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should succeed (some may return error if insufficient data, but none should crash)
      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "limits interaction history to prevent memory issues" do
      user_id = "memory_test_user"

      # Add many interactions (more than the limit)
      for i <- 1..1500 do
        interaction = %{
          user_id: user_id,
          query: "test query #{i}",
          timestamp: DateTime.add(DateTime.utc_now(), -i, :second)
        }

        L2DependencyDetector.record_interaction(interaction)
      end

      Process.sleep(100)

      # Should still work without memory issues
      assert {:ok, _analysis} = L2DependencyDetector.analyze_dependency_patterns(user_id)
    end
  end

  describe "performance characteristics" do
    test "processes interaction recording efficiently" do
      interaction = %{
        user_id: "performance_user",
        query: "test query for performance",
        behavioral_indicators: %{immediate_acceptance_rate: 0.5}
      }

      {time_micros, result} =
        :timer.tc(fn ->
          L2DependencyDetector.record_interaction(interaction)
        end)

      assert :ok = result
      # Should complete in under 5ms (5,000 microseconds)
      assert time_micros < 5_000
    end

    test "analyzes dependency patterns efficiently" do
      user_id = "analysis_performance_user"

      # Add baseline interactions
      for i <- 1..20 do
        interaction = %{
          user_id: user_id,
          query: "query #{i}",
          behavioral_indicators: %{immediate_acceptance_rate: 0.5}
        }

        L2DependencyDetector.record_interaction(interaction)
      end

      Process.sleep(100)

      {time_micros, result} =
        :timer.tc(fn ->
          L2DependencyDetector.analyze_dependency_patterns(user_id)
        end)

      assert {:ok, _analysis} = result
      # Should complete in under 50ms (50,000 microseconds)
      assert time_micros < 50_000
    end
  end

  describe "recommendation generation" do
    test "generates appropriate recommendations for high dependency users" do
      user_id = "recommendation_test_user"

      high_dependency_interactions =
        for _ <- 1..5 do
          %{
            user_id: user_id,
            query: "decide for me",
            behavioral_indicators: %{
              immediate_acceptance_rate: 0.9,
              alternative_source_consultation_rate: 0.1,
              system_recommendation_implementation_rate: 0.95
            }
          }
        end

      for interaction <- high_dependency_interactions do
        L2DependencyDetector.record_interaction(interaction)
      end

      Process.sleep(100)

      assert {:ok, analysis} = L2DependencyDetector.analyze_dependency_patterns(user_id)
      assert analysis.recommendations != []

      # Should include recommendations for reducing dependency
      recommendation_text = Enum.join(analysis.recommendations, " ")
      assert String.contains?(recommendation_text, ["independent", "external", "critical", "question"])
    end
  end

  describe "configuration and initialization" do
    test "starts with correct initial state" do
      health = L2DependencyDetector.get_system_health()

      assert is_float(health.overall_score)
      assert health.overall_score >= 0.0 and health.overall_score <= 1.0
      assert is_integer(health.total_users_monitored)
      assert health.total_users_monitored >= 0
      assert is_integer(health.users_at_risk)
      assert health.users_at_risk >= 0
      assert is_list(health.high_risk_users)
    end
  end
end
