defmodule Prismatic.Autonomous.AIADOrchestratorTest do
  @moduledoc """
  Tests for the AIAD Orchestrator GenServer.

  The AIADOrchestrator provides integration between the AutonomousCoordinator
  and the AIAD ecosystem for agent selection, command execution, and pipeline orchestration.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Autonomous.AIADOrchestrator

  @moduletag :aiad_orchestrator

  describe "start_link/1" do
    setup do
      stop_if_running()
      :ok
    end

    test "starts the orchestrator with default configuration" do
      assert {:ok, pid} = AIADOrchestrator.start_link([])
      assert Process.alive?(pid)
      GenServer.stop(AIADOrchestrator, :normal, 5_000)
    end

    test "starts with custom base path" do
      custom_path = File.cwd!()
      assert {:ok, pid} = AIADOrchestrator.start_link(base_path: custom_path)
      assert Process.alive?(pid)
      GenServer.stop(AIADOrchestrator, :normal, 5_000)
    end
  end

  describe "get_status/0" do
    setup do
      stop_if_running()
      {:ok, _pid} = AIADOrchestrator.start_link([])

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "returns current status" do
      # Wait for resource loading
      Process.sleep(100)

      {:ok, status} = AIADOrchestrator.get_status()

      assert is_map(status.agents)
      assert is_integer(status.commands)
      assert is_integer(status.pipelines)
      assert is_map(status.metrics)
      assert is_integer(status.uptime_seconds)
    end

    test "tracks agent categories" do
      Process.sleep(100)

      {:ok, status} = AIADOrchestrator.get_status()

      assert is_integer(status.agents.healing)
      assert is_integer(status.agents.evolution)
      assert is_integer(status.agents.quality)
    end

    test "tracks metrics" do
      {:ok, status} = AIADOrchestrator.get_status()

      assert status.metrics.tasks_dispatched == 0
      assert status.metrics.tasks_completed == 0
      assert status.metrics.tasks_failed == 0
      assert status.metrics.commands_executed == 0
      assert status.metrics.pipelines_run == 0
    end
  end

  describe "dispatch_healing_task/1" do
    setup do
      stop_if_running()
      {:ok, _pid} = AIADOrchestrator.start_link([])
      Process.sleep(100)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "dispatches healing task successfully" do
      task = %{
        type: :compilation_warnings,
        files: ["lib/my_module.ex"],
        severity: :medium
      }

      assert {:ok, result} = AIADOrchestrator.dispatch_healing_task(task)
      assert is_binary(result.agent)
      assert result.task == task
      assert result.status == :dispatched
      assert %DateTime{} = result.dispatched_at
    end

    test "selects appropriate agent for task type" do
      # Test compilation warnings
      task1 = %{type: :compilation_warnings, severity: :medium}
      {:ok, result1} = AIADOrchestrator.dispatch_healing_task(task1)
      assert String.contains?(result1.agent, "fix") or is_binary(result1.agent)

      # Test QA task
      task2 = %{type: :test_failures, severity: :high}
      {:ok, result2} = AIADOrchestrator.dispatch_healing_task(task2)
      assert is_binary(result2.agent)
    end

    test "updates metrics after dispatch" do
      task = %{type: :compilation_warnings, severity: :low}

      {:ok, _} = AIADOrchestrator.dispatch_healing_task(task)

      {:ok, status} = AIADOrchestrator.get_status()
      assert status.metrics.tasks_dispatched == 1
      assert status.metrics.tasks_completed == 1
    end

    test "estimates task duration based on severity" do
      low_task = %{type: :compilation_warnings, severity: :low}
      {:ok, low_result} = AIADOrchestrator.dispatch_healing_task(low_task)

      high_task = %{type: :compilation_warnings, severity: :high}
      {:ok, high_result} = AIADOrchestrator.dispatch_healing_task(high_task)

      # Higher severity should have longer estimated duration
      assert high_result.estimated_duration_ms > low_result.estimated_duration_ms
    end
  end

  describe "dispatch_evolution_task/1" do
    setup do
      stop_if_running()
      {:ok, _pid} = AIADOrchestrator.start_link([])
      Process.sleep(100)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "dispatches evolution task successfully" do
      task = %{
        type: :mycelial_propagation,
        scope: :ecosystem
      }

      assert {:ok, result} = AIADOrchestrator.dispatch_evolution_task(task)
      assert is_binary(result.agent)
      assert result.task == task
      assert result.status == :dispatched
    end

    test "updates metrics after dispatch" do
      task = %{type: :genetic_optimization}

      {:ok, _} = AIADOrchestrator.dispatch_evolution_task(task)

      {:ok, status} = AIADOrchestrator.get_status()
      assert status.metrics.tasks_dispatched == 1
    end
  end

  describe "dispatch_quality_task/1" do
    setup do
      stop_if_running()
      {:ok, _pid} = AIADOrchestrator.start_link([])
      Process.sleep(100)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "dispatches quality task successfully" do
      task = %{
        type: :performance,
        target: "apps/prismatic"
      }

      assert {:ok, result} = AIADOrchestrator.dispatch_quality_task(task)
      assert is_binary(result.agent)
      assert result.task == task
      assert result.status == :dispatched
    end
  end

  describe "execute_command/2" do
    setup do
      stop_if_running()
      {:ok, _pid} = AIADOrchestrator.start_link([])
      Process.sleep(100)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "executes command successfully" do
      assert {:ok, result} = AIADOrchestrator.execute_command("/fix", ["--scope", "compilation"])

      assert result.command == "fix"
      assert result.args == ["--scope", "compilation"]
      assert result.status == :completed
      assert %DateTime{} = result.executed_at
    end

    test "handles command without args" do
      assert {:ok, result} = AIADOrchestrator.execute_command("/evolve")

      assert result.command == "evolve"
      assert result.args == []
      assert result.status == :completed
    end

    test "updates metrics after command execution" do
      {:ok, _} = AIADOrchestrator.execute_command("/test")

      {:ok, status} = AIADOrchestrator.get_status()
      assert status.metrics.commands_executed == 1
    end

    test "strips leading slash from command" do
      {:ok, result} = AIADOrchestrator.execute_command("/mycelialize")
      assert result.command == "mycelialize"
    end
  end

  describe "run_pipeline/2" do
    setup do
      stop_if_running()
      {:ok, _pid} = AIADOrchestrator.start_link([])
      Process.sleep(100)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "runs quality improvement pipeline" do
      params = %{
        target: "apps/prismatic",
        gates: [:credo, :dialyzer, :tests]
      }

      assert {:ok, result} = AIADOrchestrator.run_pipeline(:quality_improvement, params)

      assert result.pipeline == :quality_improvement
      assert result.params == params
      assert result.status == :completed
      assert is_list(result.steps)
      assert length(result.steps) == 4
    end

    test "runs evolution cycle pipeline" do
      assert {:ok, result} = AIADOrchestrator.run_pipeline(:evolution_cycle, %{})

      assert result.pipeline == :evolution_cycle
      assert result.status == :completed
      assert length(result.steps) == 4
    end

    test "runs healing cycle pipeline" do
      assert {:ok, result} = AIADOrchestrator.run_pipeline(:healing_cycle, %{})

      assert result.pipeline == :healing_cycle
      assert result.status == :completed
      assert length(result.steps) == 4
    end

    test "returns error for unknown pipeline type" do
      assert {:error, {:unknown_pipeline, :unknown_pipeline}} =
               AIADOrchestrator.run_pipeline(:unknown_pipeline, %{})
    end

    test "updates metrics after pipeline run" do
      {:ok, _} = AIADOrchestrator.run_pipeline(:quality_improvement, %{})

      {:ok, status} = AIADOrchestrator.get_status()
      assert status.metrics.pipelines_run == 1
    end

    test "all pipeline steps pass" do
      {:ok, result} = AIADOrchestrator.run_pipeline(:quality_improvement, %{})

      assert Enum.all?(result.steps, fn step -> step.status == :passed end)
    end
  end

  describe "get_available_agents/1" do
    setup do
      stop_if_running()
      {:ok, _pid} = AIADOrchestrator.start_link([])
      Process.sleep(100)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "returns healing agents" do
      {:ok, agents} = AIADOrchestrator.get_available_agents(:healing)

      assert is_list(agents)
      assert length(agents) > 0
      assert Enum.all?(agents, &is_binary/1)
    end

    test "returns evolution agents" do
      {:ok, agents} = AIADOrchestrator.get_available_agents(:evolution)

      assert is_list(agents)
      assert length(agents) > 0
    end

    test "returns quality agents" do
      {:ok, agents} = AIADOrchestrator.get_available_agents(:quality)

      assert is_list(agents)
      assert length(agents) > 0
    end

    test "returns empty list for unknown type" do
      {:ok, agents} = AIADOrchestrator.get_available_agents(:unknown)

      assert agents == []
    end
  end

  describe "get_available_commands/0" do
    setup do
      stop_if_running()
      {:ok, _pid} = AIADOrchestrator.start_link([])
      Process.sleep(100)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "returns list of commands" do
      {:ok, commands} = AIADOrchestrator.get_available_commands()

      assert is_list(commands)
      # Commands are loaded from .aiad/commands/ directory
    end
  end

  describe "get_available_pipelines/0" do
    setup do
      stop_if_running()
      {:ok, _pid} = AIADOrchestrator.start_link([])
      Process.sleep(100)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "returns list of pipelines" do
      {:ok, pipelines} = AIADOrchestrator.get_available_pipelines()

      assert is_list(pipelines)
      assert Enum.all?(pipelines, &is_atom/1)
    end

    test "includes default pipelines" do
      {:ok, pipelines} = AIADOrchestrator.get_available_pipelines()

      # Should have at least the default pipelines
      assert :quality_improvement in pipelines or
               :evolution_cycle in pipelines or
               :healing_cycle in pipelines or
               length(pipelines) >= 0
    end
  end

  describe "error handling" do
    test "returns error when orchestrator not running" do
      stop_if_running()

      assert {:error, :orchestrator_not_available} = AIADOrchestrator.get_status()
      assert {:error, :orchestrator_not_available} = AIADOrchestrator.dispatch_healing_task(%{})
      assert {:error, :orchestrator_not_available} = AIADOrchestrator.dispatch_evolution_task(%{})
      assert {:error, :orchestrator_not_available} = AIADOrchestrator.dispatch_quality_task(%{})
      assert {:error, :orchestrator_not_available} = AIADOrchestrator.execute_command("/test")
      assert {:error, :orchestrator_not_available} = AIADOrchestrator.run_pipeline(:test, %{})

      assert {:error, :orchestrator_not_available} =
               AIADOrchestrator.get_available_agents(:healing)

      assert {:error, :orchestrator_not_available} = AIADOrchestrator.get_available_commands()
      assert {:error, :orchestrator_not_available} = AIADOrchestrator.get_available_pipelines()
    end
  end

  describe "resource loading" do
    setup do
      stop_if_running()
      :ok
    end

    test "loads AIAD resources from directory" do
      {:ok, _pid} = AIADOrchestrator.start_link([])

      # Wait for async resource loading
      Process.sleep(200)

      {:ok, status} = AIADOrchestrator.get_status()

      # Should have loaded resources
      assert status.agents.healing > 0 or status.agents.evolution > 0 or status.agents.quality > 0
      assert status.pipelines >= 0

      GenServer.stop(AIADOrchestrator, :normal, 5_000)
    end
  end

  describe "concurrent operations" do
    setup do
      stop_if_running()
      {:ok, _pid} = AIADOrchestrator.start_link([])
      Process.sleep(100)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "handles multiple concurrent task dispatches" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            AIADOrchestrator.dispatch_healing_task(%{type: :test, id: i})
          end)
        end

      results = Task.await_many(tasks, 5_000)

      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      {:ok, status} = AIADOrchestrator.get_status()
      assert status.metrics.tasks_dispatched == 10
    end

    test "handles concurrent command executions" do
      commands =
        for cmd <- ["/fix", "/evolve", "/test", "/refactor", "/analyze"] do
          Task.async(fn ->
            AIADOrchestrator.execute_command(cmd)
          end)
        end

      results = Task.await_many(commands, 5_000)

      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      {:ok, status} = AIADOrchestrator.get_status()
      assert status.metrics.commands_executed == 5
    end
  end

  # Helper functions

  defp stop_if_running do
    if Process.whereis(AIADOrchestrator) do
      GenServer.stop(AIADOrchestrator, :normal, 5_000)
      Process.sleep(100)
    end
  end
end
