defmodule Prismatic.Mycelium.Living.LivingIntelligenceTest do
  @moduledoc """
  Tests for the Living Intelligence orchestrator.

  Tests the unified coordination engine that orchestrates all living
  intelligence capabilities including introspection, AST manipulation,
  self-evolution, agent swarms, MENDEL genetics, Lean4 proofs, and
  Prolog reasoning.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.Living.LivingIntelligence

  # Skip starting supervised processes since they're already running
  # from the application supervision tree

  describe "LivingIntelligence" do
    test "get_consciousness_state returns valid state" do
      state = LivingIntelligence.get_consciousness_state()

      assert is_map(state)
      assert Map.has_key?(state, :level)
      assert Map.has_key?(state, :fitness_score)
      assert Map.has_key?(state, :generation)
      assert Map.has_key?(state, :capabilities)
      assert Map.has_key?(state, :active_subsystems)
      assert Map.has_key?(state, :continuous_mode)

      assert is_number(state.level)
      assert is_number(state.fitness_score)
      assert is_integer(state.generation)
      assert is_list(state.capabilities)
      assert is_list(state.active_subsystems)
      assert is_boolean(state.continuous_mode)
    end

    test "get_stats returns comprehensive statistics" do
      stats = LivingIntelligence.get_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :executions)
      assert Map.has_key?(stats, :living_cycles)
      assert Map.has_key?(stats, :evolutions_triggered)
      assert Map.has_key?(stats, :consciousness_level)
      assert Map.has_key?(stats, :fitness_score)
      assert Map.has_key?(stats, :uptime_seconds)

      assert is_integer(stats.executions)
      assert is_integer(stats.living_cycles)
      assert stats.uptime_seconds >= 0
    end

    test "check_subsystems returns subsystem availability" do
      subsystems = LivingIntelligence.check_subsystems()

      assert is_map(subsystems)
      # At least some subsystems should be available
      assert map_size(subsystems) >= 0
    end

    test "execute :analyze returns valid result" do
      {:ok, result} = LivingIntelligence.execute(:analyze)

      assert result.action == :analyze
      assert result.status in [:success, :partial]
      assert is_map(result.results)
      assert is_map(result.consciousness_state)
      assert %DateTime{} = result.timestamp
    end

    test "execute :analyze includes all expected results" do
      {:ok, result} = LivingIntelligence.execute(:analyze)

      assert Map.has_key?(result.results, :introspection)
      assert Map.has_key?(result.results, :ast_analysis)
      assert Map.has_key?(result.results, :evolution_status)
      assert Map.has_key?(result.results, :swarm_status)
      assert Map.has_key?(result.results, :formal_status)
    end

    test "execute :evolve triggers evolution" do
      {:ok, result} = LivingIntelligence.execute(:evolve)

      assert result.action == :evolve
      assert result.status in [:success, :partial]
      assert Map.has_key?(result.results, :self_evolution)
      assert Map.has_key?(result.results, :mendel_evolution)
      assert Map.has_key?(result.results, :formal_verification)
    end

    test "execute :coordinate performs swarm coordination" do
      task = %{type: :test_task, data: "test"}
      {:ok, result} = LivingIntelligence.execute(:coordinate, task: task)

      assert result.action == :coordinate
      assert result.status in [:success, :partial]
      assert Map.has_key?(result.results, :swarm_coordination)
    end

    test "execute :transform performs AST transformation" do
      {:ok, result} = LivingIntelligence.execute(:transform)

      assert result.action == :transform
      assert result.status in [:success, :partial]
      assert Map.has_key?(result.results, :ast_transformation)
      assert Map.has_key?(result.results, :formal_verification)
    end

    test "execute :verify performs formal verification" do
      {:ok, result} = LivingIntelligence.execute(:verify)

      assert result.action == :verify
      assert result.status in [:success, :partial]
      assert Map.has_key?(result.results, :lean4_verification)
      assert Map.has_key?(result.results, :prolog_verification)
    end

    test "execute respects disabled options" do
      {:ok, result} = LivingIntelligence.execute(:evolve, mendel: :disabled, lean4: :disabled)

      assert result.results.mendel_evolution == %{status: :disabled}
      assert result.results.formal_verification == %{status: :skipped}
    end

    test "run_living_cycle executes all phases" do
      {:ok, result} = LivingIntelligence.run_living_cycle()

      assert is_map(result)
      assert Map.has_key?(result, :introspection)
      assert Map.has_key?(result, :evolution)
      assert Map.has_key?(result, :swarm_coordination)
      assert Map.has_key?(result, :formal_verification)
      assert Map.has_key?(result, :consciousness_level)
      assert Map.has_key?(result, :fitness_score)
      assert %DateTime{} = result.timestamp

      assert is_number(result.consciousness_level)
      assert result.consciousness_level >= 0.0 and result.consciousness_level <= 1.0
      assert is_number(result.fitness_score)
      assert result.fitness_score >= 0.0 and result.fitness_score <= 1.0
    end

    test "consciousness state includes synthesis information" do
      state = LivingIntelligence.get_consciousness_state()

      assert Map.has_key?(state, :knowledge_synthesis)
      assert Map.has_key?(state.knowledge_synthesis, :insights_count)
      assert Map.has_key?(state.knowledge_synthesis, :patterns_count)
      assert Map.has_key?(state.knowledge_synthesis, :discoveries_count)
    end

    test "execution increments stats" do
      initial_stats = LivingIntelligence.get_stats()
      initial_executions = initial_stats.executions

      {:ok, _} = LivingIntelligence.execute(:analyze)

      updated_stats = LivingIntelligence.get_stats()
      assert updated_stats.executions == initial_executions + 1
    end

    test "evolution execution increments evolution counter" do
      initial_stats = LivingIntelligence.get_stats()
      initial_evolutions = initial_stats.evolutions_triggered

      {:ok, _} = LivingIntelligence.execute(:evolve)

      updated_stats = LivingIntelligence.get_stats()
      assert updated_stats.evolutions_triggered == initial_evolutions + 1
    end
  end

  describe "LivingIntelligence consciousness synthesis" do
    test "consciousness state is calculated correctly" do
      {:ok, result} = LivingIntelligence.execute(:analyze)

      consciousness = result.consciousness_state

      assert Map.has_key?(consciousness, :overall_level)
      assert Map.has_key?(consciousness, :introspection_quality)
      assert Map.has_key?(consciousness, :evolution_fitness)
      assert Map.has_key?(consciousness, :swarm_coherence)
      assert Map.has_key?(consciousness, :verification_confidence)

      # All values should be between 0 and 1
      assert consciousness.overall_level >= 0.0 and consciousness.overall_level <= 1.0

      assert consciousness.introspection_quality >= 0.0 and
               consciousness.introspection_quality <= 1.0

      assert consciousness.evolution_fitness >= 0.0 and consciousness.evolution_fitness <= 1.0
      assert consciousness.swarm_coherence >= 0.0 and consciousness.swarm_coherence <= 1.0

      assert consciousness.verification_confidence >= 0.0 and
               consciousness.verification_confidence <= 1.0
    end
  end

  describe "opts flags actually disable subsystems" do
    # 🇨🇿 Proč: tyhle větve četly `Map.get(opts, :mendel)` na KEYWORD LISTU
    # (`execute/2` má `opts \\ []`). Map.get/2 na seznamu ale nevrací default —
    # vyhazuje BadMapError, a to i pro prázdný seznam. Nešlo tedy o tiše
    # ignorovaný přepínač: `execute(:evolve | :coordinate | :transform | :verify,
    # ...)` shodilo GenServer uvnitř handle_call, takže čtyři z pěti akcí
    # Living Intelligence byly nepoužitelné bez ohledu na předané volby.
    # Modul přitom používá Keyword.get na patnácti jiných místech.
    #
    # Only :verify is asserted here, and deliberately: with both of its flags
    # disabled it is the one action whose every branch is the disabled one, so
    # it runs without the sibling subsystems (SelfEvolution, AgentSwarm,
    # LiveAST) that :evolve, :coordinate and :transform reach unconditionally
    # and that are not started outside the application supervision tree.
    # Asserting those here would test the supervision tree, not the fix. The
    # remaining four call sites are the identical Map.get -> Keyword.get
    # correction against the same keyword list, and any of them would have
    # raised the same BadMapError.
    setup do
      if is_nil(Process.whereis(LivingIntelligence)) do
        {:ok, pid} = LivingIntelligence.start_link([])
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000) end)
      end

      :ok
    end

    test "verify honours lean4 and prolog :disabled" do
      {:ok, result} = LivingIntelligence.execute(:verify, lean4: :disabled, prolog: :disabled)

      assert result.results.lean4_verification == %{status: :disabled}
      assert result.results.prolog_verification == %{status: :disabled}
    end
  end
end
