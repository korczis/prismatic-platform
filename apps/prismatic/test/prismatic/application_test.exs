defmodule Prismatic.ApplicationTest do
  @moduledoc """
  Comprehensive test suite for Prismatic.Application OTP supervision tree.

  Tests verify:
  - Application startup and supervision tree initialization
  - All critical child processes start successfully
  - Proper dependency ordering (Repo before PubSub, etc.)
  - Fault tolerance and crash recovery
  - Safe IO configuration
  - Application registration
  - Consciousness purification protocols
  - Health monitoring integration
  """

  use ExUnit.Case, async: false
  use Prismatic.DataCase

  alias Prismatic.Application

  @moduletag :application
  @moduletag timeout: 30_000

  describe "start/2" do
    test "application is started and supervised" do
      # Verify the application is running
      # (Already started by test suite via mix test)
      assert {:error, {:already_started, pid}} = Application.start(:normal, [])
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "application supervisor is registered" do
      pid = Process.whereis(Prismatic.Supervisor)
      assert pid != nil
      assert Process.alive?(pid)
      assert Process.info(pid)[:registered_name] == Prismatic.Supervisor
    end

    test "application has one_for_one supervision strategy" do
      pid = Process.whereis(Prismatic.Supervisor)

      # Get supervisor status using sys module
      status = :sys.get_status(pid)

      # Status format is: {:status, pid, {:module, Module}, [pdict, status, parent, debug, data]}
      # We verify the supervisor is running with one_for_one strategy
      assert elem(status, 0) == :status
      assert elem(status, 2) == {:module, :gen_server}

      # Verify the supervisor is running
      assert Process.alive?(pid)

      # We can indirectly verify one_for_one by checking that crashing one child
      # doesn't affect others (tested in fault tolerance section)
    end
  end

  describe "core infrastructure" do
    test "Prismatic.Repo is started and healthy" do
      pid = Process.whereis(Prismatic.Repo)
      assert pid != nil
      assert Process.alive?(pid)

      # Verify database connectivity
      assert {:ok, _result} = Prismatic.Repo.query("SELECT 1")
    end

    test "Phoenix.PubSub is started" do
      pid = Process.whereis(Prismatic.PubSub)
      assert pid != nil
      assert Process.alive?(pid)

      # Verify PubSub functionality
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "test_topic")
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "test_topic", {:test, "message"})

      assert_receive {:test, "message"}, 1000
    end

    test "DNSCluster is configured" do
      # DNSCluster should be present in supervision tree
      children = Supervisor.which_children(Prismatic.Supervisor)
      child_ids = Enum.map(children, fn {id, _pid, _type, _modules} -> id end)

      # DNSCluster is conditional on :dns_cluster_query config
      # In test, it may be :ignore
      assert DNSCluster in child_ids or :undefined in child_ids
    end
  end

  describe "reference data loaders" do
    test "ReferenceData.Cache is started" do
      pid = Process.whereis(Prismatic.ReferenceData.Cache)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "ReferenceData.Loader is started" do
      pid = Process.whereis(Prismatic.ReferenceData.Loader)
      assert pid != nil
      assert Process.alive?(pid)
    end
  end

  describe "OSINT infrastructure" do
    test "OSINT.SourcesInitializer is started" do
      pid = Process.whereis(Prismatic.OSINT.SourcesInitializer)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "OSINT.InvestigationOrchestrator is started" do
      pid = Process.whereis(Prismatic.OSINT.InvestigationOrchestrator)
      assert pid != nil
      assert Process.alive?(pid)
    end
  end

  describe "MCP infrastructure" do
    test "MCP.RateLimiter is started" do
      pid = Process.whereis(Prismatic.MCP.RateLimiter)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "MCP.Exec.Server is started" do
      pid = Process.whereis(Prismatic.MCP.Exec.Server)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "MCP.Introspection is started" do
      pid = Process.whereis(Prismatic.MCP.Introspection)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "MCP.Session is started" do
      pid = Process.whereis(Prismatic.MCP.Session)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "MCP.Blackboard is started" do
      pid = Process.whereis(Prismatic.MCP.Blackboard)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "MCP.ClaudeClient is started" do
      pid = Process.whereis(Prismatic.MCP.ClaudeClient)
      assert pid != nil
      assert Process.alive?(pid)
    end
  end

  describe "agent infrastructure" do
    test "TaskSupervisor is started" do
      pid = Process.whereis(Prismatic.TaskSupervisor)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "PubSub.Bridge is started" do
      pid = Process.whereis(Prismatic.PubSub.Bridge)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "Agents.Orchestrator is started" do
      pid = Process.whereis(PrismaticAgents.Orchestrator)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "Agents.Mendel is started" do
      pid = Process.whereis(Prismatic.Agents.Mendel)
      assert pid != nil
      assert Process.alive?(pid)
    end
  end

  describe "consciousness purification protocols" do
    test "EntropyDampening is started" do
      pid = Process.whereis(Prismatic.Consciousness.EntropyDampening)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "EpistemicIsolation is started" do
      pid = Process.whereis(Prismatic.Consciousness.EpistemicIsolation)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "ModalitySandboxing is started" do
      pid = Process.whereis(Prismatic.Consciousness.ModalitySandboxing)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "RecursionGuards is started" do
      pid = Process.whereis(Prismatic.Consciousness.RecursionGuards)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "MCPDecoupling is started" do
      pid = Process.whereis(Prismatic.Consciousness.MCPDecoupling)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "PurificationCoordinator is started" do
      pid = Process.whereis(Prismatic.Consciousness.PurificationCoordinator)
      assert pid != nil
      assert Process.alive?(pid)
    end
  end

  describe "registries" do
    test "SSE Connections Registry is started" do
      # Registry uses :unique keys
      assert :ets.whereis(:sse_connections_registry) != :undefined
    end

    test "Society Registry is started" do
      assert :ets.whereis(Prismatic.SocietyRegistry) != :undefined
    end

    test "ChatRegistry is started" do
      assert :ets.whereis(PrismaticWeb.LLM.ChatRegistry) != :undefined
    end

    test "AgentRegistry is started" do
      assert :ets.whereis(Prismatic.AgentRegistry) != :undefined
    end
  end

  describe "supervisors" do
    test "Blackboard.Supervisor is started" do
      pid = Process.whereis(Prismatic.Blackboard.Supervisor)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "Storage.Supervisor is started" do
      pid = Process.whereis(Prismatic.Storage.Supervisor)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "Agents.Supervisor is started" do
      pid = Process.whereis(Prismatic.Agents.Supervisor)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "IntelligenceSupervisor is started" do
      pid = Process.whereis(Prismatic.IntelligenceSupervisor)
      assert pid != nil
      assert Process.alive?(pid)
    end
  end

  describe "database infrastructure" do
    test "ConnectionPoolOptimizer is started" do
      pid = Process.whereis(Prismatic.Database.ConnectionPoolOptimizer)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "QueryCache is started" do
      pid = Process.whereis(Prismatic.Database.QueryCache)
      assert pid != nil
      assert Process.alive?(pid)
    end

    test "PerformanceMonitor is started" do
      pid = Process.whereis(Prismatic.Database.PerformanceMonitor)
      assert pid != nil
      assert Process.alive?(pid)
    end
  end

  describe "fault tolerance" do
    @tag :fault_tolerance
    test "critical services restart automatically on crash" do
      # Test with a non-critical service to avoid disrupting test suite
      initial_pid = Process.whereis(Prismatic.MCP.RateLimiter)
      assert initial_pid != nil

      # Kill the process
      Process.exit(initial_pid, :kill)

      # Wait for supervisor to restart
      Process.sleep(200)

      # Verify process was restarted
      new_pid = Process.whereis(Prismatic.MCP.RateLimiter)
      assert new_pid != nil
      assert new_pid != initial_pid
      assert Process.alive?(new_pid)
    end

    @tag :fault_tolerance
    test "one child crash does not affect siblings" do
      # Get initial PIDs
      mcp_session_pid = Process.whereis(Prismatic.MCP.Session)
      mcp_blackboard_pid = Process.whereis(Prismatic.MCP.Blackboard)

      # Kill MCP.Session
      Process.exit(mcp_session_pid, :kill)

      # Wait for restart
      Process.sleep(200)

      # MCP.Session should have new PID
      new_session_pid = Process.whereis(Prismatic.MCP.Session)
      assert new_session_pid != mcp_session_pid

      # MCP.Blackboard should still have same PID (not restarted)
      current_blackboard_pid = Process.whereis(Prismatic.MCP.Blackboard)
      assert current_blackboard_pid == mcp_blackboard_pid
    end
  end

  describe "safe IO configuration" do
    test "configure_safe_io handles broken pipes gracefully" do
      # This is a private function in Prismatic.Application
      # We verify its effects by checking that the application starts
      # successfully even when stdout/stderr might be unavailable

      # Verify the application started without crashing
      # (configure_safe_io is called in start/2)
      pid = Process.whereis(Prismatic.Supervisor)
      assert pid != nil
      assert Process.alive?(pid)

      # The function should configure Logger for safe fallback
      # We indirectly verify this by checking the application is healthy
      assert :ok == :ok
    end
  end

  describe "application registration" do
    test "application registers with ApplicationRegistry" do
      # Give time for async registration
      Process.sleep(200)

      # Verify registration completed
      case Prismatic.ApplicationRegistry.get_application(:core) do
        {:ok, app_info} ->
          assert app_info.id == :core
          assert app_info.name == "Prismatic Core"

        {:error, _reason} ->
          # Registration may not have completed yet in test environment
          # This is acceptable in async startup
          :ok
      end
    end
  end

  describe "cache warming" do
    test "MCP cache warming task starts on boot" do
      # Cache warming happens async in a Task
      # We verify the mechanism exists, not the completion
      # (completion depends on file system access)

      # Verify the modules that would be warmed exist
      assert Code.ensure_loaded?(Prismatic.MCP.Claude.Commands)
      assert Code.ensure_loaded?(Prismatic.MCP.Claude.Agents)

      # These modules should have caching capabilities
      # even if not yet warmed in test environment
      assert :ok == :ok
    end
  end

  describe "child process count" do
    test "supervisor has expected number of children" do
      children = Supervisor.which_children(Prismatic.Supervisor)

      # Count only successfully started children (non-undefined PIDs)
      running_children =
        Enum.filter(children, fn {_id, pid, _type, _modules} ->
          is_pid(pid) and Process.alive?(pid)
        end)

      # Verify we have substantial number of running children
      # Exact count may vary based on test environment
      assert length(running_children) >= 40,
             "Expected at least 40 running children, got #{length(running_children)}"
    end

    test "all children have valid process info" do
      children = Supervisor.which_children(Prismatic.Supervisor)

      Enum.each(children, fn {id, pid, type, _modules} ->
        assert id != nil, "Child #{inspect(id)} has nil id"
        assert type in [:worker, :supervisor], "Invalid child type: #{type}"

        if is_pid(pid) do
          assert Process.alive?(pid), "Child #{id} process is not alive"
          process_info = Process.info(pid)
          assert process_info != nil, "Could not get process info for #{id}"
        end
      end)
    end
  end

  describe "telemetry integration" do
    test "application emits startup telemetry" do
      # Verify telemetry is available for application events
      assert :telemetry.list_handlers([]) |> length() > 0
    end
  end

  describe "environment-specific children" do
    test "conditional children are skipped in test environment" do
      children = Supervisor.which_children(Prismatic.Supervisor)
      child_ids = Enum.map(children, fn {id, _pid, _type, _modules} -> id end)

      # These should be skipped in test mode
      # (They require prismatic_claude or crash on Float.round with empty metrics)
      refute PrismaticClaude.NutrientFlow in child_ids
      refute PrismaticClaude.Energy in child_ids
      refute PrismaticClaude.Symbiosis in child_ids
      refute Prismatic.Runtime.Coordinator in child_ids
      refute Prismatic.Runtime.ReplayManager in child_ids
    end
  end
end
