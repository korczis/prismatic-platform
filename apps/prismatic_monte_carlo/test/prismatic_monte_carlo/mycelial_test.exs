defmodule PrismaticMonteCarlo.MycelialTest do
  @moduledoc """
  Tests for the Mycelial Monte Carlo integration module.

  These tests verify:
  - Pattern creation and validation
  - Spore lifecycle (sporulate, germinate, dormant, awaken)
  - Network propagation
  - Distributed sampling
  - Consensus risk metrics
  - Network status and health
  """

  use ExUnit.Case, async: false

  alias PrismaticMonteCarlo.Mycelial

  # Clean up ETS tables before each test
  setup do
    tables = [
      :mycelial_mc_active_spores,
      :mycelial_mc_dormant_spores,
      :mycelial_mc_propagations
    ]

    Enum.each(tables, fn table ->
      if :ets.whereis(table) != :undefined do
        :ets.delete_all_objects(table)
      end
    end)

    :ok
  end

  # ===========================================================================
  # Pattern Creation Tests
  # ===========================================================================

  describe "create_distribution_pattern/3" do
    test "creates a normal distribution pattern with default options" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 100, std: 15)

      assert pattern.type == :distribution
      assert pattern.config.distribution == :normal
      assert pattern.config.params.mean == 100
      assert pattern.config.params.std == 15
      assert pattern.metadata.distribution_type == :continuous
      assert pattern.metadata.domain == "general"
      assert pattern.metadata.version == "1.0.0"
    end

    test "creates a beta distribution pattern with custom options" do
      pattern =
        Mycelial.create_distribution_pattern(:beta, [alpha: 2, beta: 5],
          domain: "risk_modeling",
          tags: ["financial", "probability"],
          version: "2.0.0"
        )

      assert pattern.type == :distribution
      assert pattern.config.distribution == :beta
      assert pattern.config.params.alpha == 2
      assert pattern.config.params.beta == 5
      assert pattern.metadata.domain == "risk_modeling"
      assert pattern.metadata.tags == ["financial", "probability"]
      assert pattern.metadata.version == "2.0.0"
    end

    test "correctly identifies continuous distributions" do
      continuous = [:normal, :uniform, :beta, :gamma, :exponential, :weibull]

      Enum.each(continuous, fn dist ->
        pattern = Mycelial.create_distribution_pattern(dist, [])
        assert pattern.metadata.distribution_type == :continuous, "#{dist} should be continuous"
      end)
    end

    test "correctly identifies discrete distributions" do
      discrete = [:bernoulli, :binomial, :poisson, :geometric]

      Enum.each(discrete, fn dist ->
        pattern = Mycelial.create_distribution_pattern(dist, [])
        assert pattern.metadata.distribution_type == :discrete, "#{dist} should be discrete"
      end)
    end
  end

  describe "create_simulation_pattern/3" do
    test "creates a simulation pattern with function" do
      sim_fn = fn _iter, params ->
        params.value * :rand.uniform()
      end

      pattern =
        Mycelial.create_simulation_pattern(sim_fn, %{value: 100},
          iterations: 50_000,
          parallel: true
        )

      assert pattern.type == :simulation
      assert pattern.config.params == %{value: 100}
      assert pattern.config.iterations == 50_000
      assert pattern.config.parallel == true
      assert pattern.metadata.domain == "general"
    end

    test "creates a simulation pattern with MFA tuple" do
      pattern = Mycelial.create_simulation_pattern({MyModule, :my_function, []}, %{}, [])

      assert pattern.type == :simulation
      assert pattern.config.simulation_fn == {:mfa, {MyModule, :my_function, []}}
    end

    test "includes convergence threshold when specified" do
      pattern =
        Mycelial.create_simulation_pattern(fn _, _ -> 0 end, %{},
          convergence_threshold: 0.01
        )

      assert pattern.config.convergence_threshold == 0.01
    end
  end

  describe "create_risk_pattern/2" do
    test "creates a VaR pattern with default options" do
      pattern = Mycelial.create_risk_pattern(:var)

      assert pattern.type == :risk_metric
      assert pattern.config.metric == :var
      assert pattern.config.confidence == 0.95
      assert pattern.config.method == :historical
    end

    test "creates a CVaR pattern with custom confidence" do
      pattern = Mycelial.create_risk_pattern(:cvar, confidence: 0.99, method: :monte_carlo)

      assert pattern.config.metric == :cvar
      assert pattern.config.confidence == 0.99
      assert pattern.config.method == :monte_carlo
    end

    test "creates a Sharpe ratio pattern with risk-free rate" do
      pattern = Mycelial.create_risk_pattern(:sharpe, risk_free_rate: 0.02)

      assert pattern.config.metric == :sharpe
      assert pattern.config.risk_free_rate == 0.02
    end

    test "creates a Sortino ratio pattern with target return" do
      pattern = Mycelial.create_risk_pattern(:sortino, target_return: 0.05)

      assert pattern.config.metric == :sortino
      assert pattern.config.target_return == 0.05
    end
  end

  describe "create_workflow_pattern/3" do
    test "creates a workflow pattern with multiple stages" do
      stages = [
        %{name: "sampling", type: :distribution, config: %{distribution: :normal}},
        %{name: "simulation", type: :simulation, depends_on: ["sampling"]},
        %{name: "risk", type: :risk_metric, config: %{metric: :var}, depends_on: ["simulation"]}
      ]

      pattern = Mycelial.create_workflow_pattern("risk_analysis", stages)

      assert pattern.type == :workflow
      assert pattern.config.name == "risk_analysis"
      assert length(pattern.config.stages) == 3
      assert pattern.config.execution_mode == :sequential
    end

    test "adds default depends_on to stages without it" do
      stages = [%{name: "first", type: :distribution}]

      pattern = Mycelial.create_workflow_pattern("test", stages)

      assert hd(pattern.config.stages).depends_on == []
    end
  end

  # ===========================================================================
  # Spore Management Tests
  # ===========================================================================

  describe "sporulate/2" do
    test "creates a spore from a pattern" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore = Mycelial.sporulate(pattern)

      assert String.starts_with?(spore.id, "spore_mc_")
      assert spore.pattern == pattern
      assert spore.propagation_count == 0
      assert spore.dormant == false
      assert spore.lineage == []
      assert is_binary(spore.checksum)
    end

    test "tracks lineage when parent_id is provided" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      parent = Mycelial.sporulate(pattern)
      child = Mycelial.sporulate(pattern, parent_id: parent.id)

      assert child.lineage == [parent.id]
    end

    test "adds additional metadata when provided" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore = Mycelial.sporulate(pattern, metadata: %{custom: "value"})

      assert spore.metadata[:custom] == "value"
    end
  end

  describe "germinate/2" do
    test "germinates a distribution pattern" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore = Mycelial.sporulate(pattern)

      {:ok, result} = Mycelial.germinate(spore, count: 100)

      assert is_map(result)
      assert result.pattern_type == :distribution
      assert result.spore_id == spore.id
      assert is_list(result.data.samples)
      assert length(result.data.samples) == 100
    end

    test "germinates a simulation pattern" do
      sim_fn = fn _iter, params -> params.value * :rand.uniform() end
      pattern = Mycelial.create_simulation_pattern(sim_fn, %{value: 10}, iterations: 100)
      spore = Mycelial.sporulate(pattern)

      {:ok, result} = Mycelial.germinate(spore)

      assert result.pattern_type == :simulation
      assert is_map(result.data)
    end

    test "germinates a risk metric pattern with samples" do
      pattern = Mycelial.create_risk_pattern(:var, confidence: 0.95)
      spore = Mycelial.sporulate(pattern)
      samples = for _ <- 1..1000, do: :rand.normal()

      {:ok, result} = Mycelial.germinate(spore, samples: samples)

      assert result.pattern_type == :risk_metric
      assert is_float(result.data.value)
    end

    test "increments propagation count after germination" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore = Mycelial.sporulate(pattern)

      assert spore.propagation_count == 0

      {:ok, _} = Mycelial.germinate(spore, count: 10)

      {:ok, updated_spore} = Mycelial.get_spore(spore.id)
      assert updated_spore.propagation_count == 1
    end

    test "fails to germinate dormant spore" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore = Mycelial.sporulate(pattern)
      {:ok, _} = Mycelial.make_dormant(spore)

      {:ok, dormant_spore} = Mycelial.get_spore(spore.id)

      {:error, {:dormant_spore, message}} = Mycelial.germinate(dormant_spore)
      assert message =~ "is dormant"
    end
  end

  describe "make_dormant/1 and awaken/1" do
    test "makes a spore dormant" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore = Mycelial.sporulate(pattern)

      {:ok, dormant_id} = Mycelial.make_dormant(spore)

      assert dormant_id == spore.id

      {:ok, dormant_spore} = Mycelial.get_spore(spore.id)
      assert dormant_spore.dormant == true
    end

    test "awakens a dormant spore" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore = Mycelial.sporulate(pattern)
      {:ok, _} = Mycelial.make_dormant(spore)

      {:ok, awakened} = Mycelial.awaken(spore.id)

      assert awakened.dormant == false
    end

    test "awaken returns error for non-existent spore" do
      {:error, :not_found} = Mycelial.awaken("non_existent_id")
    end
  end

  describe "get_spore/1" do
    test "retrieves an active spore" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore = Mycelial.sporulate(pattern)

      {:ok, retrieved} = Mycelial.get_spore(spore.id)

      assert retrieved.id == spore.id
    end

    test "retrieves a dormant spore" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore = Mycelial.sporulate(pattern)
      {:ok, _} = Mycelial.make_dormant(spore)

      {:ok, retrieved} = Mycelial.get_spore(spore.id)

      assert retrieved.id == spore.id
      assert retrieved.dormant == true
    end

    test "returns error for non-existent spore" do
      {:error, :not_found} = Mycelial.get_spore("non_existent")
    end
  end

  describe "list_spores/1" do
    test "lists all spores" do
      pattern1 = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      pattern2 = Mycelial.create_simulation_pattern(fn _, _ -> 0 end, %{}, [])

      _spore1 = Mycelial.sporulate(pattern1)
      _spore2 = Mycelial.sporulate(pattern2)

      spores = Mycelial.list_spores()

      assert length(spores) == 2
    end

    test "filters by pattern type" do
      pattern1 = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      pattern2 = Mycelial.create_simulation_pattern(fn _, _ -> 0 end, %{}, [])

      _spore1 = Mycelial.sporulate(pattern1)
      _spore2 = Mycelial.sporulate(pattern2)

      spores = Mycelial.list_spores(type: :distribution)

      assert length(spores) == 1
      assert hd(spores).pattern.type == :distribution
    end

    test "filters by dormant status" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore1 = Mycelial.sporulate(pattern)
      _spore2 = Mycelial.sporulate(pattern)
      {:ok, _} = Mycelial.make_dormant(spore1)

      active = Mycelial.list_spores(dormant: false)
      dormant = Mycelial.list_spores(dormant: true)

      assert length(active) == 1
      assert length(dormant) == 1
    end

    test "respects limit option" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)

      for _ <- 1..10 do
        Mycelial.sporulate(pattern)
      end

      spores = Mycelial.list_spores(limit: 5)

      assert length(spores) == 5
    end
  end

  # ===========================================================================
  # Network Propagation Tests
  # ===========================================================================

  describe "propagate/2" do
    test "propagates a pattern and returns propagation ID" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)

      {:ok, propagation_id} = Mycelial.propagate(pattern)

      assert String.starts_with?(propagation_id, "prop_mc_")
    end

    test "accepts custom TTL and priority" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)

      {:ok, _propagation_id} = Mycelial.propagate(pattern, ttl: 7200, priority: :high)

      # Propagation should succeed
    end
  end

  describe "subscribe/2 and unsubscribe/1" do
    test "subscribes to pattern type" do
      :ok = Mycelial.subscribe(:distribution)
      :ok = Mycelial.unsubscribe(:distribution)
    end

    test "subscribes to all patterns" do
      :ok = Mycelial.subscribe(:all)
      :ok = Mycelial.unsubscribe(:all)
    end
  end

  # ===========================================================================
  # Distributed Sampling Tests
  # ===========================================================================

  describe "distributed_sample/3" do
    test "samples from local node" do
      {:ok, result} = Mycelial.distributed_sample(:normal, 1000, mean: 0, std: 1)

      assert length(result.samples) == 1000
      assert result.total_count == 1000
      assert is_map(result.node_contributions)
      assert result.execution_time_ms >= 0
    end

    test "distributes samples across multiple local node references" do
      {:ok, result} =
        Mycelial.distributed_sample(:uniform, 100,
          nodes: [node(), node()],
          min: 0,
          max: 1
        )

      # Should have 100 total samples (50 per node reference)
      assert result.total_count == 100
    end

    test "respects distribution parameters" do
      {:ok, result} = Mycelial.distributed_sample(:uniform, 500, min: 0, max: 10)

      assert Enum.all?(result.samples, &(&1 >= 0 and &1 <= 10))
    end
  end

  describe "consensus_risk_metric/3" do
    test "computes VaR with consensus" do
      samples = for _ <- 1..1000, do: :rand.normal()

      {:ok, result} = Mycelial.consensus_risk_metric(samples, :var, confidence: 0.95)

      assert is_float(result.value)
      assert result.confidence >= 0 and result.confidence <= 1
      assert result.consensus_method == :median
    end

    test "computes CVaR with consensus" do
      samples = for _ <- 1..1000, do: :rand.normal()

      {:ok, result} =
        Mycelial.consensus_risk_metric(samples, :cvar,
          confidence: 0.99,
          consensus_method: :mean
        )

      assert is_float(result.value)
      assert result.consensus_method == :mean
    end

    test "includes node values in result" do
      samples = for _ <- 1..1000, do: :rand.normal()

      {:ok, result} = Mycelial.consensus_risk_metric(samples, :var)

      assert is_map(result.node_values)
      assert Map.has_key?(result.node_values, node())
    end
  end

  # ===========================================================================
  # Network Status Tests
  # ===========================================================================

  describe "network_status/0" do
    test "returns network status" do
      status = Mycelial.network_status()

      assert is_map(status)
      assert status.version == "1.0.0"
      assert status.node == node()
      assert is_map(status.spores)
      assert is_map(status.propagations)
      assert status.health == :healthy
    end

    test "counts spores correctly" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)

      _spore1 = Mycelial.sporulate(pattern)
      spore2 = Mycelial.sporulate(pattern)
      {:ok, _} = Mycelial.make_dormant(spore2)

      status = Mycelial.network_status()

      assert status.spores.active == 1
      assert status.spores.dormant == 1
      assert status.spores.total == 2
    end

    test "groups patterns by type" do
      dist_pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      sim_pattern = Mycelial.create_simulation_pattern(fn _, _ -> 0 end, %{}, [])

      _spore1 = Mycelial.sporulate(dist_pattern)
      _spore2 = Mycelial.sporulate(sim_pattern)

      status = Mycelial.network_status()

      assert status.patterns_by_type[:distribution] == 1
      assert status.patterns_by_type[:simulation] == 1
    end
  end

  describe "verify_pattern/2" do
    test "verifies pattern integrity" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore = Mycelial.sporulate(pattern)

      assert Mycelial.verify_pattern(pattern, spore.checksum) == true
    end

    test "detects modified pattern" do
      pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      spore = Mycelial.sporulate(pattern)

      # Modify the pattern
      modified_pattern = put_in(pattern, [:config, :params, :mean], 999)

      assert Mycelial.verify_pattern(modified_pattern, spore.checksum) == false
    end
  end

  # ===========================================================================
  # Edge Cases and Error Handling
  # ===========================================================================

  describe "edge cases" do
    test "handles empty sample list for consensus" do
      {:ok, result} = Mycelial.consensus_risk_metric([], :var)

      assert result.value == 0.0
    end

    test "handles single sample for distributed sampling" do
      {:ok, result} = Mycelial.distributed_sample(:normal, 1, mean: 0, std: 1)

      assert length(result.samples) == 1
    end

    test "workflow pattern with empty stages" do
      pattern = Mycelial.create_workflow_pattern("empty", [])

      assert pattern.config.stages == []
    end

    test "risk pattern germination without samples returns config" do
      pattern = Mycelial.create_risk_pattern(:var)
      spore = Mycelial.sporulate(pattern)

      {:ok, result} = Mycelial.germinate(spore)

      assert result.data == pattern.config
    end
  end

  # ===========================================================================
  # Integration Tests
  # ===========================================================================

  describe "full workflow integration" do
    test "creates, sporulates, germinates, and propagates" do
      # Create pattern
      pattern =
        Mycelial.create_distribution_pattern(:normal, [mean: 100, std: 15],
          domain: "testing",
          tags: ["integration", "test"]
        )

      # Sporulate
      spore = Mycelial.sporulate(pattern)
      assert spore.propagation_count == 0

      # Germinate
      {:ok, result} = Mycelial.germinate(spore, count: 500)
      assert length(result.data.samples) == 500

      # Verify propagation count increased
      {:ok, updated_spore} = Mycelial.get_spore(spore.id)
      assert updated_spore.propagation_count == 1

      # Propagate
      {:ok, prop_id} = Mycelial.propagate(pattern)
      assert String.starts_with?(prop_id, "prop_mc_")

      # Check network status
      status = Mycelial.network_status()
      assert status.spores.total >= 1
    end

    test "dormancy lifecycle" do
      pattern = Mycelial.create_distribution_pattern(:beta, alpha: 2, beta: 5)
      spore = Mycelial.sporulate(pattern)

      # Initially active
      {:ok, active} = Mycelial.get_spore(spore.id)
      assert active.dormant == false

      # Make dormant
      {:ok, _} = Mycelial.make_dormant(spore)
      {:ok, dormant} = Mycelial.get_spore(spore.id)
      assert dormant.dormant == true

      # Try to germinate - should fail
      {:error, {:dormant_spore, _}} = Mycelial.germinate(dormant)

      # Awaken
      {:ok, awakened} = Mycelial.awaken(spore.id)
      assert awakened.dormant == false

      # Now germination should work
      {:ok, _result} = Mycelial.germinate(awakened, count: 10)
    end

    test "distributed sampling with risk consensus" do
      # Sample from network
      {:ok, sample_result} =
        Mycelial.distributed_sample(:normal, 5000,
          mean: 0.05,
          std: 0.20
        )

      assert sample_result.total_count == 5000

      # Compute risk metrics with consensus
      {:ok, var_result} =
        Mycelial.consensus_risk_metric(sample_result.samples, :var, confidence: 0.95)

      {:ok, cvar_result} =
        Mycelial.consensus_risk_metric(sample_result.samples, :cvar, confidence: 0.95)

      # CVaR should be more extreme than VaR
      assert cvar_result.value <= var_result.value
    end
  end
end
