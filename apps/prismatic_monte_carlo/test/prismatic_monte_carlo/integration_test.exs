defmodule PrismaticMonteCarlo.IntegrationTest do
  use ExUnit.Case, async: false

  alias PrismaticMonteCarlo, as: MonteCarlo

  alias PrismaticMonteCarlo.{
    MendelIntegration,
    MycelialIntegration,
    SocietiesIntegration,
    AIADIntegration
  }

  @moduletag :integration

  describe "MENDEL integration" do
    test "evolves parameters to improve fitness" do
      sim_fn = fn _i, params ->
        MonteCarlo.sample(:normal, mean: params.target, std: params.noise)
      end

      # Fitness: closer to 100 is better
      fitness_fn = fn _params, result ->
        -abs(result.statistics.mean - 100)
      end

      {:ok, result} =
        MendelIntegration.evolve_simulation_params(
          %{target: 50, noise: 10},
          fitness_fn,
          generations: 5,
          population_size: 10,
          simulation_fn: sim_fn,
          mc_iterations: 100,
          param_bounds: %{target: {0, 200}, noise: {1, 50}}
        )

      assert result.generations_run > 0
      assert result.best_fitness != nil
      # Evolved target should be closer to 100
      assert result.best_params.target > 50
    end

    test "optimize_for_metric works" do
      sim_fn = fn _i, params ->
        MonteCarlo.sample(:normal, mean: params.return, std: params.vol) * 100
      end

      {:ok, result} =
        MendelIntegration.optimize_for_metric(
          %{return: 0.05, vol: 0.2, risk_free: 0.02},
          :maximize_sharpe,
          sim_fn,
          generations: 3,
          population_size: 5,
          mc_iterations: 100
        )

      assert result.best_fitness > 0
    end
  end

  describe "Mycelial integration" do
    test "ensemble simulation aggregates results" do
      sim_fn = fn _i, params ->
        MonteCarlo.sample(:normal, mean: params.mean, std: params.std)
      end

      {:ok, result} =
        MycelialIntegration.mycelial_ensemble_simulate(
          sim_fn,
          %{mean: 50, std: 10},
          nodes: 3,
          iterations_per_node: 500
        )

      assert result.total_iterations == 1500
      assert length(result.node_results) == 3
      assert result.consensus_confidence >= 0 and result.consensus_confidence <= 1
      assert_in_delta result.aggregated_statistics.mean, 50, 10
    end

    test "pattern propagation and harvesting" do
      pattern_id = "test_pattern_#{System.unique_integer([:positive])}"

      {:ok, ^pattern_id} =
        MycelialIntegration.propagate_simulation_pattern(
          pattern_id,
          %{domain: "test", params: %{a: 1}},
          %{accuracy: 0.95}
        )

      {:ok, patterns} = MycelialIntegration.harvest_patterns("test", min_accuracy: 0.9)

      assert Enum.any?(patterns, &(&1.id == pattern_id))
    end

    test "network status reports correctly" do
      status = MycelialIntegration.network_status()

      assert is_integer(status.total_patterns)
      assert is_list(status.domains)
      assert is_map(status.patterns_by_domain)
    end
  end

  describe "Societies integration" do
    test "society simulation reaches consensus" do
      sim_fn = fn _i, params ->
        params.base + MonteCarlo.sample(:normal, mean: 0, std: params.noise)
      end

      {:ok, result} =
        SocietiesIntegration.society_simulate(
          %{simulation_fn: sim_fn, params: %{base: 100, noise: 5}},
          "test-society",
          voting: :democratic,
          quorum: 0.5,
          agents: 3,
          iterations: 200
        )

      assert result.decision in [:approve, :reject, :no_consensus]
      assert result.quorum_met == true
      assert length(result.agent_votes) == 3
      assert is_list(result.deliberation_notes)
    end

    test "weighted voting uses confidence" do
      sim_fn = fn _i, _params -> MonteCarlo.sample(:normal, mean: 110, std: 5) end

      {:ok, result} =
        SocietiesIntegration.society_simulate(
          %{simulation_fn: sim_fn, params: %{}},
          "investment-committee",
          voting: :weighted,
          decision_threshold: 100,
          agents: 5,
          iterations: 300
        )

      assert result.confidence > 0
      assert Map.has_key?(result.votes, :approve)
    end

    test "deliberation workflow" do
      agent_votes = [
        %{
          agent_id: "a1",
          vote: :approve,
          confidence: 0.8,
          reasoning: "Good",
          simulation_result: %{samples: [], statistics: %{mean: 100}}
        },
        %{
          agent_id: "a2",
          vote: :reject,
          confidence: 0.6,
          reasoning: "Risk",
          simulation_result: %{samples: [], statistics: %{mean: 90}}
        }
      ]

      {:ok, delib} = SocietiesIntegration.create_deliberation("test", agent_votes)
      assert delib.status == :open

      {:ok, delib} = SocietiesIntegration.add_discussion_point(delib, "a1", "Additional point")
      assert length(delib.discussion_points) == 3

      {:ok, final} = SocietiesIntegration.finalize_deliberation(delib)
      assert final.status == :finalized
      assert Map.has_key?(final, :summary)
    end
  end

  describe "AIAD integration" do
    test "coordinated simulation with workflow" do
      sim_fn = fn _i, params ->
        MonteCarlo.sample(:normal, mean: params.mean, std: 10)
      end

      workflow =
        AIADIntegration.create_workflow("test_workflow", [
          %{name: "phase1", agents: ["agent1", "agent2"]},
          %{name: "phase2", agents: ["agent3"]}
        ])

      {:ok, result} =
        AIADIntegration.coordinated_simulate(
          %{simulation_fn: sim_fn, params: %{mean: 50}, iterations: 200},
          %{workflow: workflow, timeout: 30_000}
        )

      assert result.workflow_id != nil
      assert result.phases_completed == 2
      assert map_size(result.agent_results) == 3
      assert is_list(result.execution_timeline)
    end

    test "parallel agents without workflow" do
      sim_fn = fn _i, _params -> :rand.uniform() * 100 end

      {:ok, result} =
        AIADIntegration.coordinated_simulate(
          %{simulation_fn: sim_fn, params: %{}, iterations: 200},
          %{agents: ["a1", "a2", "a3"], timeout: 10_000}
        )

      assert map_size(result.agent_results) == 3
    end

    test "blackboard state management" do
      sim_fn = fn _i, _params -> :rand.uniform() end

      {:ok, result} =
        AIADIntegration.coordinated_simulate(
          %{simulation_fn: sim_fn, params: %{}, iterations: 100},
          %{agents: ["test_agent"], blackboard_key: "test_bb_key", timeout: 10_000}
        )

      {:ok, bb_state} = AIADIntegration.get_blackboard_state("test_bb_key")
      assert bb_state.status == :completed
    end

    test "workflow validation" do
      valid_workflow = %{name: "test", phases: [%{name: "p1", agents: ["a1"], depends_on: []}]}
      assert :ok = AIADIntegration.validate_workflow(valid_workflow)

      invalid_workflow = %{name: "test"}
      assert {:error, _} = AIADIntegration.validate_workflow(invalid_workflow)
    end
  end

  describe "cross-integration" do
    test "MENDEL + Mycelial: evolved params propagate" do
      sim_fn = fn _i, params ->
        MonteCarlo.sample(:normal, mean: params.mean, std: 5)
      end

      # Evolve params
      fitness_fn = fn _params, result -> -abs(result.statistics.mean - 75) end

      {:ok, evolved} =
        MendelIntegration.evolve_simulation_params(
          %{mean: 50},
          fitness_fn,
          generations: 3,
          population_size: 5,
          simulation_fn: sim_fn,
          mc_iterations: 100,
          param_bounds: %{mean: {0, 150}}
        )

      # Propagate evolved pattern
      pattern_id = "evolved_#{System.unique_integer([:positive])}"

      {:ok, ^pattern_id} =
        MycelialIntegration.propagate_simulation_pattern(
          pattern_id,
          %{domain: "evolved_test", params: evolved.best_params},
          %{fitness: evolved.best_fitness, generations: evolved.generations_run}
        )

      # Harvest and verify
      {:ok, patterns} = MycelialIntegration.harvest_patterns("evolved_test")
      pattern = Enum.find(patterns, &(&1.id == pattern_id))
      assert pattern != nil
      assert pattern.success_metrics.fitness == evolved.best_fitness
    end

    test "Societies + AIAD: coordinated consensus" do
      sim_fn = fn _i, params ->
        MonteCarlo.sample(:normal, mean: params.target, std: 10)
      end

      # Run coordinated simulation
      {:ok, coord_result} =
        AIADIntegration.coordinated_simulate(
          %{simulation_fn: sim_fn, params: %{target: 100}, iterations: 300},
          %{agents: ["analyst1", "analyst2"], timeout: 15_000}
        )

      # Use results for society voting
      {:ok, society_result} =
        SocietiesIntegration.society_simulate(
          %{simulation_fn: sim_fn, params: %{target: 100}},
          "decision-board",
          voting: :weighted,
          decision_threshold: 95,
          agents: 3,
          iterations: 300
        )

      assert coord_result.aggregated_statistics.mean > 0
      assert society_result.decision in [:approve, :reject, :no_consensus]
    end
  end
end
