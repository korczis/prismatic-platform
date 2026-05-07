defmodule Prismatic.Kernel.AiPlatformIntegrationTest do
  @moduledoc """
  Core AI Platform integration testing for the Prismatic AI Interface System.

  Tests the coordination between all AI Platform components:
  - PromptGenerator, AgentDeployer, BlackboardSync, LlmOptimizer, SocietyCoordinator
  """

  use ExUnit.Case, async: false
  use PrismaticWeb.ConnCase

  alias Prismatic.Kernel.AiPlatform
  alias Prismatic.Kernel.AiPlatform.{
    AgentDeployer,
    BlackboardSync,
    LlmOptimizer,
    PromptGenerator,
    SocietyCoordinator
  }

  @moduletag :integration
  @moduletag :ai_platform
  @test_timeout 30_000

  setup_all do
    # Ensure AI Platform is running
    {:ok, _} = start_supervised(Prismatic.Kernel.AiPlatform)

    # Subscribe to AI Platform events
    Phoenix.PubSub.subscribe(Prismatic.Kernel.PubSub, "ai_platform:*")

    :ok
  end

  setup do
    # Reset system state
    :ok = AiPlatform.emergency_stop()
    :ok = AiPlatform.set_auto_mode(true)
    :ok
  end

  describe "AI Platform Coordination" do
    @tag timeout: @test_timeout
    test "complete system sync workflow validates all components" do
      # 1. Trigger full system sync
      :ok = AiPlatform.auto_sync_systems()

      # 2. Verify all components report healthy status
      status = AiPlatform.get_status()
      assert status.auto_mode == true
      assert status.status == :healthy
      assert status.metrics.sync_count > 0

      # 3. Verify individual component status
      assert PromptGenerator.get_status() == :healthy
      assert AgentDeployer.get_status() == :healthy
      assert BlackboardSync.get_status() == :healthy
      assert LlmOptimizer.get_status() == :healthy
      assert SocietyCoordinator.get_status() == :healthy
    end

    @tag timeout: @test_timeout
    test "emergency stop cascades across all systems" do
      # 1. Start operations
      :ok = AiPlatform.auto_sync_systems()

      # 2. Trigger emergency stop
      :ok = AiPlatform.emergency_stop()

      # 3. Verify system status reflects emergency state
      status = AiPlatform.get_status()
      assert status.auto_mode == false
      assert status.status == :emergency_stopped
    end

    @tag timeout: @test_timeout
    test "health monitoring integration detects component issues" do
      # 1. Get initial health status
      initial_status = AiPlatform.get_status()
      assert initial_status.status == :healthy

      # 2. Simulate component stress with concurrent operations
      tasks = for _i <- 1..5 do
        Task.async(fn ->
          :ok = AiPlatform.auto_sync_systems()
          AiPlatform.get_status()
        end)
      end

      # 3. Wait for all tasks and verify system remains stable
      results = Enum.map(tasks, &Task.await(&1, @test_timeout))

      Enum.each(results, fn status ->
        assert status.status in [:healthy, :degraded]
        refute status.status == :unhealthy
      end)

      # 4. Verify system recovers to healthy state
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2_000 -> :ok
      end
      final_status = AiPlatform.get_status()
      assert final_status.status == :healthy
    end
  end
end
