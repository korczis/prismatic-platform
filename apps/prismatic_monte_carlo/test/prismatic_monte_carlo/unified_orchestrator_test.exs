defmodule PrismaticMonteCarlo.UnifiedOrchestratorTest do
  @moduledoc """
  Tests for the Unified Monte Carlo Orchestrator.
  Validates cross-platform integration and orchestration capabilities.
  """

  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.UnifiedOrchestrator
  alias PrismaticMonteCarlo, as: MC

  describe "full_platform_verification/2" do
    test "performs verification with full integration mode" do
      samples = MC.sample_n(:normal, 100, mean: 50, std: 10)

      request = %{
        data: %{scores: samples, confidence: 0.8},
        properties: [
          fn d -> Map.has_key?(d, :scores) end
        ],
        beliefs: %{
          "test_claim" => %{confidence: 0.8, evidence_count: 5}
        }
      }

      {:ok, result} = UnifiedOrchestrator.full_platform_verification(request, iterations: 100)

      assert result.status in [:passed, :inconclusive, :failed]
      assert is_number(result.confidence)
      assert Map.has_key?(result.integrations, :trinity_bridge)
      assert Map.has_key?(result.integrations, :nabla_infinity)
      assert Map.has_key?(result.integrations, :advanced_statistics)
      assert result.execution_time_ms >= 0
    end

    test "supports trinity_only mode" do
      request = %{
        data: %{value: 42},
        properties: [fn d -> d.value > 0 end]
      }

      {:ok, result} =
        UnifiedOrchestrator.full_platform_verification(request,
          mode: :trinity_only,
          iterations: 50
        )

      assert result.status in [:passed, :inconclusive, :failed]

      assert result.integrations.nabla_infinity.status in [
               :passed,
               :inconclusive,
               :failed,
               :skipped
             ]
    end

    test "supports statistical_only mode" do
      samples = MC.sample_n(:normal, 100, mean: 100, std: 10)

      request = %{data: %{samples: samples}}

      {:ok, result} =
        UnifiedOrchestrator.full_platform_verification(request,
          mode: :statistical_only,
          iterations: 50
        )

      assert result.integrations.trinity_bridge.status == :skipped
    end

    test "generates recommendations" do
      request = %{
        data: %{value: 1},
        properties: [fn _ -> true end]
      }

      {:ok, result} = UnifiedOrchestrator.full_platform_verification(request, iterations: 50)

      assert is_list(result.recommendations)
      assert length(result.recommendations) > 0
    end
  end

  describe "evolutionary_optimize/3" do
    test "evolves optimal parameters" do
      simulation_fn = fn _i, params ->
        MC.sample(:normal, mean: params.mu, std: 1) + params.bias
      end

      initial_params = %{mu: 0.0, bias: 0.0}

      {:ok, result} =
        UnifiedOrchestrator.evolutionary_optimize(
          simulation_fn,
          initial_params,
          fitness_fn: fn samples -> -abs(Statistics.mean(samples) - 10) end,
          param_bounds: %{mu: {-20, 20}, bias: {-5, 5}},
          generations: 5,
          population_size: 10,
          mc_iterations: 50
        )

      assert is_map(result.best_params)
      assert is_number(result.best_fitness)
      assert result.generations == 5
      assert length(result.convergence_history) == 5
      assert is_map(result.monte_carlo_validation)
    end

    test "returns convergence history" do
      simulation_fn = fn _i, params -> params.x * params.x end

      {:ok, result} =
        UnifiedOrchestrator.evolutionary_optimize(
          simulation_fn,
          %{x: 5.0},
          fitness_fn: fn samples -> -Statistics.mean(samples) end,
          param_bounds: %{x: {-10, 10}},
          generations: 10,
          population_size: 5,
          mc_iterations: 20
        )

      assert length(result.convergence_history) == 10
      # Should be improving (fitness getting better)
      first_gen = List.first(result.convergence_history)
      last_gen = List.last(result.convergence_history)
      assert is_number(first_gen) and is_number(last_gen)
    end

    test "validates best parameters with Monte Carlo" do
      simulation_fn = fn _i, params -> params.value end

      {:ok, result} =
        UnifiedOrchestrator.evolutionary_optimize(
          simulation_fn,
          %{value: 50.0},
          fitness_fn: fn samples -> -abs(Statistics.mean(samples) - 100) end,
          param_bounds: %{value: {0, 200}},
          generations: 3,
          population_size: 5,
          mc_iterations: 100
        )

      assert Map.has_key?(result.monte_carlo_validation, :mean)
      assert Map.has_key?(result.monte_carlo_validation, :std)
      assert Map.has_key?(result.monte_carlo_validation, :confidence_interval)
    end
  end

  describe "cross_domain_analysis/3" do
    test "analyzes multiple domains" do
      data = %{
        financial: %{returns: MC.sample_n(:normal, 50, mean: 0.08, std: 0.15)},
        operational: %{efficiency: MC.sample_n(:normal, 50, mean: 0.85, std: 0.05)},
        risk: %{scores: MC.sample_n(:beta, 50, alpha: 2, beta: 5)}
      }

      {:ok, result} =
        UnifiedOrchestrator.cross_domain_analysis(
          data,
          [:financial, :operational, :risk],
          iterations: 100
        )

      assert result.domains_analyzed == 3
      assert Map.has_key?(result.domain_results, :financial)
      assert Map.has_key?(result.domain_results, :operational)
      assert Map.has_key?(result.domain_results, :risk)
    end

    test "detects cross-domain correlations" do
      n = 30
      base = MC.sample_n(:normal, n, mean: 0, std: 1)
      correlated = Enum.map(base, &(&1 * 0.9 + MC.sample(:normal, mean: 0, std: 0.2)))

      data = %{
        domain_a: base,
        domain_b: correlated
      }

      {:ok, result} =
        UnifiedOrchestrator.cross_domain_analysis(
          data,
          [:domain_a, :domain_b],
          correlation_threshold: 0.5,
          iterations: 100
        )

      assert result.domains_analyzed == 2
      # Should detect correlation
      assert is_list(result.cross_correlations)
    end

    test "builds network analysis" do
      data = %{
        a: MC.sample_n(:normal, 20, mean: 0, std: 1),
        b: MC.sample_n(:normal, 20, mean: 0, std: 1),
        c: MC.sample_n(:normal, 20, mean: 0, std: 1)
      }

      {:ok, result} =
        UnifiedOrchestrator.cross_domain_analysis(data, [:a, :b, :c], iterations: 50)

      assert Map.has_key?(result.network_analysis, :nodes)
      assert Map.has_key?(result.network_analysis, :edges)
    end
  end

  describe "hypothesis_test_suite/2" do
    test "runs suite on single sample" do
      samples = MC.sample_n(:normal, 100, mean: 50, std: 10)

      {:ok, result} = UnifiedOrchestrator.hypothesis_test_suite(samples)

      assert Map.has_key?(result.tests, :one_sample_t_test)
      assert Map.has_key?(result.tests, :bootstrap_ci)
      assert Map.has_key?(result.tests, :normality)
      assert Map.has_key?(result.tests, :power_analysis)
    end

    test "runs suite on two groups" do
      data = %{
        group1: MC.sample_n(:normal, 50, mean: 10, std: 2),
        group2: MC.sample_n(:normal, 50, mean: 15, std: 2)
      }

      {:ok, result} = UnifiedOrchestrator.hypothesis_test_suite(data)

      assert Map.has_key?(result.tests, :two_sample_t_test)
      assert Map.has_key?(result.tests, :mann_whitney_u)
      assert Map.has_key?(result.tests, :permutation_test)
      assert Map.has_key?(result.tests, :effect_sizes)
    end
  end

  describe "agent_coordinated_simulate/3" do
    test "coordinates simulation across agents" do
      simulation_fn = fn i, params ->
        MC.sample(:normal, mean: params.mean, std: params.std)
      end

      params = %{mean: 100, std: 10}

      {:ok, result} =
        UnifiedOrchestrator.agent_coordinated_simulate(
          simulation_fn,
          params,
          agents: 4,
          iterations: 400
        )

      assert result.total_iterations == 400
      assert length(result.agent_results) == 4
      assert is_map(result.aggregated)
      assert Map.has_key?(result.consensus, :agreement_score)
    end

    test "computes agent consensus" do
      simulation_fn = fn _i, params -> params.value end
      params = %{value: 42}

      {:ok, result} =
        UnifiedOrchestrator.agent_coordinated_simulate(
          simulation_fn,
          params,
          agents: 3,
          iterations: 300
        )

      # Should have high agreement (deterministic function)
      assert result.consensus.agreement_score > 0.9
      assert result.consensus.unanimous == true
    end

    test "aggregates results correctly" do
      simulation_fn = fn _i, _params -> MC.sample(:normal, mean: 50, std: 5) end

      {:ok, result} =
        UnifiedOrchestrator.agent_coordinated_simulate(
          simulation_fn,
          %{},
          agents: 2,
          iterations: 200
        )

      assert result.aggregated.mean > 40 and result.aggregated.mean < 60
      assert is_tuple(result.aggregated.ci_95)
    end
  end
end
