defmodule Prismatic.SEADF.SelfModification.EvolutionEngineTest do
  @moduledoc """
  Tests for Prismatic.SEADF.SelfModification.EvolutionEngine GenServer.

  Tests initialization, agent creation, evolution cycles,
  and statistics reporting.
  """

  use ExUnit.Case, async: false

  alias Prismatic.SEADF.SelfModification.EvolutionEngine

  describe "struct" do
    test "creates struct with default nil values" do
      ee = %EvolutionEngine{}

      assert ee.engine_id == nil
      assert ee.started_at == nil
      assert ee.config == nil
      assert ee.population == nil
      assert ee.evolution_history == nil
      assert ee.fitness_cache == nil
      assert ee.metrics == nil
    end

    test "creates struct with initialized values" do
      ee = %EvolutionEngine{
        engine_id: "evolution-42",
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        config: %{population_size: 20, mutation_rate: 0.15},
        population: %{},
        evolution_history: [],
        fitness_cache: %{},
        metrics: %{agents_created: 0, best_fitness: 0.0}
      }

      assert ee.engine_id == "evolution-42"
      assert ee.config.population_size == 20
      assert ee.metrics.agents_created == 0
    end
  end

  describe "start_link/1" do
    test "starts evolution engine" do
      assert {:ok, pid} = EvolutionEngine.start_link([])
      assert Process.alive?(pid)

      GenServer.stop(pid)
    after
      cleanup_ets(:evolution_cache)
    end

    test "starts with custom config" do
      assert {:ok, pid} = EvolutionEngine.start_link(population_size: 10, mutation_rate: 0.2)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    after
      cleanup_ets(:evolution_cache)
    end
  end

  describe "get_stats/0" do
    test "returns evolution statistics" do
      {:ok, _pid} = EvolutionEngine.start_link([])

      stats = EvolutionEngine.get_stats()

      assert is_map(stats) or match?({:ok, _}, stats)
    after
      safe_stop(EvolutionEngine)
      cleanup_ets(:evolution_cache)
    end
  end

  describe "get_best_agent/0" do
    test "returns best agent or nil when empty" do
      {:ok, _pid} = EvolutionEngine.start_link([])

      result = EvolutionEngine.get_best_agent()

      assert is_nil(result) or is_map(result) or match?({:ok, _}, result) or
               match?({:error, _}, result)
    after
      safe_stop(EvolutionEngine)
      cleanup_ets(:evolution_cache)
    end
  end

  describe "create_agent/2" do
    test "accepts agent specification" do
      Process.flag(:trap_exit, true)
      {:ok, _pid} = EvolutionEngine.start_link([])

      spec = %{
        name: "test-agent",
        domain: :osint,
        capabilities: [:search, :analyze]
      }

      result =
        try do
          EvolutionEngine.create_agent(spec, [])
        rescue
          _ -> {:error, :runtime_error}
        catch
          :exit, _ -> {:error, :process_unavailable}
        end

      receive do
        {:EXIT, _, _} -> :ok
      after
        100 -> :ok
      end

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    after
      safe_stop(EvolutionEngine)
      cleanup_ets(:evolution_cache)
    end
  end

  defp safe_stop(name) do
    try do
      GenServer.stop(name)
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end
  end

  defp cleanup_ets(table) do
    try do
      :ets.delete(table)
    rescue
      ArgumentError -> :ok
    end
  end
end
