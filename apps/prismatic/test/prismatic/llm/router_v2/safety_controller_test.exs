defmodule Prismatic.LLM.RouterV2.SafetyControllerTest do
  @moduledoc """
  Tests for SafetyController - genetic optimization safety mechanisms.

  CHARLIE SQUAD - Critical safety path testing for LLM genetic routing.

  Tests cover:
  - Safety mode transitions (normal -> cautious -> locked)
  - Fitness degradation detection and alerting
  - Emergency rollback trigger conditions
  - Rate limiting enforcement
  - Genome parameter validation

  Note: These are integration tests requiring full application context.
  Tag with @moduletag :integration to skip in fast unit test runs.
  """

  use ExUnit.Case, async: false

  alias Prismatic.LLM.RouterV2.SafetyController
  alias Prismatic.LLM.RouterV2.Genome

  @moduletag :integration

  setup do
    # Ensure Finch pool is available for MCP client
    unless Process.whereis(Prismatic.Finch) do
      # Skip tests if Finch not available
      {:ok, skip: true}
    else
      # Stop any existing SafetyController
      if GenServer.whereis(SafetyController) do
        GenServer.stop(SafetyController, :normal, 5000)
      end

      # Start fresh SafetyController with test config
      config = [
        fitness_degradation_alert_threshold: 0.15,
        fitness_degradation_rollback_threshold: 0.25,
        min_evolution_interval_ms: 50,
        max_consecutive_mutations: 3,
        lock_duration_after_rollback_ms: 100,
        enable_auto_rollback: false
      ]

      case SafetyController.start_link(config) do
        {:ok, pid} ->
          on_exit(fn ->
            if Process.alive?(pid) do
              GenServer.stop(pid, :normal, 5000)
            end
          end)

          {:ok, controller_pid: pid}

        {:error, _reason} ->
          {:ok, skip: true}
      end
    end
  end

  describe "can_evolve?/0" do
    @tag :integration
    test "returns true in normal mode with no recent evolution", context do
      if context[:skip], do: :ok, else: assert(SafetyController.can_evolve?() == true)
    end

    test "returns false when rate limited" do
      # Simulate a recent evolution
      SafetyController.record_evolution(0.8, 0.82)

      # Should be rate limited now
      assert SafetyController.can_evolve?() == false

      # Wait for rate limit to expire
      Process.sleep(60)
      assert SafetyController.can_evolve?() == true
    end

    test "returns false after max consecutive mutations without improvement" do
      # Simulate mutations without improvement
      SafetyController.record_evolution(0.8, 0.8)
      Process.sleep(60)
      SafetyController.record_evolution(0.8, 0.79)
      Process.sleep(60)
      SafetyController.record_evolution(0.79, 0.78)
      Process.sleep(60)

      # Should be blocked after 3 consecutive non-improving mutations
      assert SafetyController.can_evolve?() == false
    end
  end

  describe "record_evolution/2" do
    test "returns :ok on fitness improvement" do
      SafetyController.set_baseline(0.7)

      result = SafetyController.record_evolution(0.7, 0.75)

      assert result == :ok

      status = SafetyController.get_status()
      assert status.safety_mode == :normal
      assert status.consecutive_mutations == 0
    end

    test "returns :ok but increments counter on no improvement" do
      SafetyController.set_baseline(0.8)

      result = SafetyController.record_evolution(0.8, 0.79)

      assert result == :ok

      status = SafetyController.get_status()
      assert status.consecutive_mutations == 1
    end

    test "switches to cautious mode on alert threshold breach" do
      SafetyController.set_baseline(1.0)

      # 17% degradation (above 15% alert threshold)
      result = SafetyController.record_evolution(1.0, 0.83)

      assert result == :ok

      status = SafetyController.get_status()
      assert status.safety_mode == :cautious
    end

    test "returns :rollback_required on critical degradation" do
      SafetyController.set_baseline(1.0)

      # 30% degradation (above 25% rollback threshold)
      result = SafetyController.record_evolution(1.0, 0.70)

      assert result == :rollback_required

      status = SafetyController.get_status()
      assert status.safety_mode == :locked
      assert status.rollback_count == 1
    end
  end

  describe "validate_genome/1" do
    test "returns :ok for valid genome within bounds" do
      genome = Genome.default()

      assert SafetyController.validate_genome(genome) == :ok
    end

    test "returns error for genome with out-of-bounds values" do
      genome = Genome.default()

      # Manually create an invalid genome with out-of-bounds threshold
      invalid_genes =
        Map.update!(genome.genes, :threshold, fn gene ->
          %{gene | value: 0.50}
        end)

      invalid_genome = %{genome | genes: invalid_genes}

      result = SafetyController.validate_genome(invalid_genome)
      assert {:error, violations} = result
      assert :threshold in violations
    end
  end

  describe "emergency_rollback/1" do
    test "locks the system and records reason" do
      result = SafetyController.emergency_rollback("test emergency")

      assert result == :ok

      status = SafetyController.get_status()
      assert status.safety_mode == :locked
      assert status.rollback_count == 1
    end
  end

  describe "get_status/0" do
    test "returns comprehensive status map" do
      status = SafetyController.get_status()

      assert Map.has_key?(status, :safety_mode)
      assert Map.has_key?(status, :baseline_fitness)
      assert Map.has_key?(status, :consecutive_mutations)
      assert Map.has_key?(status, :last_evolution)
      assert Map.has_key?(status, :rollback_count)
      assert Map.has_key?(status, :can_evolve)
    end
  end

  describe "unlock/0" do
    test "unlocks a locked system to cautious mode" do
      # Lock the system
      SafetyController.emergency_rollback("test lock")

      status = SafetyController.get_status()
      assert status.safety_mode == :locked

      # Unlock
      result = SafetyController.unlock()
      assert result == :ok

      status = SafetyController.get_status()
      assert status.safety_mode == :cautious
    end

    test "returns error when not locked" do
      result = SafetyController.unlock()
      assert result == {:error, :not_locked}
    end
  end

  describe "get_mutation_rate_modifier/0" do
    test "returns 1.0 in normal mode" do
      assert SafetyController.get_mutation_rate_modifier() == 1.0
    end

    test "returns 0.5 in cautious mode" do
      SafetyController.set_baseline(1.0)
      SafetyController.record_evolution(1.0, 0.83)

      assert SafetyController.get_mutation_rate_modifier() == 0.5
    end

    test "returns 0.0 in locked mode" do
      SafetyController.emergency_rollback("test lock")

      assert SafetyController.get_mutation_rate_modifier() == 0.0
    end
  end

  describe "set_baseline/1" do
    test "updates baseline fitness" do
      SafetyController.set_baseline(0.95)

      status = SafetyController.get_status()
      assert status.baseline_fitness == 0.95
    end
  end

  describe "safety mode transitions" do
    test "normal -> cautious -> locked -> cautious (via unlock)" do
      # Start in normal
      status = SafetyController.get_status()
      assert status.safety_mode == :normal

      # Trigger cautious
      SafetyController.set_baseline(1.0)
      SafetyController.record_evolution(1.0, 0.83)

      status = SafetyController.get_status()
      assert status.safety_mode == :cautious

      # Trigger locked via critical degradation
      Process.sleep(60)
      SafetyController.record_evolution(0.83, 0.60)

      status = SafetyController.get_status()
      assert status.safety_mode == :locked

      # Unlock to cautious
      SafetyController.unlock()

      status = SafetyController.get_status()
      assert status.safety_mode == :cautious
    end

    test "improvement resets to normal mode" do
      SafetyController.set_baseline(0.8)

      # Go to cautious
      SafetyController.record_evolution(0.8, 0.67)

      status = SafetyController.get_status()
      assert status.safety_mode == :cautious

      # Improve
      Process.sleep(60)
      SafetyController.record_evolution(0.67, 0.85)

      status = SafetyController.get_status()
      assert status.safety_mode == :normal
      assert status.consecutive_mutations == 0
    end
  end
end
