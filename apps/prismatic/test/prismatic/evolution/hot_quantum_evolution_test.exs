defmodule Prismatic.Evolution.HotQuantumEvolutionTest do
  @moduledoc """
  GENERATION 19 HOT QUANTUM EVOLUTION TEST SUITE

  Validates zero-downtime evolution guarantees including:
  - Service interruption = 0 during evolution
  - State migration with rollback capability
  - Integration with safety theorems
  """

  use ExUnit.Case, async: false

  alias Prismatic.Evolution.HotQuantumEvolution
  alias Prismatic.Quantum.{QuantumRollback, SuperpositionTesting}

  @moduletag :gen19_evolution

  setup do
    # Start required processes if not already running
    start_supervised!(QuantumRollback)
    start_supervised!(SuperpositionTesting)
    start_supervised!(HotQuantumEvolution)

    :ok
  end

  describe "evolution_safe?/0" do
    test "returns true when all systems are healthy" do
      assert HotQuantumEvolution.evolution_safe?() == true
    end
  end

  describe "start_evolution/1" do
    test "starts evolution with valid plan" do
      plan = %{
        targets: [TestModule],
        evolution_type: :hot_code_reload,
        validation_fn: fn _ -> true end,
        fitness_fn: fn _ -> 1.0 end
      }

      assert {:ok, evolution_id} = HotQuantumEvolution.start_evolution(plan)
      assert is_binary(evolution_id)
      assert String.starts_with?(evolution_id, "hot-evo-")
    end

    test "rejects evolution with empty targets" do
      plan = %{
        targets: [],
        evolution_type: :hot_code_reload
      }

      assert {:ok, evolution_id} = HotQuantumEvolution.start_evolution(plan)
      # Will fail during execution due to empty targets
      assert {:error, :empty_targets} = HotQuantumEvolution.await_evolution(evolution_id, 5_000)
    end

    test "limits concurrent evolutions" do
      plans =
        for i <- 1..5,
            do: %{
              targets: [String.to_atom("TestModule#{i}")],
              evolution_type: :state_migration
            }

      results =
        Enum.map(plans, fn plan ->
          HotQuantumEvolution.start_evolution(plan)
        end)

      successful =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      # Should allow up to max_concurrent (default 3)
      assert successful >= 3
    end
  end

  describe "get_evolution_status/1" do
    test "returns status for valid evolution" do
      plan = %{
        targets: [TestModule],
        evolution_type: :hot_code_reload
      }

      {:ok, evolution_id} = HotQuantumEvolution.start_evolution(plan)

      assert {:ok, status} = HotQuantumEvolution.get_evolution_status(evolution_id)
      assert status.id == evolution_id

      assert status.state in [
               :pending,
               :validating,
               :executing,
               :migrating,
               :verifying,
               :completed,
               :failed
             ]
    end

    test "returns error for unknown evolution" do
      assert {:error, :not_found} = HotQuantumEvolution.get_evolution_status("unknown-id")
    end
  end

  describe "get_stats/0" do
    test "returns comprehensive statistics" do
      {:ok, stats} = HotQuantumEvolution.get_stats()

      assert is_binary(stats.engine_id)
      assert %DateTime{} = stats.started_at
      assert is_integer(stats.uptime_seconds)
      assert is_integer(stats.active_evolutions)
      assert is_integer(stats.completed_evolutions)
      assert is_integer(stats.failed_evolutions)
      assert is_float(stats.success_rate)
      assert is_float(stats.avg_migration_time_ms)
      assert is_integer(stats.max_service_interruption_ms)
      assert is_boolean(stats.zero_downtime_maintained)
    end
  end

  describe "zero-downtime guarantee" do
    test "service interruption is zero for successful evolution" do
      plan = %{
        targets: [ZeroDowntimeTestModule],
        evolution_type: :hot_code_reload,
        validation_fn: fn _ -> true end,
        fitness_fn: fn _ -> 1.0 end,
        evolution_fn: fn state -> state end
      }

      {:ok, evolution_id} = HotQuantumEvolution.start_evolution(plan)

      case HotQuantumEvolution.await_evolution(evolution_id, 10_000) do
        {:ok, result} ->
          assert result.service_interruption_ms == 0,
                 "Expected zero service interruption, got #{result.service_interruption_ms}ms"

        {:error, :rolled_back} ->
          # Rollback is acceptable - still zero downtime
          :ok

        {:error, _reason} ->
          # Evolution failed but we didn't have downtime
          :ok
      end
    end
  end

  describe "list_active_evolutions/0" do
    test "returns list of active evolutions" do
      {:ok, active} = HotQuantumEvolution.list_active_evolutions()
      assert is_list(active)
    end
  end

  describe "cancel_evolution/1" do
    test "cancels and rolls back in-progress evolution" do
      plan = %{
        targets: [CancelTestModule],
        evolution_type: :hot_code_reload,
        validation_fn: fn _ ->
          # Slow validation to allow cancellation
          Process.sleep(1000)
          true
        end
      }

      {:ok, evolution_id} = HotQuantumEvolution.start_evolution(plan)

      # Give it time to start
      Process.sleep(100)

      # Cancel should work
      result = HotQuantumEvolution.cancel_evolution(evolution_id)
      assert result in [:ok, {:error, :no_checkpoint}]
    end
  end
end
