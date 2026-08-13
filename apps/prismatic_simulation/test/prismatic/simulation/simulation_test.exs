defmodule Prismatic.Simulation.SimulationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.Simulation

  defp build(extra \\ %{}) do
    struct!(Simulation, Map.merge(%{id: "s1", scenario: SomeScenario, seed: 42}, extra))
  end

  describe "defaults" do
    test "a fresh simulation starts at sequence 0 with status :initialized" do
      sim = build()

      assert sim.current_sequence == 0
      assert sim.status == :initialized
    end

    test "config defaults to an empty map" do
      assert build().config == %{}
    end

    test "a root simulation has no parent and no fork point" do
      sim = build()

      assert sim.parent_simulation_id == nil
      assert sim.forked_at_sequence == nil
    end

    test "stamps the current schema version" do
      assert build().schema_version == Simulation.schema_version()
    end
  end

  describe "enforced keys" do
    test "id, scenario and seed cannot be omitted" do
      assert_raise ArgumentError, fn -> struct!(Simulation, %{id: "s1", scenario: X}) end
      assert_raise ArgumentError, fn -> struct!(Simulation, %{id: "s1", seed: 1}) end
      assert_raise ArgumentError, fn -> struct!(Simulation, %{scenario: X, seed: 1}) end
    end
  end

  # These four fields are the reproducibility contract: scenario + config + seed
  # + schema_version is everything needed to rebuild a timeline from its events,
  # without any snapshot. If one stops being recorded, history stops being
  # replayable.
  describe "reproducibility inputs" do
    test "records scenario, config and seed" do
      sim = build(%{config: %{start: 7}, seed: 99})

      assert sim.scenario == SomeScenario
      assert sim.config == %{start: 7}
      assert sim.seed == 99
    end

    test "a branch records its lineage" do
      branch = build(%{parent_simulation_id: "parent", forked_at_sequence: 12})

      assert branch.parent_simulation_id == "parent"
      assert branch.forked_at_sequence == 12
    end
  end

  # Wall-clock timestamps are persistence metadata. If anything in the kernel
  # started reading them as simulation time, replay would stop being
  # deterministic.
  describe "timestamps are metadata only" do
    test "both default to nil, so nothing can depend on them being set" do
      sim = build()

      assert sim.inserted_at == nil
      assert sim.updated_at == nil
    end

    test "logical progress is tracked by current_sequence, not by a timestamp" do
      assert build(%{current_sequence: 17}).current_sequence == 17
    end
  end

  describe "schema_version/0" do
    test "is a positive integer" do
      assert is_integer(Simulation.schema_version())
      assert Simulation.schema_version() > 0
    end
  end
end
