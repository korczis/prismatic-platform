defmodule Prismatic.Mycelium.EvolutionFusionTest do
  @moduledoc """
  Coverage for the evolution-fusion GenServer.

  🇨🇿 Proč tento test existuje:
    `evolution_fusion.ex` prošel rozsáhlým přepisem — výsledky se nově odvozují ze
    skutečného stavu Commanderu a injektovaných patternů místo `:rand` fabrikace,
    včetně nových fallback větví (`data_source: :network | :empty | :unavailable`).
    Modul přitom neměl žádný testovací soubor.

  Assertions are split deliberately:

    * arithmetic that holds regardless of the environment (propagatable counts,
      genetic input/output sizes, confidence bounds) is asserted outright;
    * anything that depends on the optional Mycelium Commander being alive is
      asserted per `data_source`, so the suite states the contract for both the
      available and the unavailable case instead of assuming one of them.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.EvolutionFusion

  setup do
    if is_nil(Process.whereis(EvolutionFusion)) do
      {:ok, pid} = EvolutionFusion.start_link([])

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000)
      end)
    end

    :ok
  end

  describe "status/0" do
    test "reports a map without raising" do
      assert {:ok, status} = EvolutionFusion.status()
      assert is_map(status)
    end
  end

  describe "check_autonomous_triggers/0" do
    test "returns either a trigger atom or nil" do
      assert {:ok, trigger} = EvolutionFusion.check_autonomous_triggers()
      assert is_nil(trigger) or is_atom(trigger)
    end
  end

  describe "inject_mycelial_patterns/1" do
    test "never invents patterns and keeps confidence within bounds" do
      assert {:ok, result} = EvolutionFusion.inject_mycelial_patterns(%{})

      assert is_list(result.patterns)
      assert result.patterns_count == length(result.patterns)
      assert result.injection_confidence >= 0.0
      assert result.injection_confidence <= 1.0

      # Injection is capped at the top 10 patterns by confidence.
      assert result.patterns_count <= 10

      # With nothing injected the confidence must be an honest zero, not a
      # placeholder, and there is no enhancement to expect.
      if result.patterns_count == 0 do
        assert result.injection_confidence == 0.0
        assert result.expected_enhancement == 0.0
      end
    end
  end

  describe "trigger_propagation/2" do
    test "propagatable count is half the applied improvements, rounded down" do
      # This arithmetic is independent of whether the Commander is running, so it
      # is asserted outright rather than per data_source.
      for {improvements, expected} <- [{0, 0}, {1, 1}, {2, 1}, {3, 1}, {7, 3}, {10, 5}] do
        assert {:ok, result} =
                 EvolutionFusion.trigger_propagation(%{improvements_applied: improvements})

        assert result.evolution_improvements_propagated == expected,
               "improvements_applied: #{improvements}"
      end
    end

    test "reports honest zeros when the mycelium network is unavailable" do
      assert {:ok, result} = EvolutionFusion.trigger_propagation(%{improvements_applied: 4})

      case result.data_source do
        :network ->
          assert Map.has_key?(result, :patterns_discovered)

        :unavailable ->
          assert result.patterns_discovered == 0
          assert result.pattern_flows == []
          assert result.success_rate == 0.0
          assert result.network_health == 0.0
          # The count derived from evolution survives even without the network.
          assert result.evolution_improvements_propagated == 2
      end
    end

    test "a missing improvements_applied key defaults to nothing propagatable" do
      assert {:ok, result} = EvolutionFusion.trigger_propagation(%{})
      assert result.evolution_improvements_propagated == 0
    end
  end

  describe "detect_emergence/1" do
    test "emergent_count always matches the reported pattern list" do
      assert {:ok, result} = EvolutionFusion.detect_emergence(%{})

      assert is_list(result.emergent_patterns)
      assert result.emergent_count == length(result.emergent_patterns)
      assert result.collective_behaviors >= 0
      assert result.new_capabilities_count >= 0

      case result.data_source do
        :network ->
          :ok

        :unavailable ->
          assert result.emergent_patterns == []
          assert result.emergent_count == 0
          assert result.collective_behaviors == 0
          assert result.new_capabilities_count == 0
      end
    end
  end

  describe "evolve_patterns_genetically/1" do
    test "counts the flows it was actually given" do
      flows = [
        %{source: :osint, target: :nabla, count: 3, avg_confidence: 0.9},
        %{source: :nabla, target: :catch, count: 2, avg_confidence: 0.8},
        %{source: :catch, target: :societies, count: 1, avg_confidence: 0.7}
      ]

      assert {:ok, result} = EvolutionFusion.evolve_patterns_genetically(%{pattern_flows: flows})

      assert result.original_count == 3
      assert result.evolved_count >= 0
      assert is_float(result.fitness_improvement)
      assert result.mutations_applied >= 0
      assert result.crossovers_applied >= 0
    end

    test "an empty flow list evolves nothing and claims no improvement" do
      assert {:ok, result} = EvolutionFusion.evolve_patterns_genetically(%{pattern_flows: []})

      assert result.original_count == 0
      assert result.evolved_count == 0
      # No baseline fitness means no improvement can be claimed.
      assert result.fitness_improvement == 0.0
    end

    test "a missing pattern_flows key is treated as an empty list" do
      assert {:ok, result} = EvolutionFusion.evolve_patterns_genetically(%{})
      assert result.original_count == 0
    end
  end
end
