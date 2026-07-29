defmodule Prismatic.Mycelium.CommanderMeasuredBranchTest do
  @moduledoc """
  Exercises Commander's measured (`:meta_registry` / `:network`) branch.

  🇨🇿 Proč tento test existuje:
    Ostatní testy Commanderu se větví podle `data_source` a `:unavailable` berou jako
    plnohodnotný průchod. Meta-registry ale není dependencí `:prismatic` (uzavřelo by
    to cyklus), takže v testovém prostředí NIKDY neběží — měřená větev tím zůstávala
    nevykonaná a přejmenovaná funkce či změněný tvar návratu by prošly bez povšimnutí.

  Pointing `:mycelium_meta_registry` and `:mycelium_meta_registry_api` at a stub makes
  the measured branch run for real, so the assertions below are about arithmetic that
  actually executed.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander

  defmodule StubRegistryApi do
    @moduledoc false

    def get_all_entities(_opts) do
      {:ok,
       [
         %{slug: "alpha", type: :collector, capabilities: [:common]},
         %{slug: "beta", type: :analyzer, capabilities: [:common, :rare]},
         %{slug: "gamma", type: :sink, capabilities: [:rare]}
       ]}
    end

    def get_statistics, do: {:ok, %{by_capability: %{common: 2, rare: 2}}}
  end

  setup do
    if is_nil(Process.whereis(Commander)) do
      {:ok, pid} = Commander.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000) end)
    end

    stub_name = :commander_measured_stub_registry
    holder = spawn(fn -> Process.sleep(:infinity) end)
    Process.register(holder, stub_name)

    Application.put_env(:prismatic, :mycelium_meta_registry, stub_name)
    Application.put_env(:prismatic, :mycelium_meta_registry_api, StubRegistryApi)

    on_exit(fn ->
      Application.delete_env(:prismatic, :mycelium_meta_registry)
      Application.delete_env(:prismatic, :mycelium_meta_registry_api)
      if Process.alive?(holder), do: Process.exit(holder, :kill)
    end)

    :ok
  end

  describe "propagate/2 with a live registry" do
    test "reports the network as the data source and discovers the stubbed patterns" do
      {:ok, result} = Commander.propagate(:platform)

      assert result.data_source == :network
      assert result.patterns_discovered == 3
    end

    test "a dry run sees the same source and pattern count as the real run" do
      {:ok, dry} = Commander.propagate(:platform, dry_run: true)
      {:ok, real} = Commander.propagate(:platform)

      assert dry.dry_run == true
      assert dry.data_source == real.data_source
      assert dry.patterns_discovered == real.patterns_discovered
    end

    test "flows carry only real confidences, never a rejection's zero" do
      {:ok, result} = Commander.propagate(:platform)

      Enum.each(result.pattern_flows, fn flow ->
        assert flow.count > 0
        assert flow.avg_confidence > 0.0
        assert flow.source != flow.target
      end)
    end
  end

  describe "evolve/1 with a live registry" do
    test "counts the measured patterns and reports a real fitness" do
      {:ok, result} = Commander.evolve()

      assert result.data_source == :meta_registry
      assert result.patterns_evolved == 3
      assert is_float(result.fitness)
      # max_freq is 2: alpha [:common] -> 1.0, beta [:common,:rare] -> 1.0,
      # gamma [:rare] -> 1.0, so the mean confidence is 1.0.
      assert result.fitness == 1.0
    end

    test "the second run measures its delta against the first" do
      {:ok, first} = Commander.evolve()
      {:ok, second} = Commander.evolve()

      assert first.fitness_improvement == 0.0
      assert_in_delta second.fitness_improvement, second.fitness - first.fitness, 1.0e-4
    end

    test "a backend outage reports no measurement instead of a fabricated collapse" do
      {:ok, measured} = Commander.evolve()
      assert measured.fitness == 1.0

      # Backend flaps: without the nil-fitness contract this would report
      # fitness_improvement: -1.0, a regression that never happened.
      Application.put_env(:prismatic, :mycelium_meta_registry, :no_such_registry_process)

      {:ok, outage} = Commander.evolve()

      assert outage.data_source == :unavailable
      assert outage.fitness == nil
      assert outage.fitness_improvement == 0.0
    end

    test "the baseline survives an outage and is used by the next measured run" do
      {:ok, _first} = Commander.evolve()

      Application.put_env(:prismatic, :mycelium_meta_registry, :no_such_registry_process)
      {:ok, _outage} = Commander.evolve()

      Application.put_env(:prismatic, :mycelium_meta_registry, :commander_measured_stub_registry)
      {:ok, recovered} = Commander.evolve()

      # Compared against the last real measurement (1.0), not against the outage.
      assert recovered.data_source == :meta_registry
      assert recovered.fitness_improvement == 0.0
    end
  end
end
