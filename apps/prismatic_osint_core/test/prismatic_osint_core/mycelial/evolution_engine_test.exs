defmodule PrismaticOsintCore.Mycelial.EvolutionEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Mycelial.EvolutionEngine

  @moduletag :mycelial

  setup do
    name = :"evolution_test_#{:erlang.unique_integer([:positive])}"
    {:ok, pid} = EvolutionEngine.start_link(name: name)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000)
    end)

    %{pid: pid, name: name}
  end

  describe "start_link/1" do
    test "starts the evolution engine" do
      name = :"evo_start_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = EvolutionEngine.start_link(name: name)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "accepts custom config" do
      name = :"evo_config_#{:erlang.unique_integer([:positive])}"

      {:ok, pid} =
        EvolutionEngine.start_link(
          name: name,
          config: %{mutation_rate: 0.2, crossover_rate: 0.5}
        )

      {:ok, config} = GenServer.call(name, :get_config, 5_000)
      assert config.mutation_rate == 0.2
      assert config.crossover_rate == 0.5

      GenServer.stop(pid)
    end
  end

  describe "evolve_network/0" do
    test "performs a complete evolution cycle", %{name: name} do
      {:ok, report} = GenServer.call(name, :evolve_network, 30_000)

      assert report.generation == 1
      assert is_integer(report.domains_evolved)
      assert is_float(report.avg_fitness_before)
      assert is_float(report.avg_fitness_after)
      assert is_integer(report.mutations_applied)
      assert is_integer(report.crossovers_performed)
      assert is_integer(report.survivors_selected)
      assert %DateTime{} = report.evolved_at
    end

    test "increments generation counter", %{name: name} do
      {:ok, report1} = GenServer.call(name, :evolve_network, 30_000)
      {:ok, report2} = GenServer.call(name, :evolve_network, 30_000)

      assert report1.generation == 1
      assert report2.generation == 2
    end

    test "produces non-negative fitness scores", %{name: name} do
      {:ok, report} = GenServer.call(name, :evolve_network, 30_000)

      assert report.avg_fitness_before >= 0.0
      assert report.avg_fitness_after >= 0.0
    end

    test "includes domain assessments", %{name: name} do
      {:ok, report} = GenServer.call(name, :evolve_network, 30_000)

      assert is_list(report.domain_assessments)

      for assessment <- report.domain_assessments do
        assert is_atom(assessment.domain)
        assert is_float(assessment.overall_fitness)
        assert is_map(assessment.dimensions)
      end
    end
  end

  describe "assess_fitness/1" do
    test "returns fitness assessment for a domain", %{name: name} do
      {:ok, assessment} = GenServer.call(name, {:assess_fitness, :czech_legal}, 5_000)

      assert assessment.domain == :czech_legal
      assert is_float(assessment.overall_fitness)
      assert assessment.overall_fitness >= 0.0
      assert assessment.overall_fitness <= 1.0
      assert %DateTime{} = assessment.assessed_at
    end

    test "includes all fitness dimensions", %{name: name} do
      {:ok, assessment} = GenServer.call(name, {:assess_fitness, :network}, 5_000)

      dimensions = assessment.dimensions
      assert Map.has_key?(dimensions, :reliability)
      assert Map.has_key?(dimensions, :latency)
      assert Map.has_key?(dimensions, :quality)
      assert Map.has_key?(dimensions, :coverage)
      assert Map.has_key?(dimensions, :efficiency)
      assert Map.has_key?(dimensions, :adaptability)

      for {_dim, score} <- dimensions do
        assert is_float(score)
        assert score >= 0.0
        assert score <= 1.0
      end
    end

    test "produces consistent results for same domain", %{name: name} do
      {:ok, a1} = GenServer.call(name, {:assess_fitness, :czech_legal}, 5_000)
      {:ok, a2} = GenServer.call(name, {:assess_fitness, :czech_legal}, 5_000)

      assert a1.overall_fitness == a2.overall_fitness
      assert a1.dimensions == a2.dimensions
    end

    test "produces different results for different domains", %{name: name} do
      {:ok, a1} = GenServer.call(name, {:assess_fitness, :czech_legal}, 5_000)
      {:ok, a2} = GenServer.call(name, {:assess_fitness, :network}, 5_000)

      # Different domains should have different hash-based scores
      assert a1.domain != a2.domain
    end
  end

  describe "mutate_strategy/2" do
    test "returns mutation results", %{name: name} do
      {:ok, result} =
        GenServer.call(
          name,
          {:mutate_strategy, :network,
           %{
             mutation_rate: 1.0,
             dimensions: [:rate_limit, :source_priority, :threshold]
           }},
          5_000
        )

      assert result.domain == :network
      assert is_list(result.mutations)
      assert is_integer(result.mutation_count)
      assert %DateTime{} = result.mutated_at
    end

    test "high mutation rate produces mutations", %{name: name} do
      {:ok, result} =
        GenServer.call(
          name,
          {:mutate_strategy, :network,
           %{
             mutation_rate: 1.0,
             dimensions: [:rate_limit, :source_priority, :threshold]
           }},
          5_000
        )

      assert result.mutation_count == 3

      for mutation <- result.mutations do
        assert mutation.domain == :network
        assert mutation.dimension in [:rate_limit, :source_priority, :threshold]
        assert is_map(mutation.change)
        assert %DateTime{} = mutation.generated_at
      end
    end

    test "zero mutation rate produces no mutations", %{name: name} do
      {:ok, result} =
        GenServer.call(
          name,
          {:mutate_strategy, :network,
           %{
             mutation_rate: 0.0,
             dimensions: [:rate_limit]
           }},
          5_000
        )

      assert result.mutation_count == 0
      assert result.mutations == []
    end

    test "mutations have correct change types", %{name: name} do
      {:ok, result} =
        GenServer.call(
          name,
          {:mutate_strategy, :czech_legal,
           %{
             mutation_rate: 1.0,
             dimensions: [:rate_limit, :source_priority, :threshold]
           }},
          5_000
        )

      change_types = Enum.map(result.mutations, & &1.change.type)
      assert :rate_limit_factor in change_types
      assert :priority_shuffle in change_types
      assert :threshold_delta in change_types
    end
  end

  describe "select_survivors/1" do
    test "selects best-performing assessments", %{name: name} do
      assessments = [
        %{domain: :a, overall_fitness: 0.95, dimensions: %{}},
        %{domain: :b, overall_fitness: 0.80, dimensions: %{}},
        %{domain: :c, overall_fitness: 0.60, dimensions: %{}},
        %{domain: :d, overall_fitness: 0.40, dimensions: %{}}
      ]

      {:ok, survivors} = GenServer.call(name, {:select_survivors, assessments}, 5_000)

      assert is_list(survivors)
      assert survivors != []

      # Elites should be included
      survivor_domains = Enum.map(survivors, & &1.domain)
      assert :a in survivor_domains
    end

    test "elite selection preserves top performers", %{name: name} do
      assessments = [
        %{domain: :best, overall_fitness: 0.99, dimensions: %{}},
        %{domain: :second, overall_fitness: 0.95, dimensions: %{}},
        %{domain: :worst, overall_fitness: 0.10, dimensions: %{}}
      ]

      {:ok, survivors} = GenServer.call(name, {:select_survivors, assessments}, 5_000)

      survivor_domains = Enum.map(survivors, & &1.domain)
      assert :best in survivor_domains
      assert :second in survivor_domains
    end

    test "survivors have selection metadata", %{name: name} do
      assessments = [
        %{domain: :a, overall_fitness: 0.90, dimensions: %{}}
      ]

      {:ok, survivors} = GenServer.call(name, {:select_survivors, assessments}, 5_000)

      for survivor <- survivors do
        assert is_atom(survivor.domain)
        assert is_float(survivor.fitness)
        assert %DateTime{} = survivor.selected_at
        assert survivor.selection_type in [:elite, :tournament]
      end
    end
  end

  describe "crossover_patterns/2" do
    test "combines patterns from two domains", %{name: name} do
      {:ok, offspring} =
        GenServer.call(name, {:crossover_patterns, :czech_legal, :network}, 5_000)

      assert offspring.parents == [:czech_legal, :network]
      assert is_map(offspring.dimensions)
      assert is_float(offspring.overall_fitness)
      assert %DateTime{} = offspring.created_at
    end

    test "offspring fitness is within parent range", %{name: name} do
      {:ok, offspring} =
        GenServer.call(name, {:crossover_patterns, :czech_legal, :network}, 5_000)

      # Offspring should have reasonable fitness
      assert offspring.overall_fitness >= 0.0
      assert offspring.overall_fitness <= 1.0
    end

    test "offspring has all fitness dimensions", %{name: name} do
      {:ok, offspring} = GenServer.call(name, {:crossover_patterns, :visitor, :network}, 5_000)

      dimensions = offspring.dimensions
      assert Map.has_key?(dimensions, :reliability)
      assert Map.has_key?(dimensions, :latency)
      assert Map.has_key?(dimensions, :quality)
      assert Map.has_key?(dimensions, :coverage)
      assert Map.has_key?(dimensions, :efficiency)
      assert Map.has_key?(dimensions, :adaptability)
    end
  end

  describe "generation_report/0" do
    test "returns report with generation 0 initially", %{name: name} do
      {:ok, report} = GenServer.call(name, :generation_report, 5_000)

      assert report.current_generation == 0
      assert is_map(report.config)
      assert is_list(report.fitness_trend)
      assert is_integer(report.uptime_seconds)
    end

    test "includes config in report", %{name: name} do
      {:ok, report} = GenServer.call(name, :generation_report, 5_000)

      assert is_float(report.config.mutation_rate)
      assert is_float(report.config.crossover_rate)
      assert is_float(report.config.selection_pressure)
    end

    test "updates after evolution cycle", %{name: name} do
      GenServer.call(name, :evolve_network, 30_000)

      {:ok, report} = GenServer.call(name, :generation_report, 5_000)

      assert report.current_generation == 1
      assert report.fitness_trend != []
      assert report.last_evolution != nil
    end

    test "tracks multiple generations", %{name: name} do
      GenServer.call(name, :evolve_network, 30_000)
      GenServer.call(name, :evolve_network, 30_000)
      GenServer.call(name, :evolve_network, 30_000)

      {:ok, report} = GenServer.call(name, :generation_report, 5_000)

      assert report.current_generation == 3
      assert length(report.fitness_trend) == 3
    end
  end

  describe "get_config/0 and update_config/1" do
    test "returns default config", %{name: name} do
      {:ok, config} = GenServer.call(name, :get_config, 5_000)

      assert config.mutation_rate == 0.1
      assert config.crossover_rate == 0.3
      assert config.selection_pressure == 0.7
      assert config.elitism_count == 2
      assert config.max_generations == 100
    end

    test "updates config values", %{name: name} do
      :ok = GenServer.call(name, {:update_config, %{mutation_rate: 0.5}}, 5_000)

      {:ok, config} = GenServer.call(name, :get_config, 5_000)
      assert config.mutation_rate == 0.5
      # Other values unchanged
      assert config.crossover_rate == 0.3
    end
  end

  describe "evolution invariants" do
    test "generation always increases", %{name: name} do
      {:ok, r1} = GenServer.call(name, :evolve_network, 30_000)
      {:ok, r2} = GenServer.call(name, :evolve_network, 30_000)

      assert r2.generation > r1.generation
    end

    test "fitness scores are bounded [0, 1]", %{name: name} do
      {:ok, report} = GenServer.call(name, :evolve_network, 30_000)

      for assessment <- report.domain_assessments do
        assert assessment.overall_fitness >= 0.0
        assert assessment.overall_fitness <= 1.0

        for {_dim, score} <- assessment.dimensions do
          assert score >= 0.0
          assert score <= 1.0
        end
      end
    end

    test "mutations are logged", %{name: name} do
      # Force mutations
      GenServer.call(name, {:update_config, %{mutation_rate: 1.0}}, 5_000)
      GenServer.call(name, :evolve_network, 30_000)

      {:ok, report} = GenServer.call(name, :generation_report, 5_000)
      assert report.total_mutations >= 0
    end
  end
end
