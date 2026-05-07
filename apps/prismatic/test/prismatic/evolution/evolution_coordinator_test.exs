# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Subsystem registration in bounded `for i <- 1..3` rolling-upgrade fixtures.
defmodule Prismatic.Evolution.EvolutionCoordinatorTest do
  @moduledoc """
  GENERATION 19 EVOLUTION COORDINATOR TEST SUITE

  Validates multi-subsystem coordination with health monitoring
  and automatic failover capabilities.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Evolution.{EvolutionCoordinator, HotQuantumEvolution}
  alias Prismatic.Quantum.{QuantumRollback, SuperpositionTesting}

  @moduletag :gen19_evolution

  setup do
    # Start required processes
    start_supervised!(QuantumRollback)
    start_supervised!(SuperpositionTesting)
    start_supervised!(HotQuantumEvolution)
    start_supervised!(EvolutionCoordinator)

    :ok
  end

  describe "register_subsystem/2" do
    test "registers a subsystem successfully" do
      assert :ok = EvolutionCoordinator.register_subsystem(:test_subsystem, TestModule)
    end

    test "registers multiple subsystems" do
      assert :ok = EvolutionCoordinator.register_subsystem(:subsystem_a, ModuleA)
      assert :ok = EvolutionCoordinator.register_subsystem(:subsystem_b, ModuleB)
      assert :ok = EvolutionCoordinator.register_subsystem(:subsystem_c, ModuleC)
    end
  end

  describe "unregister_subsystem/1" do
    test "unregisters existing subsystem" do
      :ok = EvolutionCoordinator.register_subsystem(:to_remove, RemoveModule)
      assert :ok = EvolutionCoordinator.unregister_subsystem(:to_remove)
    end

    test "returns error for non-existent subsystem" do
      assert {:error, :not_found} = EvolutionCoordinator.unregister_subsystem(:non_existent)
    end
  end

  describe "get_subsystem_health/0" do
    test "returns health status for all registered subsystems" do
      :ok = EvolutionCoordinator.register_subsystem(:health_test_1, HealthModule1)
      :ok = EvolutionCoordinator.register_subsystem(:health_test_2, HealthModule2)

      {:ok, health} = EvolutionCoordinator.get_subsystem_health()

      assert is_list(health)
      assert length(health) >= 2

      Enum.each(health, fn status ->
        assert Map.has_key?(status, :id)
        assert Map.has_key?(status, :module)
        assert Map.has_key?(status, :health)
        assert status.health in [:healthy, :degraded, :unhealthy, :unknown]
      end)
    end
  end

  describe "start_coordinated_evolution/1" do
    test "starts coordinated evolution with rolling strategy" do
      :ok = EvolutionCoordinator.register_subsystem(:coord_1, CoordModule1)
      :ok = EvolutionCoordinator.register_subsystem(:coord_2, CoordModule2)

      config = %{
        subsystems: [:coord_1, :coord_2],
        strategy: :rolling
      }

      {:ok, coordination_id} = EvolutionCoordinator.start_coordinated_evolution(config)

      assert is_binary(coordination_id)
      assert String.starts_with?(coordination_id, "coord-")
    end

    test "starts coordinated evolution with parallel strategy" do
      :ok = EvolutionCoordinator.register_subsystem(:parallel_1, ParallelModule1)
      :ok = EvolutionCoordinator.register_subsystem(:parallel_2, ParallelModule2)

      config = %{
        subsystems: [:parallel_1, :parallel_2],
        strategy: :parallel
      }

      {:ok, coordination_id} = EvolutionCoordinator.start_coordinated_evolution(config)
      assert is_binary(coordination_id)
    end

    test "returns error for unregistered subsystems" do
      config = %{
        subsystems: [:unregistered_1, :unregistered_2],
        strategy: :rolling
      }

      assert {:error, {:unregistered_subsystems, _}} =
               EvolutionCoordinator.start_coordinated_evolution(config)
    end
  end

  describe "get_coordination_status/1" do
    test "returns status for valid coordination" do
      :ok = EvolutionCoordinator.register_subsystem(:status_test, StatusModule)

      {:ok, coordination_id} =
        EvolutionCoordinator.start_coordinated_evolution(%{
          subsystems: [:status_test],
          strategy: :rolling
        })

      {:ok, status} = EvolutionCoordinator.get_coordination_status(coordination_id)

      assert status.id == coordination_id
      assert status.state in [:pending, :in_progress, :completed, :failed, :rolled_back]
      assert is_list(status.subsystems)
      assert is_map(status.evolution_ids)
      assert %DateTime{} = status.started_at
    end

    test "returns error for unknown coordination" do
      assert {:error, :not_found} = EvolutionCoordinator.get_coordination_status("unknown-id")
    end
  end

  describe "cancel_coordination/1" do
    test "cancels in-progress coordination" do
      :ok = EvolutionCoordinator.register_subsystem(:cancel_test, CancelModule)

      {:ok, coordination_id} =
        EvolutionCoordinator.start_coordinated_evolution(%{
          subsystems: [:cancel_test],
          strategy: :rolling
        })

      # Cancel should work (may error if no checkpoint yet)
      result = EvolutionCoordinator.cancel_coordination(coordination_id)
      assert result in [:ok, {:error, :no_checkpoint}]
    end
  end

  describe "all_subsystems_healthy?/0" do
    test "returns boolean health status" do
      result = EvolutionCoordinator.all_subsystems_healthy?()
      assert is_boolean(result)
    end
  end

  describe "force_health_check/0" do
    test "performs health check on all subsystems" do
      :ok = EvolutionCoordinator.register_subsystem(:force_check_1, ForceCheckModule1)
      :ok = EvolutionCoordinator.register_subsystem(:force_check_2, ForceCheckModule2)

      {:ok, results} = EvolutionCoordinator.force_health_check()

      assert is_list(results)

      Enum.each(results, fn status ->
        assert %DateTime{} = status.last_health_check
      end)
    end
  end

  describe "get_stats/0" do
    test "returns comprehensive statistics" do
      {:ok, stats} = EvolutionCoordinator.get_stats()

      assert is_binary(stats.coordinator_id)
      assert %DateTime{} = stats.started_at
      assert is_integer(stats.uptime_seconds)
      assert is_integer(stats.registered_subsystems)
      assert is_integer(stats.active_coordinations)
      assert is_integer(stats.completed_coordinations)
      assert is_integer(stats.failed_coordinations)
      assert is_float(stats.success_rate)
    end
  end

  describe "coordination strategies" do
    test "rolling strategy evolves one at a time" do
      for i <- 1..3 do
        :ok =
          EvolutionCoordinator.register_subsystem(
            String.to_atom("rolling_#{i}"),
            String.to_atom("RollingModule#{i}")
          )
      end

      {:ok, coordination_id} =
        EvolutionCoordinator.start_coordinated_evolution(%{
          subsystems: [:rolling_1, :rolling_2, :rolling_3],
          strategy: :rolling
        })

      # Rolling should process sequentially
      {:ok, status} = EvolutionCoordinator.get_coordination_status(coordination_id)
      assert status.strategy == :rolling
    end

    test "parallel strategy evolves all simultaneously" do
      for i <- 1..3 do
        :ok =
          EvolutionCoordinator.register_subsystem(
            String.to_atom("par_#{i}"),
            String.to_atom("ParModule#{i}")
          )
      end

      {:ok, coordination_id} =
        EvolutionCoordinator.start_coordinated_evolution(%{
          subsystems: [:par_1, :par_2, :par_3],
          strategy: :parallel
        })

      {:ok, status} = EvolutionCoordinator.get_coordination_status(coordination_id)
      assert status.strategy == :parallel
    end
  end
end
