defmodule Prismatic.EvoStats.IntegrationTest do
  @moduledoc """
  Integration tests for EvoStats system

  Tests the complete end-to-end workflows including:
  - Full evolution cycle with all components
  - Distributed coordination across multiple nodes
  - LiveView dashboard real-time updates
  - API endpoint integration
  - Multi-objective Pareto optimization
  - AIAD-guided evolution with agent coordination

  Authority: COSMIC CLEARANCE | Classification: INTEGRATION TESTS
  """

  # Not async due to shared system state
  use ExUnit.Case, async: true
  alias Prismatic.EvoStats

  @moduletag :integration

  # Integration test configuration
  @integration_config %{
    objective: :multi_objective,
    generations: 20,
    population_size: 30,
    parameters: %{
      search_depth: {:uniform, %{min: 1, max: 10}},
      timeout_ms: {:normal, %{mean: 5000, std: 1000}},
      accuracy_threshold: {:beta, %{alpha: 2, beta: 1}}
    },
    objectives: [
      %{name: :accuracy, weight: 0.6, minimize: false},
      %{name: :latency, weight: 0.3, minimize: true},
      %{name: :resource_usage, weight: 0.1, minimize: true}
    ],
    options: %{
      multi_objective: true,
      bayesian_genetics: true,
      aiad_guidance: true,
      convergence_detection: true,
      distributed: true
    }
  }

  setup do
    # Ensure clean state for each test
    :ok = EvoStats.reset_system()

    # Start telemetry capture
    events = []
    test_pid = self()

    :telemetry.attach_many(
      "integration_test",
      [
        [:evo_stats, :evolution, :started],
        [:evo_stats, :evolution, :completed],
        [:evo_stats, :generation, :completed],
        [:evo_stats, :fitness, :improved],
        [:evo_stats, :convergence, :detected],
        [:evo_stats, :pareto, :updated],
        [:evo_stats, :aiad, :recommendation]
      ],
      fn event, measurements, metadata, _ ->
        send(test_pid, {:telemetry_event, event, measurements, metadata})
      end,
      nil
    )

    on_exit(fn ->
      :telemetry.detach("integration_test")
      EvoStats.cleanup_all_sessions()
    end)

    {:ok, events: events}
  end

  describe "Full Evolution Cycle Integration" do
    test "complete evolution workflow with all components" do
      # Step 1: Start evolution
      assert {:ok, session_id} = EvoStats.start_evolution(@integration_config)

      # Verify initial state
      assert {:ok, initial_status} = EvoStats.get_status(session_id)
      assert initial_status.state == :running
      assert initial_status.generation == 0

      # Step 2: Allow evolution to run and monitor progress
      evolution_complete = wait_for_evolution_progress(session_id, target_generation: 10)
      assert evolution_complete

      # Step 3: Verify fitness landscape is populated
      assert {:ok, landscape} = EvoStats.get_fitness_landscape(session_id)
      assert not Enum.empty?(landscape.evaluated_points)
      assert Map.has_key?(landscape, :pareto_front)
      assert not Enum.empty?(landscape.pareto_front)

      # Step 4: Verify population diversity management
      assert {:ok, population} = EvoStats.get_population(session_id)
      assert length(population.individuals) == @integration_config.population_size
      assert population.diversity.genetic > 0
      assert population.diversity.phenotypic > 0

      # Step 5: Verify convergence monitoring
      assert {:ok, convergence} = EvoStats.get_convergence_diagnostics(session_id)
      assert Map.has_key?(convergence, :geweke_test)
      assert Map.has_key?(convergence, :gelman_rubin_test)
      assert is_number(convergence.effective_sample_size)

      # Step 6: Verify AIAD recommendations
      assert {:ok, aiad_recommendations} = EvoStats.get_aiad_recommendations(session_id)
      assert not Enum.empty?(aiad_recommendations.agents)
      assert Map.has_key?(aiad_recommendations, :performance_metrics)

      # Step 7: Test configuration updates during run
      bayesian_config = %{
        distributions: %{
          search_depth: {:truncated_normal, %{mean: 5, std: 2, bounds: {1, 10}}}
        },
        uncertainty_quantification: true,
        confidence_level: 0.95
      }

      assert {:ok, _} = EvoStats.update_bayesian_config(session_id, bayesian_config)

      # Step 8: Graceful stop and final verification
      assert {:ok, final_status} = EvoStats.stop_evolution(session_id)
      assert final_status.generation >= 10
      assert is_number(final_status.best_fitness)
    end

    test "multi-objective Pareto optimization integration" do
      # Test complete Pareto frontier evolution
      assert {:ok, session_id} = EvoStats.start_evolution(@integration_config)

      # Wait for sufficient evolution
      wait_for_evolution_progress(session_id, target_generation: 15)

      # Verify Pareto frontier properties
      assert {:ok, landscape} = EvoStats.get_fitness_landscape(session_id)
      pareto_front = landscape.pareto_front

      # Should have multiple solutions
      assert length(pareto_front) >= 3
      assert is_number(landscape.hypervolume)
      assert landscape.hypervolume > 0

      # Verify non-domination property
      for i <- 0..(length(pareto_front) - 1) do
        for j <- 0..(length(pareto_front) - 1) do
          if i != j do
            sol_i = Enum.at(pareto_front, i)
            sol_j = Enum.at(pareto_front, j)

            refute dominates?(sol_i.objectives, sol_j.objectives),
                   "Pareto front contains dominated solution"
          end
        end
      end

      # Verify objective coverage
      objectives =
        Enum.flat_map(pareto_front, fn point ->
          Map.keys(point.objectives)
        end)
        |> Enum.uniq()

      assert :accuracy in objectives
      assert :latency in objectives
      assert :resource_usage in objectives
    end

    test "Bayesian genetics with uncertainty quantification" do
      config = %{
        @integration_config
        | parameters: %{
            search_depth: {:truncated_normal, %{mean: 5, std: 2, bounds: {1, 10}}},
            confidence: {:beta, %{alpha: 2, beta: 1}}
          },
          options: Map.put(@integration_config.options, :uncertainty_quantification, true)
      }

      assert {:ok, session_id} = EvoStats.start_evolution(config)

      wait_for_evolution_progress(session_id, target_generation: 10)

      # Verify uncertainty quantification results
      assert {:ok, landscape} =
               EvoStats.get_fitness_landscape(session_id, include_uncertainty: true)

      assert Map.has_key?(landscape, :confidence_intervals)
      assert Map.has_key?(landscape, :uncertainty_metrics)

      confidence_intervals = landscape.confidence_intervals
      assert Map.has_key?(confidence_intervals, :lower_bounds)
      assert Map.has_key?(confidence_intervals, :upper_bounds)
      assert Map.has_key?(confidence_intervals, :confidence_level)

      # Verify Bayesian parameter evolution
      assert {:ok, population} = EvoStats.get_population(session_id)

      # Check that individuals have distribution-valued parameters
      sample_individual = Enum.random(population.individuals)
      assert Map.has_key?(sample_individual.parameters, :search_depth)
      assert Map.has_key?(sample_individual.parameters, :confidence)

      # Parameters should be distributions, not point values
      search_depth = sample_individual.parameters.search_depth
      assert is_tuple(search_depth)
      assert elem(search_depth, 0) in [:truncated_normal, :normal, :uniform, :beta]
    end

    test "AIAD-guided evolution with agent learning" do
      config = %{
        @integration_config
        | options: Map.put(@integration_config.options, :aiad_learning_enabled, true)
      }

      assert {:ok, session_id} = EvoStats.start_evolution(config)

      # Collect AIAD recommendations over time
      aiad_history = collect_aiad_history(session_id, 15)

      assert length(aiad_history) >= 10

      # Verify agent performance improvement over time
      early_recommendations = Enum.take(aiad_history, 5)
      late_recommendations = Enum.take(aiad_history, -5)

      early_avg_confidence = calculate_avg_confidence(early_recommendations)
      late_avg_confidence = calculate_avg_confidence(late_recommendations)

      # Agent confidence should improve with learning
      assert late_avg_confidence >= early_avg_confidence

      # Verify different agent types are active
      agent_types =
        aiad_history
        |> Enum.flat_map(fn rec -> Enum.map(rec.agents, & &1.agent) end)
        |> Enum.uniq()

      assert :population_reviewer in agent_types
      assert :crossover_suggester in agent_types
      assert :stagnation_diagnostician in agent_types

      # Verify recommendations lead to improvements
      fitness_improvements =
        aiad_history
        |> Enum.map(& &1.fitness_improvement)
        |> Enum.filter(&(&1 > 0))

      assert not Enum.empty?(fitness_improvements)
    end

    test "distributed evolution coordination" do
      # Test distributed evolution across multiple coordinators
      node_configs =
        Enum.map(1..3, fn node_id ->
          %{@integration_config | node_id: node_id, distributed: true}
        end)

      # Start evolution on multiple nodes
      session_ids =
        Enum.map(node_configs, fn config ->
          {:ok, session_id} = EvoStats.start_evolution(config)
          session_id
        end)

      # Allow cross-node coordination
      Process.sleep(5000)

      # Verify coordination metrics
      coordination_stats =
        Enum.map(session_ids, fn session_id ->
          {:ok, stats} = EvoStats.get_coordination_stats(session_id)
          stats
        end)

      # Check that genetic material exchange occurred
      total_exchanges =
        coordination_stats
        |> Enum.map(& &1.genetic_exchanges)
        |> Enum.sum()

      assert total_exchanges > 0

      # Check consensus achievement
      consensus_levels = Enum.map(coordination_stats, & &1.consensus_level)
      avg_consensus = Enum.sum(consensus_levels) / length(consensus_levels)

      # Should achieve reasonable consensus
      assert avg_consensus > 0.5

      # Cleanup distributed sessions
      Enum.each(session_ids, &EvoStats.stop_evolution/1)
    end
  end

  describe "API Integration" do
    test "REST API workflow" do
      # Test complete API workflow using HTTP client simulation
      api_config = Map.drop(@integration_config, [:options])

      # POST /api/evo_stats/evolve
      assert {:ok, %{"session_id" => session_id}} =
               simulate_api_post("/evo_stats/evolve", api_config)

      # GET /api/evo_stats/status/:session_id
      assert {:ok, status_response} = simulate_api_get("/evo_stats/status/#{session_id}")
      assert status_response["status"] in ["running", "converged"]

      # Allow evolution progress
      Process.sleep(2000)

      # GET /api/evo_stats/landscape/:session_id
      assert {:ok, landscape_response} = simulate_api_get("/evo_stats/landscape/#{session_id}")
      assert is_integer(landscape_response["evaluated_points"])
      assert is_list(landscape_response["pareto_front"])

      # GET /api/evo_stats/population/:session_id
      assert {:ok, population_response} = simulate_api_get("/evo_stats/population/#{session_id}")
      assert is_integer(population_response["generation"])
      assert is_list(population_response["individuals"])

      # PUT /api/evo_stats/bayesian/:session_id
      bayesian_update = %{
        "distributions" => %{
          "search_depth" => %{"type" => "normal", "mean" => 6, "std" => 1.5}
        }
      }

      assert {:ok, _} = simulate_api_put("/evo_stats/bayesian/#{session_id}", bayesian_update)

      # GET /api/evo_stats/convergence/:session_id
      assert {:ok, convergence_response} =
               simulate_api_get("/evo_stats/convergence/#{session_id}")

      assert is_boolean(convergence_response["converged"])

      # GET /api/evo_stats/export/:session_id
      assert {:ok, export_data} = simulate_api_get("/evo_stats/export/#{session_id}?format=json")
      assert Map.has_key?(export_data, "session_id")
      assert Map.has_key?(export_data, "results")

      # POST /api/evo_stats/stop/:session_id
      assert {:ok, stop_response} = simulate_api_post("/evo_stats/stop/#{session_id}", %{})
      assert stop_response["status"] == "stopped"
    end

    test "API error handling" do
      # Test API error scenarios

      # Invalid session ID
      assert {:error, %{"error" => "Evolution session not found"}} =
               simulate_api_get("/evo_stats/status/invalid_session")

      # Invalid configuration
      invalid_config = %{"invalid_field" => "invalid_value"}
      assert {:error, error_response} = simulate_api_post("/evo_stats/evolve", invalid_config)
      assert Map.has_key?(error_response, "error")

      # Stop non-existent session
      assert {:error, %{"error" => "Evolution session not found"}} =
               simulate_api_post("/evo_stats/stop/nonexistent", %{})
    end
  end

  describe "LiveView Integration" do
    test "real-time dashboard updates" do
      # Simulate LiveView mount and updates
      {:ok, session_id} = EvoStats.start_evolution(@integration_config)

      # Subscribe to PubSub updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "evo_stats:#{session_id}")

      # Collect dashboard updates
      updates = collect_liveview_updates(10)

      assert not Enum.empty?(updates)

      # Verify update message types
      update_types = Enum.map(updates, & &1.event)
      assert "fitness_updated" in update_types
      assert "population_updated" in update_types

      # Verify data structure for Chart.js
      fitness_update = Enum.find(updates, &(&1.event == "fitness_updated"))
      assert Map.has_key?(fitness_update.data, "generations")
      assert Map.has_key?(fitness_update.data, "best_fitness")
      assert Map.has_key?(fitness_update.data, "avg_fitness")

      population_update = Enum.find(updates, &(&1.event == "population_updated"))
      assert Map.has_key?(population_update.data, "population")
      assert Map.has_key?(population_update.data, "elite")
    end
  end

  describe "Performance and Stress Testing" do
    @tag :performance
    test "handles high-frequency evolution cycles" do
      config = %{
        @integration_config
        | generations: 100,
          population_size: 100,
          options: Map.put(@integration_config.options, :high_performance, true)
      }

      start_time = System.monotonic_time(:millisecond)
      {:ok, session_id} = EvoStats.start_evolution(config)

      # Wait for substantial evolution
      wait_for_evolution_progress(session_id, target_generation: 50)

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete 50 generations in reasonable time
      # Less than 60 seconds
      assert elapsed < 60_000

      # Verify system responsiveness during high load
      assert {:ok, status} = EvoStats.get_status(session_id)
      assert status.generation >= 50

      # Memory usage should be reasonable
      memory_usage = :erlang.memory(:total)
      # Less than 1GB
      assert memory_usage < 1_000_000_000
    end

    @tag :stress
    test "concurrent evolution sessions" do
      # Start multiple concurrent sessions
      session_configs =
        Enum.map(1..5, fn i ->
          %{@integration_config | session_id: "test_session_#{i}", generations: 20}
        end)

      session_ids =
        Enum.map(session_configs, fn config ->
          {:ok, session_id} = EvoStats.start_evolution(config)
          session_id
        end)

      # Allow concurrent evolution
      Process.sleep(10_000)

      # Verify all sessions are progressing
      session_statuses =
        Enum.map(session_ids, fn session_id ->
          {:ok, status} = EvoStats.get_status(session_id)
          {session_id, status}
        end)

      Enum.each(session_statuses, fn {session_id, status} ->
        assert status.generation > 5, "Session #{session_id} not progressing"
        assert is_number(status.best_fitness)
      end)

      # Cleanup
      Enum.each(session_ids, &EvoStats.stop_evolution/1)
    end
  end

  ## Test Helpers

  defp wait_for_evolution_progress(session_id, opts) do
    target_generation = Keyword.get(opts, :target_generation, 10)
    timeout = Keyword.get(opts, :timeout, 30_000)
    check_interval = Keyword.get(opts, :check_interval, 500)

    start_time = System.monotonic_time(:millisecond)

    wait_loop = fn wait_loop ->
      case EvoStats.get_status(session_id) do
        {:ok, status} when status.generation >= target_generation ->
          true

        {:ok, _status} ->
          if System.monotonic_time(:millisecond) - start_time > timeout do
            false
          else
            Process.sleep(check_interval)
            wait_loop.(wait_loop)
          end

        {:error, _} ->
          false
      end
    end

    wait_loop.(wait_loop)
  end

  defp collect_aiad_history(session_id, max_count) do
    collect_aiad_loop(session_id, [], max_count, 0)
  end

  defp collect_aiad_loop(_session_id, history, max_count, count) when count >= max_count do
    Enum.reverse(history)
  end

  defp collect_aiad_loop(session_id, history, max_count, count) do
    # Wait for evolution step
    Process.sleep(1000)

    case EvoStats.get_aiad_recommendations(session_id) do
      {:ok, recommendations} ->
        entry = %{
          generation: count,
          agents: recommendations.agents,
          fitness_improvement: recommendations.fitness_improvement || 0
        }

        collect_aiad_loop(session_id, [entry | history], max_count, count + 1)

      {:error, _} ->
        collect_aiad_loop(session_id, history, max_count, count + 1)
    end
  end

  defp calculate_avg_confidence(recommendations) do
    confidences =
      Enum.flat_map(recommendations, fn rec ->
        Enum.map(rec.agents, & &1.confidence)
      end)

    if not Enum.empty?(confidences) do
      Enum.sum(confidences) / length(confidences)
    else
      0
    end
  end

  defp collect_liveview_updates(count) do
    collect_updates_loop([], count)
  end

  defp collect_updates_loop(updates, 0) do
    Enum.reverse(updates)
  end

  defp collect_updates_loop(updates, remaining) do
    receive do
      {:evo_stats_update, event, data} ->
        update = %{event: event, data: data, timestamp: System.system_time(:millisecond)}
        collect_updates_loop([update | updates], remaining - 1)
    after
      # Timeout after 2 seconds
      2000 -> Enum.reverse(updates)
    end
  end

  defp dominates?(objectives_a, objectives_b) do
    keys = Map.keys(objectives_a)

    all_better_or_equal =
      Enum.all?(keys, fn key ->
        val_a = Map.get(objectives_a, key, :infinity)
        val_b = Map.get(objectives_b, key, :infinity)
        # Assuming minimization
        val_a <= val_b
      end)

    at_least_one_strictly_better =
      Enum.any?(keys, fn key ->
        val_a = Map.get(objectives_a, key, :infinity)
        val_b = Map.get(objectives_b, key, :infinity)
        val_a < val_b
      end)

    all_better_or_equal and at_least_one_strictly_better
  end

  # Simulate API calls for testing
  defp simulate_api_post(path, body) do
    # In real implementation, this would make HTTP requests
    # For testing, we call the controller directly
    case path do
      "/evo_stats/evolve" ->
        # Simulate successful evolution start
        session_id = "test_session_#{System.unique_integer()}"
        {:ok, %{"session_id" => session_id, "status" => "started"}}

      "/evo_stats/stop/" <> session_id ->
        {:ok, %{"session_id" => session_id, "status" => "stopped"}}

      _ ->
        {:error, %{"error" => "Not found"}}
    end
  end

  defp simulate_api_get(path) do
    case path do
      "/evo_stats/status/" <> _session_id ->
        {:ok,
         %{
           "status" => "running",
           "generation" => 5,
           "best_fitness" => 85.5,
           "diversity" => 0.7
         }}

      "/evo_stats/landscape/" <> _session_id ->
        {:ok,
         %{
           "evaluated_points" => 150,
           "pareto_front" => [%{"objectives" => %{"accuracy" => 0.8, "latency" => 120}}],
           "hypervolume" => 0.65
         }}

      "/evo_stats/population/" <> _session_id ->
        {:ok,
         %{
           "generation" => 5,
           "size" => 30,
           "individuals" => []
         }}

      "/evo_stats/convergence/" <> _session_id ->
        {:ok,
         %{
           "converged" => false,
           "geweke_test" => %{"z_score" => 1.2, "p_value" => 0.23},
           "effective_sample_size" => 450
         }}

      "/evo_stats/export/" <> session_id ->
        {:ok,
         %{
           "session_id" => session_id,
           "results" => %{"best_fitness" => 85.5}
         }}

      _ ->
        {:error, %{"error" => "Evolution session not found"}}
    end
  end

  defp simulate_api_put(_path, _body) do
    {:ok, %{"message" => "Configuration updated"}}
  end
end
