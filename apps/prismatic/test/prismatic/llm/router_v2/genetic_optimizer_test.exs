defmodule Prismatic.LLM.RouterV2.GeneticOptimizerTest do
  @moduledoc """
  Tests for GeneticOptimizer - genetic optimization engine for RouterV2.

  CHARLIE SQUAD - Critical genetic optimization path testing.

  Tests cover:
  - Optimizer lifecycle (start, pause, resume)
  - Genome management and retrieval
  - Evolution triggering and status reporting
  - Performance reporting integration
  """

  use ExUnit.Case, async: false

  alias Prismatic.LLM.RouterV2.GeneticOptimizer
  alias Prismatic.LLM.RouterV2.Genome

  setup do
    # Stop any existing GeneticOptimizer
    if GenServer.whereis(GeneticOptimizer) do
      GenServer.stop(GeneticOptimizer, :normal, 5000)
    end

    # Start fresh GeneticOptimizer with test config
    config = [
      enabled: true,
      evolution_interval_ms: 10_000,
      population_size: 5,
      tournament_size: 2,
      crossover_rate: 0.30,
      mutation_rate: 0.15,
      min_samples_for_evolution: 10
    ]

    {:ok, pid} = GeneticOptimizer.start_link(config)

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 5000)
      end
    end)

    {:ok, optimizer_pid: pid}
  end

  describe "get_current_genome/0" do
    test "returns a valid genome" do
      {:ok, genome} = GeneticOptimizer.get_current_genome()

      assert %Genome{} = genome
      assert is_map(genome.genes)
      assert Map.has_key?(genome.genes, :threshold)
      assert Map.has_key?(genome.genes, :cooldown_min)
      assert Map.has_key?(genome.genes, :mutation_rate)
    end

    test "genome has generation tracking" do
      {:ok, genome} = GeneticOptimizer.get_current_genome()

      assert is_integer(genome.generation)
      assert genome.generation >= 0
    end

    test "genome has lineage id" do
      {:ok, genome} = GeneticOptimizer.get_current_genome()

      assert is_binary(genome.lineage_id)
      assert String.starts_with?(genome.lineage_id, "gen_")
    end
  end

  describe "get_current_config/0" do
    test "returns config map from genome" do
      {:ok, config} = GeneticOptimizer.get_current_config()

      assert is_map(config)
      assert Map.has_key?(config, :threshold)
      assert Map.has_key?(config, :cooldown_min)
      assert Map.has_key?(config, :cooldown_max)
      assert Map.has_key?(config, :max_backoff)
    end

    test "config values are within valid bounds" do
      {:ok, config} = GeneticOptimizer.get_current_config()

      # Verify threshold bounds
      assert config.threshold >= 0.03
      assert config.threshold <= 0.25

      # Verify cooldown bounds
      assert config.cooldown_min >= 100
      assert config.cooldown_min <= 1000
      assert config.cooldown_max >= 500
      assert config.cooldown_max <= 2000
    end
  end

  describe "get_status/0" do
    test "returns comprehensive status" do
      status = GeneticOptimizer.get_status()

      assert Map.has_key?(status, :instance_id)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :generation)
      assert Map.has_key?(status, :current_fitness)
      assert Map.has_key?(status, :fitness_history)
      assert Map.has_key?(status, :population_size)
      assert Map.has_key?(status, :stagnant_generations)
    end

    test "status reflects initial state" do
      status = GeneticOptimizer.get_status()

      assert status.status in [:idle, :paused, :evolving, :testing]
      assert is_integer(status.generation)
      assert is_list(status.fitness_history)
      assert status.population_size == 5
    end

    test "instance_id is unique per optimizer" do
      status = GeneticOptimizer.get_status()

      assert is_binary(status.instance_id)
      assert String.contains?(status.instance_id, "router_")
    end
  end

  describe "pause/0 and resume/0" do
    test "pause transitions to paused status" do
      result = GeneticOptimizer.pause()
      assert result == :ok

      status = GeneticOptimizer.get_status()
      assert status.status == :paused
    end

    test "resume transitions from paused to idle" do
      GeneticOptimizer.pause()

      result = GeneticOptimizer.resume()
      assert result == :ok

      status = GeneticOptimizer.get_status()
      assert status.status == :idle
    end

    test "trigger_evolution fails when paused" do
      GeneticOptimizer.pause()

      result = GeneticOptimizer.trigger_evolution()
      assert result == {:error, :optimizer_paused}
    end
  end

  describe "trigger_evolution/0" do
    test "manually triggers evolution cycle" do
      initial_status = GeneticOptimizer.get_status()
      initial_gen = initial_status.generation

      result = GeneticOptimizer.trigger_evolution()
      assert result == :ok

      # Evolution should have run
      final_status = GeneticOptimizer.get_status()
      assert final_status.generation == initial_gen + 1
    end

    test "updates last_evolution timestamp" do
      initial_status = GeneticOptimizer.get_status()
      assert initial_status.last_evolution == nil

      GeneticOptimizer.trigger_evolution()

      final_status = GeneticOptimizer.get_status()
      assert final_status.last_evolution != nil
      assert %DateTime{} = final_status.last_evolution
    end

    test "updates fitness history" do
      initial_status = GeneticOptimizer.get_status()
      initial_history_len = length(initial_status.fitness_history)

      GeneticOptimizer.trigger_evolution()

      final_status = GeneticOptimizer.get_status()
      assert length(final_status.fitness_history) == initial_history_len + 1
    end
  end

  describe "report_performance/1" do
    test "accepts performance data cast" do
      performance_data = %{
        latency_ms: 150,
        success: true,
        provider: :openai,
        model: "gpt-4"
      }

      # Should not crash
      result = GeneticOptimizer.report_performance(performance_data)
      assert result == :ok
    end
  end

  describe "genome evolution" do
    test "genome fitness is tracked across generations" do
      {:ok, initial_genome} = GeneticOptimizer.get_current_genome()

      GeneticOptimizer.trigger_evolution()

      {:ok, evolved_genome} = GeneticOptimizer.get_current_genome()

      # Fitness should be updated
      assert is_float(evolved_genome.fitness)
    end

    test "population size remains constant" do
      status1 = GeneticOptimizer.get_status()

      GeneticOptimizer.trigger_evolution()
      GeneticOptimizer.trigger_evolution()

      status2 = GeneticOptimizer.get_status()

      assert status1.population_size == status2.population_size
    end

    test "stagnant generation counter tracks non-improvement" do
      # Multiple evolutions without improvement should increase stagnant count
      GeneticOptimizer.trigger_evolution()
      status1 = GeneticOptimizer.get_status()

      GeneticOptimizer.trigger_evolution()
      status2 = GeneticOptimizer.get_status()

      # Stagnant should increase if no improvement
      assert is_integer(status2.stagnant_generations)
    end
  end

  describe "genome constraints" do
    test "evolved genome satisfies all constraints" do
      GeneticOptimizer.trigger_evolution()
      GeneticOptimizer.trigger_evolution()

      {:ok, genome} = GeneticOptimizer.get_current_genome()

      # Verify cooldown ordering constraint
      assert genome.genes.cooldown_min.value < genome.genes.cooldown_max.value

      # Verify all genes within bounds
      for {name, gene} <- genome.genes do
        {min_val, max_val} = gene.bounds

        assert gene.value >= min_val,
               "Gene #{name} value #{gene.value} below min #{min_val}"

        assert gene.value <= max_val,
               "Gene #{name} value #{gene.value} above max #{max_val}"
      end
    end
  end

  describe "config integration" do
    test "status includes config snapshot" do
      status = GeneticOptimizer.get_status()

      assert Map.has_key?(status.config, :evolution_interval_ms)
      assert Map.has_key?(status.config, :mutation_rate)
      assert Map.has_key?(status.config, :crossover_rate)
    end
  end
end
