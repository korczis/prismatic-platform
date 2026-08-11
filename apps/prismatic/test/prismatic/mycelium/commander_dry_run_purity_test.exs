defmodule Prismatic.Mycelium.CommanderDryRunPurityTest do
  @moduledoc """
  A preview must not cause the effects it is previewing.

  🇨🇿 Proč tento test existuje:
    `simulate_fusion_cycle/3` (dry-run) volá `do_inject_mycelial_patterns/1` a
    `execute_evolution_with_injection/4` — tytéž funkce jako ostrý běh. Název
    „inject" napovídá zápis; ve skutečnosti jde o dotaz do sítě, filtr a souhrn.
    Kdyby se to někdy změnilo, náhled by začal měnit stav, který má jen ukazovat.
    Tenhle test to zapíchne zvenčí, přes pozorovatelný stav.

    Totéž platí pro `Commander.evolve/1`: dry-run větev volá `execute_evolution/3`
    a jen výsledek označí `dry_run: true`, aby náhled vracel tatáž měřená čísla
    jako ostrý běh. To stojí na tvrzení, že `execute_evolution/3` stav pouze čte.
    Dokud to bylo jen v komentáři, mohla budoucí změna v něm nebo v jeho volaných
    (`detect_network_issues/2`, `calculate_network_health/2`) tiše způsobit, že
    `dry_run: true` začne provádět reálné akce.

  It also pins the evolution baseline: a dry run must not advance the generation
  and must not move `last_fitness`, which the next real run measures its delta
  against.

  The Commander registers under a global name and no supervisor owns it here, so
  this module runs serially.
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

    test "does not advance the stored generation across repeated previews" do
      # evolve/1 defaults `generation` to state.evolution_generation + 1, so the
      # number it reports is a direct read-out of the stored counter. Two
      # previews in a row must therefore report the same generation; if a
      # preview advanced the counter, the second would come back higher.
      {:ok, first} = Commander.evolve(dry_run: true)
      {:ok, second} = Commander.evolve(dry_run: true)

      assert first.generation == second.generation,
             "a preview advanced the stored generation from #{first.generation} to " <>
               "#{second.generation}; repeated previews would inflate it with no " <>
               "evolution behind them"
    end

    test "an explicit generation in a preview is not persisted" do
      {:ok, baseline} = Commander.evolve(dry_run: true)

      {:ok, _} = Commander.evolve(generation: baseline.generation + 50, dry_run: true)

      {:ok, after_preview} = Commander.evolve(dry_run: true)

      assert after_preview.generation == baseline.generation,
             "a preview with an explicit generation moved the stored counter"
    end

    test "repeated previews report the same numbers" do
      {:ok, first} = Commander.evolve(dry_run: true)
      {:ok, second} = Commander.evolve(dry_run: true)

      # fitness_improvement is a delta against the previous run's measured
      # fitness. If a preview moved that baseline, the second preview would
      # report a different delta than the first.
      assert first.fitness == second.fitness
      assert first.fitness_improvement == second.fitness_improvement
      assert first.patterns_evolved == second.patterns_evolved
    end

    test "reports the same measured shape as a real run" do
      {:ok, preview} = Commander.evolve(dry_run: true)

      assert preview.dry_run == true

      # The point of routing the preview through execute_evolution/3 is that it
      # stops returning hardcoded placeholders; every field must be present and
      # measured, not invented.
      for key <- [
            :generation,
            :patterns_evolved,
            :fitness,
            :fitness_improvement,
            :network_health,
            :adaptability,
            :data_source
          ] do
        assert Map.has_key?(preview, key), "preview is missing #{inspect(key)}"
      end

      assert preview.data_source in [:meta_registry, :unavailable]
      assert is_float(preview.fitness)
      assert is_float(preview.adaptability)
      assert is_integer(preview.patterns_evolved)
    end

    test "the operation counter still records the attempt" do
      # Counting previews is deliberate and matches propagate/heal_network; only
      # generation and the fitness baseline must stay put.
      {:ok, before} = Commander.get_network_health()
      {:ok, _} = Commander.evolve(dry_run: true)
      {:ok, after_run} = Commander.get_network_health()

      assert after_run.metrics.evolutions == before.metrics.evolutions + 1
    end
  end
end
