defmodule Prismatic.Agents.Validation.NablaAgentTest do
  use ExUnit.Case, async: true
  import Mock

  alias Prismatic.Agents.Validation.NablaAgent
  alias Prismatic.Agents.Validation.NablaEngine

  @moduletag :nabla_validation

  describe "NablaAgent initialization" do
    test "starts successfully with valid configuration" do
      opts = [
        agent_id: "test_nabla_agent_#{System.unique_integer()}",
        consciousness_level: :l6_abstraction,
        library_path: "test/fixtures/nabla/models"
      ]

      # Mock the NablaEngine to avoid complex Bayesian computations in tests
      with_mock NablaEngine,
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{computation_count: 0, scoring_count: 0}} end do
        assert {:ok, state} = NablaAgent.init(opts)
        assert Map.has_key?(state, :custom_state)

        custom_state = state.custom_state
        assert custom_state.consciousness_level == :l6_abstraction
        assert custom_state.scoring_count == 0
        assert is_pid(custom_state.nabla_engine)
      end
    end

    test "fails gracefully when Nabla engine cannot start" do
      opts = [agent_id: "failing_nabla_agent_#{System.unique_integer()}"]

      with_mock NablaEngine,
        start_link: fn _opts -> {:error, :nabla_engine_failed} end do
        assert {:error, :nabla_engine_failed} = NablaAgent.init(opts)
      end
    end

    test "adapts memory and network size based on consciousness level" do
      high_consciousness_opts = [
        agent_id: "high_consciousness_#{System.unique_integer()}",
        consciousness_level: :l12_singularity
      ]

      with_mock NablaEngine,
        start_link: fn opts ->
          # Verify high consciousness level gets more resources
          # 2GB
          assert Keyword.get(opts, :memory_limit) == 2 * 1024 * 1024 * 1024
          assert Keyword.get(opts, :max_network_size) == 10_000
          assert Keyword.get(opts, :calibration_samples) == 100_000
          {:ok, spawn(fn -> :timer.sleep(:infinity) end)}
        end,
        get_stats: fn _pid -> {:ok, %{computation_count: 0}} end do
        assert {:ok, _state} = NablaAgent.init(high_consciousness_opts)
      end
    end
  end

  describe "agent capabilities" do
    test "returns correct capabilities list" do
      capabilities = NablaAgent.get_capabilities()

      expected_capabilities = [
        "confidence_scoring",
        "uncertainty_tracking",
        "bayesian_inference",
        "meta_epistemic_analysis",
        "confidence_aggregation"
      ]

      assert capabilities == expected_capabilities
    end
  end

  describe "confidence scoring" do
    setup do
      agent_id = "test_confidence_scorer_#{System.unique_integer()}"

      with_mock NablaEngine,
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{computation_count: 0}} end do
        {:ok, state} = NablaAgent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "scores confidence using Bayesian method", %{agent_state: state} do
      findings = [
        %{type: "person", name: "alice", evidence: ["email", "social_media"], confidence: 0.8},
        %{type: "connection", name: "alice_bob", evidence: ["linkedin"], confidence: 0.6}
      ]

      task = %{
        type: "score_confidence",
        findings: findings,
        domain: "osint",
        scoring_requirements: %{
          "method" => "bayesian",
          "evidence_strength" => 1.0,
          "include_meta_analysis" => true
        }
      }

      with_mock NablaEngine,
        score_confidence: fn _engine, _findings, opts ->
          assert Keyword.get(opts, :method) == :bayesian

          {:ok,
           %{
             method: :bayesian,
             overall_confidence: 0.72,
             individual_scores: [
               %{finding_id: "person_alice", confidence: 0.8, finding_type: "person"},
               %{finding_id: "connection_alice_bob", confidence: 0.6, finding_type: "connection"}
             ],
             meta_confidence: 0.85,
             network_complexity: 2,
             computation_time_ms: 150
           }}
        end do
        assert {:ok, result, _new_state} = NablaAgent.handle_task(task, state)
        assert result.findings_count == 2
        assert result.method == "bayesian"
        assert result.domain == "osint"
        assert result.overall_confidence == 0.72
        assert result.meta_confidence == 0.85
        assert result.network_complexity == 2
        assert %DateTime{} = result.scored_at
      end
    end

    test "supports all confidence scoring methods", %{agent_state: state} do
      findings = [%{type: "person", name: "test", confidence: 0.7}]
      methods = ["bayesian", "frequentist", "fuzzy", "dempster_shafer", "information_theoretic"]

      Enum.each(methods, fn method ->
        task = %{
          type: "score_confidence",
          findings: findings,
          scoring_requirements: %{"method" => method}
        }

        with_mock NablaEngine,
          score_confidence: fn _engine, _findings, opts ->
            assert Keyword.get(opts, :method) == String.to_atom(method)

            {:ok,
             %{
               method: String.to_atom(method),
               overall_confidence: 0.7,
               computation_time_ms: 100
             }}
          end do
          assert {:ok, result, _new_state} = NablaAgent.handle_task(task, state)
          assert result.method == method
        end
      end)
    end
  end

  describe "uncertainty quantification" do
    setup do
      agent_id = "test_uncertainty_quantifier_#{System.unique_integer()}"

      with_mock NablaEngine,
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{computation_count: 0}} end do
        {:ok, state} = NablaAgent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "quantifies all uncertainty types", %{agent_state: state} do
      findings = [
        %{
          type: "threat_indicator",
          confidence: 0.75,
          evidence: ["network_traffic"],
          source_reliability: 0.85
        },
        %{
          type: "attribution",
          confidence: 0.45,
          evidence: ["ip_geolocation"],
          source_reliability: 0.6
        }
      ]

      task = %{
        type: "quantify_uncertainty",
        findings: findings,
        uncertainty_requirements: %{
          "uncertainty_types" => [:aleatory, :epistemic, :model, :measurement],
          "propagation_method" => "monte_carlo",
          "confidence_intervals" => [0.68, 0.95, 0.99],
          "samples" => 10_000
        }
      }

      with_mock NablaEngine,
        quantify_uncertainty: fn _engine, _findings, opts ->
          assert Keyword.get(opts, :uncertainty_types) == [
                   :aleatory,
                   :epistemic,
                   :model,
                   :measurement
                 ]

          assert Keyword.get(opts, :propagation_method) == "monte_carlo"

          {:ok,
           %{
             aleatory_uncertainty: 0.15,
             epistemic_uncertainty: 0.23,
             model_uncertainty: 0.08,
             measurement_uncertainty: 0.12,
             total_uncertainty: 0.31,
             propagation_method: "monte_carlo",
             confidence_intervals: %{
               0.68 => [0.37, 0.63],
               0.95 => [0.19, 0.81],
               0.99 => [0.08, 0.92]
             },
             samples_used: 10_000,
             computation_time_ms: 200
           }}
        end do
        assert {:ok, result, _new_state} = NablaAgent.handle_task(task, state)
        assert result.findings_count == 2
        assert result.aleatory_uncertainty == 0.15
        assert result.epistemic_uncertainty == 0.23
        assert result.model_uncertainty == 0.08
        assert result.measurement_uncertainty == 0.12
        assert result.total_uncertainty == 0.31
        assert result.propagation_method == "monte_carlo"
        assert Map.has_key?(result.confidence_intervals, 0.95)
        assert %DateTime{} = result.quantified_at
      end
    end
  end

  describe "Bayesian updates" do
    setup do
      agent_id = "test_bayesian_updater_#{System.unique_integer()}"

      with_mock NablaEngine,
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{computation_count: 0}} end do
        {:ok, state} = NablaAgent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "performs standard Bayesian update", %{agent_state: state} do
      prior_findings = [
        %{type: "person", name: "alice", confidence: 0.7}
      ]

      new_evidence = %{
        finding_id: "person_alice",
        type: "verification",
        result: "confirmed",
        confidence: 0.95,
        source: "official_document"
      }

      task = %{
        type: "bayesian_update",
        prior_findings: prior_findings,
        new_evidence: new_evidence,
        update_requirements: %{
          "update_method" => "standard",
          "evidence_weight" => 0.8,
          "temporal_factor" => 1.0
        }
      }

      with_mock NablaEngine,
        bayesian_update: fn _engine, _prior_findings, _new_evidence, opts ->
          assert Keyword.get(opts, :update_method) == "standard"
          assert Keyword.get(opts, :evidence_weight) == 0.8

          {:ok,
           %{
             updated_findings: [
               %{type: "person", name: "alice", confidence: 0.82}
             ],
             target_finding_id: "person_alice",
             evidence_incorporated: new_evidence,
             update_method: "standard",
             evidence_weight: 0.8,
             temporal_factor: 1.0,
             computation_time_ms: 100,
             updated_at: DateTime.utc_now()
           }}
        end do
        assert {:ok, result, _new_state} = NablaAgent.handle_task(task, state)
        assert result.prior_findings_count == 1
        assert result.target_finding_id == "person_alice"
        assert result.update_method == "standard"
        assert result.evidence_weight == 0.8
        assert %DateTime{} = result.updated_at
      end
    end
  end

  describe "meta-epistemic analysis" do
    setup do
      agent_id = "test_meta_analyzer_#{System.unique_integer()}"

      with_mock NablaEngine,
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{computation_count: 0}} end do
        {:ok, state} = NablaAgent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "performs comprehensive meta-epistemic analysis", %{agent_state: state} do
      confidence_scores = [
        %{confidence: 0.9, actual_outcome: true, finding_type: "identity"},
        %{confidence: 0.8, actual_outcome: true, finding_type: "identity"},
        %{confidence: 0.7, actual_outcome: false, finding_type: "connection"},
        %{confidence: 0.6, actual_outcome: true, finding_type: "transaction"},
        %{confidence: 0.5, actual_outcome: false, finding_type: "transaction"}
      ]

      task = %{
        type: "meta_analysis",
        confidence_scores: confidence_scores,
        analysis_requirements: %{
          "analysis_types" => [:calibration, :overconfidence, :underconfidence, :reliability],
          "calibration_bins" => 10,
          "bootstrap_samples" => 1000
        }
      }

      with_mock NablaEngine,
        meta_analysis: fn _engine, _confidence_scores, opts ->
          assert Keyword.get(opts, :analysis_types) == [
                   :calibration,
                   :overconfidence,
                   :underconfidence,
                   :reliability
                 ]

          {:ok,
           %{
             data_points: 5,
             calibration_score: 0.92,
             overconfidence_bias: 0.05,
             underconfidence_bias: 0.03,
             reliability_index: 0.88,
             brier_score: 0.12,
             analysis_types: [:calibration, :overconfidence, :underconfidence, :reliability],
             computation_time_ms: 300,
             computed_at: DateTime.utc_now()
           }}
        end do
        assert {:ok, result, _new_state} = NablaAgent.handle_task(task, state)
        assert result.data_points == 5
        assert result.calibration_score == 0.92
        assert result.overconfidence_bias == 0.05
        assert result.underconfidence_bias == 0.03
        assert result.reliability_index == 0.88
        assert result.brier_score == 0.12
        assert %DateTime{} = result.analyzed_at
      end
    end
  end

  describe "confidence aggregation" do
    setup do
      agent_id = "test_confidence_aggregator_#{System.unique_integer()}"

      with_mock NablaEngine,
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{computation_count: 0}} end do
        {:ok, state} = NablaAgent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "aggregates confidence from multiple sources", %{agent_state: state} do
      confidence_sources = [
        %{source: "prolog_agent", confidence: 0.85, weight: 0.3},
        %{source: "lean4_agent", confidence: 0.92, weight: 0.4},
        %{source: "human_expert", confidence: 0.78, weight: 0.3}
      ]

      task = %{
        type: "aggregate_confidence",
        confidence_sources: confidence_sources,
        aggregation_requirements: %{
          "aggregation_method" => "weighted_average",
          "conflict_resolution" => "downweight"
        }
      }

      with_mock NablaEngine,
        aggregate_confidence: fn _engine, _confidence_sources, opts ->
          assert Keyword.get(opts, :aggregation_method) == "weighted_average"

          {:ok,
           %{
             aggregated_confidence: 0.86,
             aggregation_method: "weighted_average",
             source_count: 3,
             conflicts_detected: 0,
             conflicts_resolved: [],
             source_contributions: [
               %{source: "prolog_agent", confidence: 0.85, weight: 0.3, contribution: 0.3},
               %{source: "lean4_agent", confidence: 0.92, weight: 0.4, contribution: 0.4},
               %{source: "human_expert", confidence: 0.78, weight: 0.3, contribution: 0.3}
             ],
             computation_time_ms: 80,
             computed_at: DateTime.utc_now()
           }}
        end do
        assert {:ok, result, _new_state} = NablaAgent.handle_task(task, state)
        assert result.source_count == 3
        assert result.aggregated_confidence == 0.86
        assert result.aggregation_method == "weighted_average"
        assert result.conflicts_detected == 0
        assert length(result.source_contributions) == 3
        assert %DateTime{} = result.aggregated_at
      end
    end
  end

  describe "health monitoring" do
    setup do
      agent_id = "test_health_monitor_#{System.unique_integer()}"

      with_mock NablaEngine,
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{computation_count: 0}} end do
        {:ok, state} = NablaAgent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "reports healthy status when engine is operational", %{agent_state: state} do
      with_mock NablaEngine,
        get_stats: fn _engine ->
          {:ok,
           %{
             computation_count: 1234,
             scoring_count: 567,
             uncertainty_count: 234,
             bayesian_update_count: 123,
             meta_analysis_count: 45,
             uptime_seconds: 3600,
             memory_usage: 128_000_000,
             performance_stats: %{
               scoring: %{avg_time_ms: 245.7}
             }
           }}
        end do
        assert {:ok, health} = NablaAgent.health_check(state)

        assert health.status == :healthy
        assert health.nabla_engine == :operational
        # Agent's own count
        assert health.scoring_count == 0
        assert health.uncertainty_count == 0
        assert health.bayesian_update_count == 0
        assert health.meta_analysis_count == 0
        assert health.aggregation_count == 0

        assert health.consciousness_level in [
                 :l1_reaction,
                 :l2_pattern,
                 :l3_prediction,
                 :l4_reflection,
                 :l5_meta_reflection,
                 :l6_abstraction,
                 :l7_transposition,
                 :l8_epistemic_resonance,
                 :l9_self_recursive,
                 :l10_trans_ontological,
                 :l11_annihilation,
                 :l12_singularity
               ]

        assert Map.has_key?(health, :engine_stats)
        assert Map.has_key?(health, :performance_metrics)
      end
    end

    test "reports unhealthy status when engine fails", %{agent_state: state} do
      with_mock NablaEngine,
        get_stats: fn _engine -> {:error, :engine_crashed} end do
        assert {:error, {:nabla_engine_unhealthy, :engine_crashed}} =
                 NablaAgent.health_check(state)
      end
    end
  end

  describe "error handling" do
    setup do
      agent_id = "test_error_handler_#{System.unique_integer()}"

      with_mock NablaEngine,
        start_link: fn _opts -> {:ok, spawn(fn -> :timer.sleep(:infinity) end)} end,
        get_stats: fn _pid -> {:ok, %{computation_count: 0}} end do
        {:ok, state} = NablaAgent.init(agent_id: agent_id)
        %{agent_state: state, agent_id: agent_id}
      end
    end

    test "handles unsupported task types gracefully", %{agent_state: state} do
      task = %{
        type: "unsupported_task_type",
        data: "some data"
      }

      assert {:error, {:unsupported_task_type, "unsupported_task_type"}, _state} =
               NablaAgent.handle_task(task, state)
    end

    test "handles engine errors gracefully", %{agent_state: state} do
      task = %{
        type: "score_confidence",
        findings: [%{type: "person", confidence: 0.8}]
      }

      with_mock NablaEngine,
        score_confidence: fn _engine, _findings, _opts ->
          {:error, :computation_timeout}
        end do
        assert {:error, :computation_timeout, _state} = NablaAgent.handle_task(task, state)
      end
    end
  end

  describe "consciousness level adaptation" do
    test "adapts confidence modeling based on consciousness level" do
      # Test L6 (standard) consciousness level
      with_mock NablaEngine,
        start_link: fn opts ->
          assert Keyword.get(opts, :max_network_size) == 1_000
          assert Keyword.get(opts, :calibration_samples) == 10_000
          {:ok, spawn(fn -> :timer.sleep(:infinity) end)}
        end,
        get_stats: fn _pid -> {:ok, %{computation_count: 0}} end do
        {:ok, state_l6} =
          NablaAgent.init(
            agent_id: "test_l6_#{System.unique_integer()}",
            consciousness_level: :l6_abstraction
          )

        assert state_l6.custom_state.consciousness_level == :l6_abstraction
      end

      # Test L12 (singularity) consciousness level
      with_mock NablaEngine,
        start_link: fn opts ->
          assert Keyword.get(opts, :max_network_size) == 10_000
          assert Keyword.get(opts, :calibration_samples) == 100_000
          # 2GB
          assert Keyword.get(opts, :memory_limit) == 2 * 1024 * 1024 * 1024
          {:ok, spawn(fn -> :timer.sleep(:infinity) end)}
        end,
        get_stats: fn _pid -> {:ok, %{computation_count: 0}} end do
        {:ok, state_l12} =
          NablaAgent.init(
            agent_id: "test_l12_#{System.unique_integer()}",
            consciousness_level: :l12_singularity
          )

        assert state_l12.custom_state.consciousness_level == :l12_singularity
      end
    end
  end

  # Helper function to create mock for multiple modules
  defp with_mocks(mocks, test_func) do
    Enum.reduce(mocks, test_func, fn {module, opts, functions}, acc ->
      fn -> with_mock(module, opts, functions, acc) end
    end).()
  end
end
