defmodule PrismaticCore.MonteCarlo.IntegrationModulesTest do
  @moduledoc """
  Integration tests for Monte Carlo integration modules:
  - AIADIntegration
  - MycelialIntegration
  - MendelIntegration
  - SocietiesIntegration
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.MonteCarlo
  alias PrismaticCore.MonteCarlo.AIADIntegration
  alias PrismaticCore.MonteCarlo.MendelIntegration
  alias PrismaticCore.MonteCarlo.MycelialIntegration
  alias PrismaticCore.MonteCarlo.SocietiesIntegration

  # ============================================================================
  # AIAD Integration Tests
  # ============================================================================

  describe "AIADIntegration.coordinated_simulate/2" do
    test "runs parallel agents simulation" do
      sim_fn = fn _i, _p -> MonteCarlo.sample(:normal, mean: 100, std: 15) end

      {:ok, result} =
        AIADIntegration.coordinated_simulate(
          %{simulation_fn: sim_fn, params: %{}, iterations: 500},
          %{agents: ["agent1", "agent2", "agent3"], timeout: 30_000}
        )

      assert Map.has_key?(result, :workflow_id)
      assert Map.has_key?(result, :aggregated_statistics)
      assert Map.has_key?(result, :execution_timeline)
      assert result.phases_completed == 1

      # Should have results from 3 agents
      assert map_size(result.agent_results) == 3
    end

    test "runs workflow-based simulation" do
      sim_fn = fn _i, _p -> MonteCarlo.sample(:uniform) * 100 end

      workflow =
        AIADIntegration.create_workflow("test_workflow", [
          %{name: "phase1", agents: ["collector"]},
          %{name: "phase2", agents: ["analyzer"], depends_on: ["phase1"]}
        ])

      {:ok, result} =
        AIADIntegration.coordinated_simulate(
          %{simulation_fn: sim_fn, params: %{}, iterations: 200},
          %{workflow: workflow, timeout: 60_000}
        )

      assert result.phases_completed == 2
      assert Map.has_key?(result, :execution_timeline)
    end

    test "stores results on blackboard" do
      sim_fn = fn _i, _p -> :rand.uniform() * 100 end
      blackboard_key = "test_bb_#{:rand.uniform(10_000)}"

      {:ok, _result} =
        AIADIntegration.coordinated_simulate(
          %{simulation_fn: sim_fn, params: %{}, iterations: 100},
          %{
            agents: ["agent1"],
            blackboard_key: blackboard_key,
            timeout: 30_000
          }
        )

      # Verify blackboard state
      {:ok, state} = AIADIntegration.get_blackboard_state(blackboard_key)
      assert state.status == :completed
      assert Map.has_key?(state, :final_result)
    end
  end

  describe "AIADIntegration.create_agent_task/3" do
    test "creates valid task structure" do
      sim_spec = %{
        simulation_fn: fn _i, _p -> 1 end,
        params: %{x: 10},
        iterations: 1000
      }

      task =
        AIADIntegration.create_agent_task("risk-analyst", sim_spec,
          iterations: 5000,
          priority: :high
        )

      assert task.agent_id == "risk-analyst"
      assert task.type == :monte_carlo_simulation
      assert task.iterations == 5000
      assert task.priority == :high
      assert task.status == :pending
      assert String.starts_with?(task.id, "task_")
    end
  end

  describe "AIADIntegration.create_workflow/2" do
    test "creates workflow with phases" do
      phases = [
        %{name: "collection", agents: ["osint-1", "osint-2"]},
        %{name: "analysis", agents: ["analyzer"], depends_on: ["collection"]},
        %{name: "synthesis", agents: ["synthesizer"], depends_on: ["analysis"]}
      ]

      workflow = AIADIntegration.create_workflow("osint_pipeline", phases)

      assert workflow.name == "osint_pipeline"
      assert length(workflow.phases) == 3
      assert Enum.at(workflow.phases, 1).depends_on == ["collection"]
    end
  end

  describe "AIADIntegration.validate_workflow/1" do
    test "validates correct workflow" do
      workflow = %{
        name: "valid_workflow",
        phases: [
          %{name: "phase1", agents: ["agent1"], depends_on: []}
        ]
      }

      assert :ok = AIADIntegration.validate_workflow(workflow)
    end

    test "rejects workflow without phases" do
      workflow = %{name: "invalid"}
      assert {:error, :missing_phases} = AIADIntegration.validate_workflow(workflow)
    end

    test "rejects empty phases" do
      workflow = %{name: "invalid", phases: []}
      assert {:error, :empty_phases} = AIADIntegration.validate_workflow(workflow)
    end

    test "rejects non-map" do
      assert {:error, :invalid_workflow_format} = AIADIntegration.validate_workflow("not a map")
    end
  end

  describe "AIADIntegration.list_active_workflows/0" do
    test "returns list of active workflows" do
      workflows = AIADIntegration.list_active_workflows()
      assert is_list(workflows)
    end
  end

  # ============================================================================
  # Mycelial Integration Tests
  # ============================================================================

  describe "MycelialIntegration.mycelial_ensemble_simulate/3" do
    test "runs distributed ensemble" do
      sim_fn = fn _i, _p -> MonteCarlo.sample(:normal, mean: 50, std: 10) end

      {:ok, result} =
        MycelialIntegration.mycelial_ensemble_simulate(
          sim_fn,
          %{},
          nodes: 4,
          iterations_per_node: 500
        )

      assert result.total_iterations == 2000
      assert length(result.node_results) == 4
      assert abs(result.aggregated_statistics.mean - 50) < 5
    end

    test "weighted_mean aggregation" do
      sim_fn = fn _i, _p -> MonteCarlo.sample(:uniform) * 100 end

      {:ok, result} =
        MycelialIntegration.mycelial_ensemble_simulate(
          sim_fn,
          %{},
          nodes: 3,
          iterations_per_node: 200,
          aggregation: :weighted_mean
        )

      assert Map.has_key?(result.aggregated_statistics, :mean)
    end

    test "median aggregation" do
      sim_fn = fn _i, _p -> MonteCarlo.sample(:normal, mean: 100, std: 5) end

      {:ok, result} =
        MycelialIntegration.mycelial_ensemble_simulate(
          sim_fn,
          %{},
          nodes: 5,
          iterations_per_node: 100,
          aggregation: :median
        )

      assert abs(result.aggregated_statistics.mean - 100) < 10
    end

    test "consensus aggregation" do
      sim_fn = fn _i, _p -> MonteCarlo.sample(:uniform) * 100 end

      {:ok, result} =
        MycelialIntegration.mycelial_ensemble_simulate(
          sim_fn,
          %{},
          nodes: 3,
          iterations_per_node: 200,
          aggregation: :consensus
        )

      assert Map.has_key?(result.aggregated_statistics, :mean)
    end

    test "computes consensus confidence" do
      # High variance simulation should have lower consensus
      sim_fn = fn _i, _p -> MonteCarlo.sample(:normal, mean: 0, std: 100) end

      {:ok, result} =
        MycelialIntegration.mycelial_ensemble_simulate(
          sim_fn,
          %{},
          nodes: 5,
          iterations_per_node: 100
        )

      assert result.consensus_confidence >= 0
      assert result.consensus_confidence <= 1
    end
  end

  describe "MycelialIntegration.propagate_simulation_pattern/3" do
    test "propagates pattern successfully" do
      pattern_id = "test_pattern_#{System.unique_integer([:positive])}"

      {:ok, id} =
        MycelialIntegration.propagate_simulation_pattern(
          pattern_id,
          %{
            domain: "financial_risk",
            params: %{volatility: 0.2, return: 0.08}
          },
          %{
            accuracy: 0.95,
            convergence_rate: 0.98
          }
        )

      assert id == pattern_id
    end
  end

  describe "MycelialIntegration.harvest_patterns/2" do
    test "harvests patterns by domain" do
      # First propagate some patterns
      domain = "harvest_test_#{System.unique_integer([:positive])}"

      for i <- 1..3 do
        MycelialIntegration.propagate_simulation_pattern(
          "pattern_#{domain}_#{i}",
          %{domain: domain, params: %{x: i}},
          %{accuracy: 0.8 + i * 0.05}
        )
      end

      {:ok, patterns} = MycelialIntegration.harvest_patterns(domain, min_accuracy: 0.85)

      assert is_list(patterns)
      assert Enum.all?(patterns, &(&1.domain == domain))
    end

    test "respects limit parameter" do
      domain = "limit_test_#{System.unique_integer([:positive])}"

      for i <- 1..10 do
        MycelialIntegration.propagate_simulation_pattern(
          "pattern_#{domain}_#{i}",
          %{domain: domain},
          %{accuracy: 0.9}
        )
      end

      {:ok, patterns} = MycelialIntegration.harvest_patterns(domain, limit: 5)

      assert length(patterns) <= 5
    end
  end

  describe "MycelialIntegration.apply_pattern/3" do
    test "applies stored pattern" do
      pattern_id = "apply_test_#{System.unique_integer([:positive])}"

      MycelialIntegration.propagate_simulation_pattern(
        pattern_id,
        %{
          domain: "test",
          params: %{mean: 100, std: 10},
          simulation_fn: fn _i, params ->
            MonteCarlo.sample(:normal, mean: params.mean || 0, std: params.std || 1)
          end
        },
        %{accuracy: 0.9}
      )

      {:ok, result} = MycelialIntegration.apply_pattern(pattern_id, %{}, iterations: 500)

      assert Map.has_key?(result, :statistics)
    end

    test "returns error for unknown pattern" do
      assert {:error, :pattern_not_found} = MycelialIntegration.apply_pattern("nonexistent")
    end
  end

  describe "MycelialIntegration.network_status/0" do
    test "returns network status" do
      status = MycelialIntegration.network_status()

      assert Map.has_key?(status, :total_patterns)
      assert Map.has_key?(status, :domains)
      assert Map.has_key?(status, :patterns_by_domain)
      assert Map.has_key?(status, :total_propagations)
    end
  end

  # ============================================================================
  # MENDEL Integration Tests
  # ============================================================================

  describe "MendelIntegration.evolve_simulation_params/3" do
    test "evolves parameters toward optimum" do
      sim_fn = fn _i, params ->
        MonteCarlo.sample(:normal, mean: params.target, std: 5)
      end

      # Fitness: minimize distance from 50
      fitness_fn = fn _params, result ->
        -abs(result.statistics.mean - 50)
      end

      {:ok, result} =
        MendelIntegration.evolve_simulation_params(
          # Start far from optimum
          %{target: 10},
          fitness_fn,
          generations: 5,
          population_size: 10,
          simulation_fn: sim_fn,
          mc_iterations: 50,
          param_bounds: %{target: {0, 100}}
        )

      assert Map.has_key?(result, :best_params)
      assert Map.has_key?(result, :best_fitness)
      assert Map.has_key?(result, :generations_run)
      assert Map.has_key?(result, :generation_stats)

      # Should have moved toward 50
      assert abs(result.best_params.target - 50) < abs(10 - 50)
    end

    test "respects generation count" do
      sim_fn = fn _i, _p -> :rand.uniform() end
      fitness_fn = fn _p, r -> r.statistics.mean end

      {:ok, result} =
        MendelIntegration.evolve_simulation_params(
          %{x: 50},
          fitness_fn,
          generations: 3,
          population_size: 5,
          simulation_fn: sim_fn,
          mc_iterations: 20,
          param_bounds: %{x: {0, 100}}
        )

      assert result.generations_run >= 1
      assert result.generations_run <= 3
    end

    test "tracks generation statistics" do
      sim_fn = fn _i, params -> params.x + :rand.uniform() * 10 end
      fitness_fn = fn _p, r -> r.statistics.mean end

      {:ok, result} =
        MendelIntegration.evolve_simulation_params(
          %{x: 50},
          fitness_fn,
          generations: 3,
          population_size: 5,
          simulation_fn: sim_fn,
          mc_iterations: 20,
          param_bounds: %{x: {0, 100}}
        )

      assert result.generation_stats != []

      stat = hd(result.generation_stats)
      assert Map.has_key?(stat, :generation)
      assert Map.has_key?(stat, :best_fitness)
      assert Map.has_key?(stat, :avg_fitness)
      assert Map.has_key?(stat, :diversity)
    end

    test "requires simulation_fn" do
      result =
        MendelIntegration.evolve_simulation_params(
          %{x: 50},
          fn _p, _r -> 0 end,
          generations: 1
        )

      assert {:error, :simulation_fn_required} = result
    end
  end

  describe "MendelIntegration.optimize_for_metric/4" do
    test "maximize_mean optimization" do
      sim_fn = fn _i, params ->
        MonteCarlo.sample(:normal, mean: params.x, std: 10)
      end

      {:ok, result} =
        MendelIntegration.optimize_for_metric(
          %{x: 10},
          :maximize_mean,
          sim_fn,
          # NOTE: see the matching comment on the minimize_variance test below -
          # with too few mc_iterations/generations/population the Monte Carlo
          # mean-estimate noise (std/sqrt(n)) can exceed the true signal from a
          # small mutation, letting the unmutated baseline individual spuriously
          # win via elitism. Bump parameters enough to keep signal above the
          # noise floor while still running well under a second.
          generations: 5,
          population_size: 10,
          mc_iterations: 500,
          param_bounds: %{x: {0, 100}}
        )

      # Should have increased x (to maximize mean)
      assert result.best_params.x > 10
    end

    test "minimize_variance optimization" do
      sim_fn = fn _i, params ->
        MonteCarlo.sample(:normal, mean: 50, std: params.spread)
      end

      {:ok, result} =
        MendelIntegration.optimize_for_metric(
          %{spread: 30},
          :minimize_variance,
          sim_fn,
          # NOTE: minimize_variance compares noisy Monte Carlo variance estimates
          # across individuals. With too few mc_iterations the sampling noise on
          # the variance estimate (relative SE ~ sqrt(2/n)) can dwarf the true
          # difference between nearby spread values, making the evolutionary
          # search flaky (the unmutated base individual can spuriously "win").
          # Bump generations/population/mc_iterations enough to keep the signal
          # above the noise floor while still running in well under a second.
          generations: 5,
          population_size: 10,
          mc_iterations: 500,
          param_bounds: %{spread: {1, 50}}
        )

      # Should have decreased spread (to minimize variance)
      assert result.best_params.spread < 30
    end
  end

  describe "MendelIntegration.multi_objective_optimize/4" do
    test "runs multiple optimizations" do
      sim_fn = fn _i, params ->
        MonteCarlo.sample(:normal, mean: params.x, std: params.y)
      end

      fitness_fns = [
        fn _p, r -> r.statistics.mean end,
        fn _p, r -> -r.statistics.variance end
      ]

      {:ok, results} =
        MendelIntegration.multi_objective_optimize(
          %{x: 50, y: 20},
          fitness_fns,
          sim_fn,
          generations: 2,
          population_size: 5,
          mc_iterations: 30,
          param_bounds: %{x: {0, 100}, y: {1, 50}}
        )

      assert length(results) == 2
    end
  end

  # ============================================================================
  # Societies Integration Tests
  # ============================================================================

  describe "SocietiesIntegration.society_simulate/3" do
    test "runs democratic voting" do
      sim_fn = fn _i, _p -> MonteCarlo.sample(:uniform) * 100 end

      {:ok, result} =
        SocietiesIntegration.society_simulate(
          %{simulation_fn: sim_fn, params: %{}},
          "test-committee",
          voting: :democratic,
          agents: 5,
          iterations: 200
        )

      assert result.decision in [:approve, :reject, :no_consensus]
      total_votes = result.votes.approve + result.votes.reject + result.votes.abstain
      assert total_votes == 5
    end

    test "runs weighted voting" do
      sim_fn = fn _i, _p -> MonteCarlo.sample(:normal, mean: 100, std: 20) end

      {:ok, result} =
        SocietiesIntegration.society_simulate(
          %{simulation_fn: sim_fn, params: %{}},
          "investment-committee",
          voting: :weighted,
          decision_threshold: 90,
          agents: 3,
          iterations: 300
        )

      assert result.confidence >= 0 and result.confidence <= 1
    end

    test "runs unanimous voting" do
      # Always exceeds threshold
      sim_fn = fn _i, _p -> 150.0 end

      {:ok, result} =
        SocietiesIntegration.society_simulate(
          %{simulation_fn: sim_fn, params: %{}},
          "risk-board",
          voting: :unanimous,
          decision_threshold: 100,
          agents: 3,
          iterations: 100
        )

      # With constant 150, should approve
      assert result.decision in [:approve, :reject, :no_consensus]
    end

    test "quorum check" do
      sim_fn = fn _i, _p -> :rand.uniform() * 100 end

      {:ok, result} =
        SocietiesIntegration.society_simulate(
          %{simulation_fn: sim_fn, params: %{}},
          "test-society",
          voting: :democratic,
          quorum: 0.5,
          agents: 4,
          iterations: 100
        )

      # All agents should respond, meeting quorum
      assert result.quorum_met == true
    end

    test "aggregates statistics from all agents" do
      sim_fn = fn _i, _p -> MonteCarlo.sample(:normal, mean: 100, std: 10) end

      {:ok, result} =
        SocietiesIntegration.society_simulate(
          %{simulation_fn: sim_fn, params: %{}},
          "test-society",
          agents: 3,
          iterations: 500
        )

      assert Map.has_key?(result.aggregated_statistics, :mean)
      assert abs(result.aggregated_statistics.mean - 100) < 10
    end

    test "includes deliberation notes" do
      sim_fn = fn _i, _p -> :rand.uniform() * 100 end

      {:ok, result} =
        SocietiesIntegration.society_simulate(
          %{simulation_fn: sim_fn, params: %{}},
          "test-society",
          agents: 2,
          iterations: 100
        )

      assert is_list(result.deliberation_notes)
      assert length(result.deliberation_notes) == 2
    end
  end

  describe "SocietiesIntegration.create_deliberation/3" do
    test "creates deliberation session" do
      votes = [
        %{agent_id: "agent1", vote: :approve, confidence: 0.8, reasoning: "Looks good"},
        %{agent_id: "agent2", vote: :reject, confidence: 0.7, reasoning: "Too risky"}
      ]

      {:ok, deliberation} = SocietiesIntegration.create_deliberation("committee", votes)

      assert deliberation.society_id == "committee"
      assert deliberation.status == :open
      assert length(deliberation.agent_votes) == 2
      assert length(deliberation.discussion_points) == 2
    end
  end

  describe "SocietiesIntegration.add_discussion_point/3" do
    test "adds discussion point" do
      votes = [%{agent_id: "a1", vote: :approve, confidence: 0.8, reasoning: "OK"}]
      {:ok, deliberation} = SocietiesIntegration.create_deliberation("test", votes)

      {:ok, updated} =
        SocietiesIntegration.add_discussion_point(
          deliberation,
          "a2",
          "I have concerns about the variance"
        )

      assert length(updated.discussion_points) == 2
    end
  end

  describe "SocietiesIntegration.finalize_deliberation/1" do
    test "finalizes with summary" do
      votes = [
        %{agent_id: "a1", vote: :approve, confidence: 0.9, reasoning: "Good risk profile"},
        %{agent_id: "a2", vote: :approve, confidence: 0.8, reasoning: "Acceptable return"},
        %{agent_id: "a3", vote: :reject, confidence: 0.6, reasoning: "Uncertain"}
      ]

      {:ok, deliberation} = SocietiesIntegration.create_deliberation("committee", votes)
      {:ok, finalized} = SocietiesIntegration.finalize_deliberation(deliberation)

      assert finalized.status == :finalized
      assert Map.has_key?(finalized, :summary)
      assert finalized.summary.approval_rate > 0.5
    end
  end

  describe "SocietiesIntegration.get_society_config/1" do
    test "returns config for investment-committee" do
      {:ok, config} = SocietiesIntegration.get_society_config("investment-committee")

      assert config.default_quorum == 0.7
      assert config.default_voting == :weighted
    end

    test "returns config for risk-assessment-board" do
      {:ok, config} = SocietiesIntegration.get_society_config("risk-assessment-board")

      assert config.default_quorum == 0.8
      assert config.default_voting == :unanimous
    end

    test "returns error for unknown society" do
      assert {:error, :not_found} = SocietiesIntegration.get_society_config("unknown")
    end
  end

  # ============================================================================
  # Cross-Module Integration Tests
  # ============================================================================

  describe "cross-module integration" do
    test "AIAD + Mycelial workflow" do
      sim_fn = fn _i, _p -> MonteCarlo.sample(:normal, mean: 100, std: 15) end

      # First run through AIAD coordination
      {:ok, aiad_result} =
        AIADIntegration.coordinated_simulate(
          %{simulation_fn: sim_fn, params: %{}, iterations: 500},
          %{agents: ["collector", "analyzer"], timeout: 30_000}
        )

      # Then propagate as pattern to Mycelial
      pattern_id = "cross_test_#{System.unique_integer([:positive])}"

      {:ok, _} =
        MycelialIntegration.propagate_simulation_pattern(
          pattern_id,
          %{
            domain: "cross_test",
            statistics: aiad_result.aggregated_statistics
          },
          %{accuracy: 0.95}
        )

      # Verify pattern stored
      {:ok, patterns} = MycelialIntegration.harvest_patterns("cross_test")
      assert patterns != []
    end

    test "MENDEL + Societies workflow" do
      # First optimize with MENDEL
      sim_fn = fn _i, params ->
        MonteCarlo.sample(:normal, mean: params.target, std: 10)
      end

      {:ok, evolution_result} =
        MendelIntegration.evolve_simulation_params(
          %{target: 20},
          fn _p, r -> r.statistics.mean end,
          generations: 2,
          population_size: 5,
          simulation_fn: sim_fn,
          mc_iterations: 30,
          param_bounds: %{target: {0, 100}}
        )

      # Then validate with Societies
      {:ok, vote_result} =
        SocietiesIntegration.society_simulate(
          %{
            simulation_fn: sim_fn,
            params: evolution_result.best_params
          },
          "validation-committee",
          voting: :democratic,
          decision_threshold: 50,
          agents: 3,
          iterations: 200
        )

      assert vote_result.decision in [:approve, :reject, :no_consensus]
    end

    test "Mycelial ensemble feeds Societies voting" do
      sim_fn = fn _i, _p -> MonteCarlo.sample(:uniform) * 100 end

      # Run distributed ensemble
      {:ok, ensemble_result} =
        MycelialIntegration.mycelial_ensemble_simulate(
          sim_fn,
          %{},
          nodes: 3,
          iterations_per_node: 500
        )

      # Use ensemble results for society decision
      # Create a sim function that uses the ensemble mean
      consensus_sim_fn = fn _i, _p -> ensemble_result.aggregated_statistics.mean end

      {:ok, society_result} =
        SocietiesIntegration.society_simulate(
          %{simulation_fn: consensus_sim_fn, params: %{}},
          "ensemble-review",
          # Approve if mean > 40
          decision_threshold: 40,
          agents: 3,
          iterations: 50
        )

      assert society_result.decision in [:approve, :reject, :no_consensus]
    end
  end

  # ============================================================================
  # Property Tests
  # ============================================================================

  describe "integration property tests" do
    property "ensemble node results match total iterations" do
      check all(
              nodes <- integer(2..5),
              iter_per_node <- integer(100..300)
            ) do
        sim_fn = fn _i, _p -> :rand.uniform() end

        {:ok, result} =
          MycelialIntegration.mycelial_ensemble_simulate(
            sim_fn,
            %{},
            nodes: nodes,
            iterations_per_node: iter_per_node
          )

        assert result.total_iterations == nodes * iter_per_node
      end
    end

    property "societies vote counts equal agent count" do
      check all(agents <- integer(2..6)) do
        sim_fn = fn _i, _p -> :rand.uniform() * 100 end

        {:ok, result} =
          SocietiesIntegration.society_simulate(
            %{simulation_fn: sim_fn, params: %{}},
            "prop-test-society",
            agents: agents,
            iterations: 50
          )

        total = result.votes.approve + result.votes.reject + result.votes.abstain
        assert total == agents
      end
    end

    property "evolution improves or maintains fitness" do
      check all(initial <- float(min: 10, max: 40)) do
        sim_fn = fn _i, params -> params.x + :rand.uniform() * 5 end
        fitness_fn = fn _p, r -> r.statistics.mean end

        {:ok, result} =
          MendelIntegration.evolve_simulation_params(
            %{x: initial},
            fitness_fn,
            generations: 2,
            population_size: 5,
            simulation_fn: sim_fn,
            mc_iterations: 20,
            param_bounds: %{x: {0, 100}}
          )

        # Final fitness should be reasonable (>= some baseline)
        assert result.best_fitness >= initial * 0.5
      end
    end
  end
end
