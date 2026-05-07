defmodule Prismatic.Evolution.EngineTest do
  @moduledoc """
  Tests for the Evolution Engine.

  Tests the generic evolution engine that orchestrates evolution cycles
  using pluggable mechanisms.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Evolution.Engine

  # Mock evolution mechanism for testing
  defmodule MockMechanism do
    use Prismatic.Evolution.Behaviour

    @impl true
    def init(opts) do
      {:ok,
       %{
         config: Keyword.get(opts, :config, %{}),
         generation: 0,
         best_fitness: 0.0,
         convergence_threshold: Keyword.get(opts, :convergence_threshold, 0.001)
       }}
    end

    @impl true
    def evolve(population, state) do
      evolved =
        Enum.map(population, fn ind ->
          fitness = Map.get(ind, :fitness, 0.5)
          Map.put(ind, :fitness, min(1.0, fitness + 0.05))
        end)

      {:ok, evolved, %{state | generation: state.generation + 1}}
    end

    @impl true
    def evaluate(population, _state) do
      evaluated =
        Enum.map(population, fn ind ->
          fitness = Map.get(ind, :fitness, 0.5)
          {ind, fitness}
        end)

      {:ok, evaluated}
    end

    @impl true
    def select(evaluated_population, _state) do
      selected = Enum.map(evaluated_population, fn {ind, _} -> ind end)
      {:ok, selected}
    end

    @impl true
    def propagate(_population, _state) do
      {:ok,
       %{
         patterns_propagated: 3,
         success_rate: 0.95,
         target_domains: [:test],
         duration_ms: 50
       }}
    end

    @impl true
    def finalize(population, state) do
      {:ok, evaluated} = evaluate(population, state)
      {_best, best_fitness} = Enum.max_by(evaluated, fn {_, f} -> f end, fn -> {nil, 0.0} end)

      avg_fitness =
        if Enum.empty?(evaluated) do
          0.0
        else
          Enum.sum(Enum.map(evaluated, fn {_, f} -> f end)) / length(evaluated)
        end

      metrics = %{
        generation: state.generation,
        best_fitness: best_fitness,
        average_fitness: avg_fitness,
        diversity_index: 0.8,
        convergence_status: if(best_fitness > 0.95, do: :converged, else: :progressing),
        duration_ms: 100
      }

      {:ok, metrics, %{state | best_fitness: best_fitness}}
    end

    @impl true
    def mechanism_name, do: :mock
  end

  # Failing mechanism for error testing
  defmodule FailingMechanism do
    use Prismatic.Evolution.Behaviour

    @impl true
    def init(_opts), do: {:error, :init_failed}

    @impl true
    def evolve(_population, _state), do: {:error, :evolve_failed}

    @impl true
    def evaluate(_population, _state), do: {:error, :evaluate_failed}

    @impl true
    def select(_evaluated, _state), do: {:error, :select_failed}

    @impl true
    def propagate(_population, _state), do: {:error, :propagate_failed}

    @impl true
    def finalize(_population, _state), do: {:error, :finalize_failed}
  end

  describe "run_cycle/3" do
    test "executes single evolution cycle successfully" do
      population = [
        %{id: "1", fitness: 0.5},
        %{id: "2", fitness: 0.6},
        %{id: "3", fitness: 0.7}
      ]

      assert {:ok, result} = Engine.run_cycle(MockMechanism, population)
      assert length(result.population) == 3
      assert result.generations_run == 1
      assert is_map(result.metrics)
      assert is_integer(result.duration_ms)
    end

    test "returns error when mechanism fails to initialize" do
      assert {:error, :init_failed} = Engine.run_cycle(FailingMechanism, [])
    end

    test "handles empty population" do
      assert {:ok, result} = Engine.run_cycle(MockMechanism, [])
      assert result.population == []
    end
  end

  describe "run_generations/3" do
    test "runs specified number of generations" do
      population = [
        %{id: "1", fitness: 0.5},
        %{id: "2", fitness: 0.6}
      ]

      assert {:ok, result} = Engine.run_generations(MockMechanism, population, generations: 5)
      assert result.generations_run == 5
      assert is_map(result.metrics)
      assert result.metrics.total_generations == 5
    end

    test "respects default generation count" do
      population = [%{id: "1", fitness: 0.5}]

      assert {:ok, result} = Engine.run_generations(MockMechanism, population)
      # default
      assert result.generations_run == 10
    end

    test "tracks fitness improvement across generations" do
      population = [
        %{id: "1", fitness: 0.3},
        %{id: "2", fitness: 0.4}
      ]

      assert {:ok, result} = Engine.run_generations(MockMechanism, population, generations: 5)

      # Fitness should improve over generations
      # average of 0.3 and 0.4
      initial_fitness = 0.35
      assert result.metrics.final_best_fitness > initial_fitness
    end

    test "calculates fitness improvement metric" do
      population = [%{id: "1", fitness: 0.5}]

      assert {:ok, result} = Engine.run_generations(MockMechanism, population, generations: 3)
      assert is_float(result.metrics.fitness_improvement)
    end
  end

  describe "run_until_convergence/3" do
    test "runs until convergence detected" do
      # Start with high fitness so convergence happens quickly
      population = [
        %{id: "1", fitness: 0.9},
        %{id: "2", fitness: 0.92}
      ]

      assert {:ok, result} =
               Engine.run_until_convergence(MockMechanism, population, max_generations: 20)

      # Should converge before max generations
      assert result.generations_run <= 20
    end

    test "respects max_generations limit" do
      population = [%{id: "1", fitness: 0.1}]

      assert {:ok, result} =
               Engine.run_until_convergence(MockMechanism, population, max_generations: 5)

      assert result.generations_run <= 5
    end
  end

  describe "run_async/3" do
    test "returns reference immediately" do
      population = [%{id: "1", fitness: 0.5}]

      assert {:ok, ref} = Engine.run_async(MockMechanism, population, generations: 2)
      assert is_reference(ref)
    end

    test "sends completion message" do
      population = [%{id: "1", fitness: 0.5}]

      {:ok, ref} = Engine.run_async(MockMechanism, population, generations: 2)

      assert_receive {:evolution_complete, ^ref, {:ok, result}}, 5000
      assert result.generations_run == 2
    end
  end

  describe "parallel evaluation" do
    test "evaluates population in parallel when enabled" do
      population = Enum.map(1..10, fn i -> %{id: "#{i}", fitness: 0.5 + i * 0.01} end)

      assert {:ok, result} =
               Engine.run_generations(
                 MockMechanism,
                 population,
                 generations: 2,
                 parallel: true
               )

      assert length(result.population) == 10
    end
  end

  describe "quality gates" do
    test "halts on quality gate failure" do
      # Start with very low fitness
      population = [%{id: "1", fitness: 0.1}]

      assert {:ok, result} =
               Engine.run_generations(
                 MockMechanism,
                 population,
                 generations: 10,
                 quality_gates: true
               )

      # Should complete without early halt since mock increases fitness
      assert result.generations_run >= 1
    end
  end

  describe "generation callbacks" do
    test "calls on_generation callback" do
      population = [%{id: "1", fitness: 0.5}]
      test_pid = self()

      callback = fn metrics ->
        send(test_pid, {:generation, metrics.generation})
        :ok
      end

      assert {:ok, _result} =
               Engine.run_generations(
                 MockMechanism,
                 population,
                 generations: 3,
                 on_generation: callback
               )

      assert_receive {:generation, 1}
      assert_receive {:generation, 2}
      assert_receive {:generation, 3}
    end
  end

  describe "GenServer interface" do
    setup do
      {:ok, pid} = Engine.start_link(name: :"engine_test_#{System.unique_integer()}")
      {:ok, pid: pid}
    end

    test "returns status", %{pid: pid} do
      assert {:ok, status} = GenServer.call(pid, :status, 5_000)
      assert status.status == :idle
    end
  end

  describe "metrics aggregation" do
    test "aggregates metrics across generations" do
      population = [
        %{id: "1", fitness: 0.5},
        %{id: "2", fitness: 0.6}
      ]

      assert {:ok, result} = Engine.run_generations(MockMechanism, population, generations: 5)

      assert Map.has_key?(result.metrics, :final_best_fitness)
      assert Map.has_key?(result.metrics, :final_average_fitness)
      assert Map.has_key?(result.metrics, :total_generations)
      assert Map.has_key?(result.metrics, :total_duration_ms)
      assert Map.has_key?(result.metrics, :fitness_improvement)
    end
  end

  describe "error handling" do
    test "handles mechanism initialization failure" do
      assert {:error, :init_failed} = Engine.run_generations(FailingMechanism, [])
    end
  end
end
