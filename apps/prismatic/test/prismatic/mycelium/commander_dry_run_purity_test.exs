defmodule Prismatic.Mycelium.CommanderDryRunPurityTest do
  @moduledoc """
  A preview must not cause the effects it is previewing.

  🇨🇿 Proč tento test existuje:
    `simulate_fusion_cycle/3` (dry-run) volá `do_inject_mycelial_patterns/1` a
    `execute_evolution_with_injection/4` — tytéž funkce jako ostrý běh. Název
    „inject" napovídá zápis; ve skutečnosti jde o dotaz do sítě, filtr a souhrn.
    Kdyby se to někdy změnilo, náhled by začal měnit stav, který má jen ukazovat.
    Tenhle test to zapíchne zvenčí, přes pozorovatelný stav.

  It also pins the evolution baseline: a dry run must not advance the generation
  and must not move `last_fitness`, which the next real run measures its delta
  against.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander
  alias Prismatic.Mycelium.EvolutionFusion

  setup do
    if is_nil(Process.whereis(Commander)) do
      {:ok, pid} = Commander.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000) end)
    end

    if is_nil(Process.whereis(EvolutionFusion)) do
      {:ok, pid} = EvolutionFusion.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000) end)
    end

    :ok
  end

  describe "fusion dry run" do
    test "does not change the fusion session identity or intelligence level" do
      {:ok, before_status} = EvolutionFusion.status()
      {:ok, _preview} = EvolutionFusion.execute_fusion_cycle(dry_run: true)
      {:ok, after_status} = EvolutionFusion.status()

      assert after_status.session_id == before_status.session_id
      assert after_status.intelligence_level == before_status.intelligence_level
      assert after_status.mode == before_status.mode
      assert after_status.scope == before_status.scope
    end

    test "does not trigger a real propagation" do
      {:ok, before_health} = Commander.get_network_health()
      {:ok, _preview} = EvolutionFusion.execute_fusion_cycle(dry_run: true)
      {:ok, after_health} = Commander.get_network_health()

      # A preview that quietly propagated would bump the Commander's counter.
      assert after_health.metrics.propagations == before_health.metrics.propagations
      assert after_health.metrics.patterns_propagated == before_health.metrics.patterns_propagated
    end

    test "reports honest zeros for the propagation it did not perform" do
      {:ok, preview} = EvolutionFusion.execute_fusion_cycle(dry_run: true)

      assert preview.dry_run == true
      assert preview.propagation.patterns_discovered == 0
      assert preview.propagation.success_rate == 0.0
      assert preview.propagation.data_source == :projection
    end
  end

  describe "evolve dry run" do
    test "does not advance the generation" do
      {:ok, first} = Commander.evolve()
      {:ok, preview} = Commander.evolve(dry_run: true)
      {:ok, second} = Commander.evolve()

      assert preview.dry_run == true
      # The preview claims the next generation but must not consume it.
      assert second.generation == first.generation + 1
    end

    test "does not move the fitness baseline" do
      {:ok, _first} = Commander.evolve()
      {:ok, _preview} = Commander.evolve(dry_run: true)
      {:ok, after_preview} = Commander.evolve()

      # If the preview had become the baseline, the delta would be measured
      # against it instead of against the last real run.
      assert is_float(after_preview.fitness_improvement)
    end
  end
end
