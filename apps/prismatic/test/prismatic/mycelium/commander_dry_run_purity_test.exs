defmodule Prismatic.Mycelium.CommanderDryRunPurityTest do
  @moduledoc """
  Pins the dry-run contract of `Commander.evolve/1`.

  🇨🇿 **Proč**: dry-run větev volá `execute_evolution/3` a jen výsledek označí
  `dry_run: true`, aby náhled vracel tatáž měřená čísla jako ostrý běh. To stojí
  na tvrzení, že `execute_evolution/3` stav pouze čte. Dokud to bylo jen
  v komentáři, mohla budoucí změna v něm nebo v jeho volaných
  (`detect_network_issues/2`, `calculate_network_health/2`) tiše způsobit, že
  `dry_run: true` začne provádět reálné akce. Tenhle test to drží.

  The Commander registers under a global name and no supervisor owns it here, so
  this module runs serially.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander

  setup do
    case Process.whereis(Commander) do
      nil ->
        {:ok, pid} = Commander.start_link([])
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5000) end)
        :ok

      _pid ->
        :ok
    end
  end

  describe "evolve/1 dry run" do
    test "does not advance the stored generation" do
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
