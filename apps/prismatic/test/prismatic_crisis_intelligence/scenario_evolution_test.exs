defmodule PrismaticCrisisIntelligence.ScenarioEvolutionTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisisIntelligence.ScenarioEvolution

  defp unique_name do
    :"test_scenario_evolution_#{System.unique_integer([:positive])}"
  end

  defp start_evolution(opts \\ []) do
    name = Keyword.get_lazy(opts, :name, &unique_name/0)
    merged = Keyword.put(opts, :name, name)
    {:ok, pid} = ScenarioEvolution.start_link(merged)
    {pid, name}
  end

  defp sample_incident_data(count) do
    Enum.map(1..count, fn i ->
      %{type: :"incident_#{i}", severity: :high, description: "Test incident #{i}"}
    end)
  end

  describe "start_link/1" do
    test "starts with default options and returns pid" do
      name = unique_name()
      assert {:ok, pid} = ScenarioEvolution.start_link(name: name)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "starts with custom name and is addressable by that name" do
      name = unique_name()
      {:ok, pid} = ScenarioEvolution.start_link(name: name)
      assert Process.whereis(name) == pid
    end

    test "starts with custom mutation_rate" do
      {_pid, name} = start_evolution(mutation_rate: 0.5)
      {:ok, status} = ScenarioEvolution.get_status(name)
      assert status.mutation_rate == 0.5
    end

    test "returns error when starting with an already-used name" do
      name = unique_name()
      {:ok, _pid} = ScenarioEvolution.start_link(name: name)
      assert {:error, {:already_started, _}} = ScenarioEvolution.start_link(name: name)
    end

    test "default mutation_rate is 0.1" do
      {_pid, name} = start_evolution()
      {:ok, status} = ScenarioEvolution.get_status(name)
      assert status.mutation_rate == 0.1
    end
  end

  describe "get_generation/1" do
    test "starts at generation 0" do
      {_pid, name} = start_evolution()
      assert {:ok, 0} = ScenarioEvolution.get_generation(name)
    end

    test "increments by 1 after each evolve call" do
      {_pid, name} = start_evolution()

      ScenarioEvolution.evolve_scenarios(name, [%{type: :test}])
      assert {:ok, 1} = ScenarioEvolution.get_generation(name)

      ScenarioEvolution.evolve_scenarios(name, [%{type: :test}])
      assert {:ok, 2} = ScenarioEvolution.get_generation(name)

      ScenarioEvolution.evolve_scenarios(name, [%{type: :test}])
      assert {:ok, 3} = ScenarioEvolution.get_generation(name)
    end
  end

  describe "evolve_scenarios/2 - single evolution cycle" do
    test "returns an evolution record with correct generation" do
      {_pid, name} = start_evolution()
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, [%{type: :test}])
      assert record.generation == 1
    end

    test "record contains all required fields" do
      {_pid, name} = start_evolution()
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, [%{type: :test}])

      assert Map.has_key?(record, :generation)
      assert Map.has_key?(record, :mutations)
      assert Map.has_key?(record, :fitness_delta)
      assert Map.has_key?(record, :evolved_at)
    end

    test "evolved_at is a DateTime" do
      {_pid, name} = start_evolution()
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, [%{type: :test}])
      assert %DateTime{} = record.evolved_at
    end
  end

  describe "evolve_scenarios/2 - multiple evolution cycles" do
    test "generation increments sequentially" do
      {_pid, name} = start_evolution()

      {:ok, r1} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(3))
      {:ok, r2} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(5))
      {:ok, r3} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(1))

      assert r1.generation == 1
      assert r2.generation == 2
      assert r3.generation == 3
    end

    test "history_size tracks number of evolution records" do
      {_pid, name} = start_evolution()

      for i <- 1..5 do
        ScenarioEvolution.evolve_scenarios(name, sample_incident_data(i))
      end

      {:ok, status} = ScenarioEvolution.get_status(name)
      assert status.history_size == 5
    end
  end

  describe "mutation calculation: round(length(data) * rate) + 1" do
    test "single incident with default rate 0.1 produces 1 mutation" do
      {_pid, name} = start_evolution(mutation_rate: 0.1)
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, [%{type: :test}])
      # round(1 * 0.1) + 1 = round(0.1) + 1 = 0 + 1 = 1
      assert record.mutations == 1
    end

    test "10 incidents with default rate 0.1 produces 2 mutations" do
      {_pid, name} = start_evolution(mutation_rate: 0.1)
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(10))
      # round(10 * 0.1) + 1 = round(1.0) + 1 = 1 + 1 = 2
      assert record.mutations == 2
    end

    test "5 incidents with rate 0.5 produces 4 mutations" do
      {_pid, name} = start_evolution(mutation_rate: 0.5)
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(5))
      # round(5 * 0.5) + 1 = round(2.5) + 1 = 3 + 1 = 4
      # Note: Erlang round/1 rounds 2.5 to 3 (round half to even for .5 on odd, but 2.5 -> 2 in Erlang)
      # Actually Erlang :erlang.round(2.5) = 2 (banker's rounding)
      # round(2.5) + 1 = 2 + 1 = 3
      expected = round(5 * 0.5) + 1
      assert record.mutations == expected
    end

    test "20 incidents with rate 0.3 produces correct mutations" do
      {_pid, name} = start_evolution(mutation_rate: 0.3)
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(20))
      # round(20 * 0.3) + 1 = round(6.0) + 1 = 6 + 1 = 7
      assert record.mutations == 7
    end

    test "mutations always at least 1 even with zero-length data" do
      {_pid, name} = start_evolution(mutation_rate: 0.1)
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, [])
      # round(0 * 0.1) + 1 = 0 + 1 = 1
      assert record.mutations == 1
    end
  end

  describe "fitness delta calculation: min(length(data) * 0.02, 0.15)" do
    test "single incident gives 0.02 delta" do
      {_pid, name} = start_evolution()
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, [%{type: :test}])
      # min(1 * 0.02, 0.15) = min(0.02, 0.15) = 0.02
      assert record.fitness_delta == 0.02
    end

    test "5 incidents give 0.1 delta" do
      {_pid, name} = start_evolution()
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(5))
      # min(5 * 0.02, 0.15) = min(0.10, 0.15) = 0.10
      assert record.fitness_delta == 0.1
    end

    test "7 incidents give 0.14 delta" do
      {_pid, name} = start_evolution()
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(7))
      # min(7 * 0.02, 0.15) = min(0.14, 0.15) = 0.14
      assert record.fitness_delta == 0.14
    end

    test "8 incidents give 0.15 delta (cap reached)" do
      {_pid, name} = start_evolution()
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(8))
      # min(8 * 0.02, 0.15) = min(0.16, 0.15) = 0.15
      assert record.fitness_delta == 0.15
    end

    test "100 incidents are capped at 0.15 delta" do
      {_pid, name} = start_evolution()
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(100))
      # min(100 * 0.02, 0.15) = min(2.0, 0.15) = 0.15
      assert record.fitness_delta == 0.15
    end

    test "empty incident data gives 0.0 delta" do
      {_pid, name} = start_evolution()
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, [])
      # min(0 * 0.02, 0.15) = min(0.0, 0.15) = 0.0
      assert record.fitness_delta == 0.0
    end
  end

  describe "evolution history bounded at 100 entries" do
    test "history does not exceed 100 entries" do
      {_pid, name} = start_evolution()

      for _ <- 1..120 do
        ScenarioEvolution.evolve_scenarios(name, [%{type: :test}])
      end

      {:ok, status} = ScenarioEvolution.get_status(name)
      assert status.history_size == 100
      assert status.generation == 120
    end
  end

  describe "average fitness delta calculation" do
    test "avg_fitness_delta is 0.0 with no evolution history" do
      {_pid, name} = start_evolution()
      {:ok, status} = ScenarioEvolution.get_status(name)
      assert status.avg_fitness_delta == 0.0
    end

    test "avg_fitness_delta after single evolution" do
      {_pid, name} = start_evolution()
      ScenarioEvolution.evolve_scenarios(name, sample_incident_data(5))
      {:ok, status} = ScenarioEvolution.get_status(name)
      # Single entry with delta 0.1, average = 0.1
      assert status.avg_fitness_delta == 0.1
    end

    test "avg_fitness_delta averages across multiple evolutions" do
      {_pid, name} = start_evolution()

      # 1 incident -> delta 0.02
      ScenarioEvolution.evolve_scenarios(name, sample_incident_data(1))
      # 5 incidents -> delta 0.10
      ScenarioEvolution.evolve_scenarios(name, sample_incident_data(5))
      # 10 incidents -> delta 0.15 (capped)
      ScenarioEvolution.evolve_scenarios(name, sample_incident_data(10))

      {:ok, status} = ScenarioEvolution.get_status(name)
      # avg = (0.02 + 0.10 + 0.15) / 3 = 0.27 / 3 = 0.09
      assert status.avg_fitness_delta == Float.round(0.27 / 3, 4)
    end
  end

  describe "get_status/1" do
    test "returns status map with all required keys" do
      {_pid, name} = start_evolution()
      {:ok, status} = ScenarioEvolution.get_status(name)

      assert Map.has_key?(status, :generation)
      assert Map.has_key?(status, :mutation_rate)
      assert Map.has_key?(status, :history_size)
      assert Map.has_key?(status, :avg_fitness_delta)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "fresh start has correct default values" do
      {_pid, name} = start_evolution()
      {:ok, status} = ScenarioEvolution.get_status(name)

      assert status.generation == 0
      assert status.mutation_rate == 0.1
      assert status.history_size == 0
      assert status.avg_fitness_delta == 0.0
      assert status.uptime_seconds >= 0
    end

    test "status updates after evolutions" do
      {_pid, name} = start_evolution(mutation_rate: 0.25)

      ScenarioEvolution.evolve_scenarios(name, sample_incident_data(3))
      ScenarioEvolution.evolve_scenarios(name, sample_incident_data(7))

      {:ok, status} = ScenarioEvolution.get_status(name)

      assert status.generation == 2
      assert status.mutation_rate == 0.25
      assert status.history_size == 2
      assert status.avg_fitness_delta > 0.0
    end
  end

  describe "edge cases" do
    test "empty incident data does not crash and produces valid record" do
      {_pid, name} = start_evolution()
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, [])

      assert record.generation == 1
      assert record.mutations == 1
      assert record.fitness_delta == 0.0
    end

    test "large dataset (1000 items) handles correctly" do
      {_pid, name} = start_evolution()
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(1000))

      # mutations = round(1000 * 0.1) + 1 = 100 + 1 = 101
      assert record.mutations == 101
      # delta capped at 0.15
      assert record.fitness_delta == 0.15
    end

    test "mutation_rate of 0.0 still produces at least 1 mutation" do
      {_pid, name} = start_evolution(mutation_rate: 0.0)
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(10))
      # round(10 * 0.0) + 1 = 0 + 1 = 1
      assert record.mutations == 1
    end

    test "mutation_rate of 1.0 produces length + 1 mutations" do
      {_pid, name} = start_evolution(mutation_rate: 1.0)
      {:ok, record} = ScenarioEvolution.evolve_scenarios(name, sample_incident_data(7))
      # round(7 * 1.0) + 1 = 7 + 1 = 8
      assert record.mutations == 8
    end
  end
end
