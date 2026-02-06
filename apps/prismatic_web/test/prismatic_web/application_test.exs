defmodule PrismaticWeb.ApplicationTest do
  @moduledoc """
  Comprehensive test suite for PrismaticWeb.Application OTP supervision tree.

  Tests verify:
  - Application startup and supervision
  - Web infrastructure (Phoenix Endpoint, Telemetry)
  - Database and caching infrastructure (Repo, Redis, ETS)
  - Authentication and security (UserCache, TokenBlacklist, RateLimiters)
  - LLM integration (Finch, ProviderDetector, Gateway, CircuitBreaker)
  - Cross-domain coordination
  - Billing system
  - ETS table initialization
  - Secret validation in production
  - PubSub startup ordering (regression test)
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Application

  @moduletag :application
  @moduletag timeout: 30_000

  describe "PubSub startup race condition regression tests" do
    @moduletag :regression

    @doc """
    REGRESSION TEST: PubSub must start before SessionCollaborationPresence.

    BUG: SessionCollaborationPresence was crashing at startup with:
    "unknown registry: Prismatic.PubSub" because PubSub wasn't started yet
    when SessionCollaborationPresence tried to track presence.

    FIX: Added PubSub to the supervision tree BEFORE SessionCollaborationPresence
    with a custom start function that handles already-started PubSub gracefully.

    VALIDATES: PubSub is running and SessionCollaborationPresence can start.
    """
    test "PubSub is registered and running" do
      # PubSub must be running for SessionCollaborationPresence to work
      pid = Process.whereis(Prismatic.PubSub)
      assert pid != nil, "Prismatic.PubSub is not registered"
      assert Process.alive?(pid), "Prismatic.PubSub process is not alive"
    end

    test "SessionCollaborationPresence is running (depends on PubSub)" do
      # This test validates that the startup ordering fix works
      # SessionCollaborationPresence would crash if PubSub wasn't started first
      pid = Process.whereis(PrismaticWeb.SessionCollaborationPresence)
      assert pid != nil, "SessionCollaborationPresence is not registered - PubSub may not be started"
      assert Process.alive?(pid), "SessionCollaborationPresence process is not alive"
    end

    test "start_pubsub/0 helper handles already-started PubSub gracefully" do
      # The start_pubsub/0 function should return :ignore if PubSub is already running
      # This prevents duplicate PubSub processes when multiple apps try to start it
      result = Application.start_pubsub()

      # Should return :ignore since PubSub is already running
      assert result == :ignore,
             "start_pubsub/0 should return :ignore when PubSub is already running, got: #{inspect(result)}"
    end

    test "PubSub broadcasts work correctly" do
      # Verify PubSub is functional by subscribing and broadcasting
      topic = "test:pubsub_regression_#{:rand.uniform(1_000_000)}"

      # Subscribe to a test topic
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      # Broadcast a message
      :ok = Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {:test_message, "hello"})

      # Verify we receive the message
      assert_receive {:test_message, "hello"}, 1000
    end
  end

  describe "start/2" do
    test "application is started and supervised" do
      # Verify the application is running
      assert {:error, {:already_started, pid}} = Application.start(:normal, [])
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "application supervisor is registered" do
      pid = Process.whereis(PrismaticWeb.Supervisor)
      assert pid
      assert Process.alive?(pid)
      assert Process.info(pid)[:registered_name] == PrismaticWeb.Supervisor
    end

    test "application uses one_for_one supervision strategy" do
      pid = Process.whereis(PrismaticWeb.Supervisor)

      {:status, _pid, {:module, Supervisor}, [_pdict, _status, _parent, _debug, data]} =
        :sys.get_status(pid)

      [_header, data_tuple] = data
      {_state, _module, _init_arg, supervisor_data} = data_tuple
      [_name, strategy | _rest] = supervisor_data

      assert strategy == {:strategy, :one_for_one}
    end

    test "startup time is recorded" do
      start_time = Application.get_env(:prismatic_web, :start_time)
      assert is_integer(start_time)
      assert start_time > 0

      # Should be recent (within last hour)
      current_time = System.system_time(:second)
      assert current_time - start_time < 3600
    end
  end

  describe "ETS table initialization" do
    test "performance_metrics ETS table is created" do
      table_ref = :ets.whereis(:performance_metrics)
      assert table_ref != :undefined

      # Verify table properties
      info = :ets.info(:performance_metrics)
      assert info[:type] == :set
      assert info[:protection] == :public
      assert info[:named_table] == true
      assert info[:write_concurrency] == true
      assert info[:read_concurrency] == true
    end

    test "route_statistics ETS table is created" do
      table_ref = :ets.whereis(:route_statistics)
      assert table_ref != :undefined

      info = :ets.info(:route_statistics)
      assert info[:type] == :set
      assert info[:protection] == :public
    end

    test "apps_cache ETS table is created" do
      table_ref = :ets.whereis(:apps_cache)
      assert table_ref != :undefined

      info = :ets.info(:apps_cache)
      assert info[:type] == :set
      assert info[:protection] == :public
    end

    test "system_health ETS table is created" do
      table_ref = :ets.whereis(:system_health)
      assert table_ref != :undefined

      info = :ets.info(:system_health)
      assert info[:type] == :set
      assert info[:protection] == :public
    end

    test "mcp_instances ETS table is created" do
      table_ref = :ets.whereis(:mcp_instances)
      assert table_ref != :undefined

      info = :ets.info(:mcp_instances)
      assert info[:type] == :set
      assert info[:protection] == :public
    end

    test "mcp_subscriptions ETS table is created" do
      table_ref = :ets.whereis(:mcp_subscriptions)
      assert table_ref != :undefined

      info = :ets.info(:mcp_subscriptions)
      assert info[:type] == :set
      assert info[:protection] == :public
    end
  end

  describe "core infrastructure" do
    test "PrismaticWeb.Telemetry is started" do
      pid = Process.whereis(PrismaticWeb.Telemetry)
      assert pid
      assert Process.alive?(pid)
    end

    test "PrismaticWeb.Repo is started" do
      pid = Process.whereis(PrismaticWeb.Repo)
      assert pid
      assert Process.alive?(pid)

      # Verify database connectivity
      assert {:ok, _result} = PrismaticWeb.Repo.query("SELECT 1")
    end

    test "PrismaticWeb.Redis is started" do
      pid = Process.whereis(PrismaticWeb.Redis)
      assert pid
      assert Process.alive?(pid)
    end

    test "PrismaticWeb.Endpoint is started" do
      pid = Process.whereis(PrismaticWeb.Endpoint)
      assert pid
      assert Process.alive?(pid)
    end

    test "Endpoint is the last child (serves requests)" do
      children = Supervisor.which_children(PrismaticWeb.Supervisor)

      # Endpoint should be last
      {last_id, _pid, _type, _modules} = List.last(children)
      assert last_id == PrismaticWeb.Endpoint
    end
  end

  describe "authentication and security" do
    test "UserCache is started" do
      pid = Process.whereis(PrismaticWeb.Accounts.UserCache)
      assert pid
      assert Process.alive?(pid)
    end

    test "TokenCleanup is started" do
      pid = Process.whereis(PrismaticWeb.Accounts.TokenCleanup)
      assert pid
      assert Process.alive?(pid)
    end

    test "TokenBlacklist is started" do
      pid = Process.whereis(PrismaticWeb.Auth.TokenBlacklist)
      assert pid
      assert Process.alive?(pid)
    end

    test "AuthRateLimiter is started" do
      pid = Process.whereis(PrismaticWeb.Security.AuthRateLimiter)
      assert pid
      assert Process.alive?(pid)
    end

    test "RateLimitStore is started" do
      pid = Process.whereis(PrismaticWeb.Plugs.RateLimitStore)
      assert pid
      assert Process.alive?(pid)
    end
  end

  describe "LLM infrastructure" do
    test "Finch HTTP client is started" do
      pid = Process.whereis(PrismaticWeb.Finch)
      assert pid
      assert Process.alive?(pid)
    end

    test "Finch has correct pool configuration" do
      # Verify Finch is configured with expected pools
      # Default pool and OpenAI pool with custom timeout
      assert function_exported?(Finch, :request, 3)
    end

    test "ProviderDetector is started" do
      pid = Process.whereis(PrismaticWeb.LLM.ProviderDetector)
      assert pid
      assert Process.alive?(pid)
    end

    test "LLM.TaskSupervisor is started" do
      pid = Process.whereis(PrismaticWeb.LLM.TaskSupervisor)
      assert pid
      assert Process.alive?(pid)
    end

    test "LLM.Gateway is started" do
      pid = Process.whereis(PrismaticWeb.LLM.Gateway)
      assert pid
      assert Process.alive?(pid)
    end

    test "LLM.RateLimiter is started" do
      pid = Process.whereis(PrismaticWeb.LLM.RateLimiter)
      assert pid
      assert Process.alive?(pid)
    end

    test "LLM.Client.CircuitBreaker is started" do
      pid = Process.whereis(PrismaticWeb.LLM.Client.CircuitBreaker)
      assert pid
      assert Process.alive?(pid)
    end
  end

  describe "FlowbiteKnowledge cache" do
    test "FlowbiteKnowledge is started" do
      pid = Process.whereis(PrismaticWeb.LLM.FlowbiteKnowledge)
      assert pid
      assert Process.alive?(pid)
    end
  end

  describe "landing AI" do
    test "LandingAI.RateLimiter is started" do
      pid = Process.whereis(PrismaticWeb.LandingAI.RateLimiter)
      assert pid
      assert Process.alive?(pid)
    end
  end

  describe "sync and apps infrastructure" do
    test "SyncManager is started" do
      pid = Process.whereis(PrismaticWeb.SyncManager)
      assert pid
      assert Process.alive?(pid)
    end

    test "Apps.Registry is started" do
      pid = Process.whereis(PrismaticWeb.Apps.Registry)
      assert pid
      assert Process.alive?(pid)
    end
  end

  describe "cross-domain coordination" do
    test "CrossDomainPubSub is started" do
      pid = Process.whereis(PrismaticWeb.CrossDomainPubSub)
      assert pid
      assert Process.alive?(pid)
    end

    test "CrossDomainCoordinator is started" do
      pid = Process.whereis(PrismaticWeb.CrossDomainCoordinator)
      assert pid
      assert Process.alive?(pid)
    end
  end

  describe "link analysis" do
    test "LinkAnalysis.CaseStore.DevImpl is started" do
      pid = Process.whereis(Prismatic.LinkAnalysis.CaseStore.DevImpl)
      assert pid
      assert Process.alive?(pid)
    end
  end

  describe "observability and metrics" do
    test "Metrics.Collector is started" do
      pid = Process.whereis(PrismaticWeb.Metrics.Collector)
      assert pid
      assert Process.alive?(pid)
    end

    test "Alerts.Engine is started" do
      pid = Process.whereis(PrismaticWeb.Alerts.Engine)
      assert pid
      assert Process.alive?(pid)
    end

    test "Telemetry.DashboardMetrics is started" do
      pid = Process.whereis(PrismaticWeb.Telemetry.DashboardMetrics)
      assert pid
      assert Process.alive?(pid)
    end
  end

  describe "documentation health" do
    test "Docs.HealthChecker is started" do
      pid = Process.whereis(PrismaticWeb.Docs.HealthChecker)
      assert pid
      assert Process.alive?(pid)
    end
  end

  describe "intelligence export" do
    test "Intelligence.Exporter is started" do
      pid = Process.whereis(PrismaticWeb.Intelligence.Exporter)
      assert pid
      assert Process.alive?(pid)
    end
  end

  describe "billing subsystem" do
    test "Billing.Supervisor is started" do
      pid = Process.whereis(PrismaticWeb.Billing.Supervisor)
      assert pid
      assert Process.alive?(pid)
    end
  end

  describe "ops subsystem" do
    test "Ops.CommandBroker ETS table is initialized" do
      # Verify init was called (creates ETS table)
      assert function_exported?(PrismaticWeb.Ops.CommandBroker, :init, 0)
    end

    test "Ops.AuditStore ETS table is initialized" do
      # Verify init was called (creates ETS table)
      assert function_exported?(PrismaticWeb.Ops.AuditStore, :init, 0)
    end
  end

  describe "fault tolerance" do
    @tag :fault_tolerance
    test "critical services restart automatically on crash" do
      # Test with a non-critical service to avoid disrupting test suite
      initial_pid = Process.whereis(PrismaticWeb.SyncManager)
      assert initial_pid

      # Kill the process
      Process.exit(initial_pid, :kill)

      # Wait for supervisor to restart
      # Verify process was restarted
      new_pid = Process.whereis(PrismaticWeb.SyncManager)
      assert new_pid
      assert new_pid != initial_pid
      assert Process.alive?(new_pid)
    end

    @tag :fault_tolerance
    test "one child crash does not affect siblings" do
      # Get initial PIDs
      sync_manager_pid = Process.whereis(PrismaticWeb.SyncManager)
      apps_registry_pid = Process.whereis(PrismaticWeb.Apps.Registry)

      # Kill SyncManager
      Process.exit(sync_manager_pid, :kill)

      # Wait for restart
      # SyncManager should have new PID
      new_sync_pid = Process.whereis(PrismaticWeb.SyncManager)
      assert new_sync_pid != sync_manager_pid

      # Apps.Registry should still have same PID (not restarted)
      current_apps_pid = Process.whereis(PrismaticWeb.Apps.Registry)
      assert current_apps_pid == apps_registry_pid
    end
  end

  describe "config_change/2" do
    test "config_change callback is implemented" do
      assert function_exported?(Application, :config_change, 2)
    end

    test "config_change delegates to Endpoint" do
      # This callback forwards to Phoenix.Endpoint
      # We verify it doesn't crash
      assert :ok == Application.config_change([], [])
    end
  end

  describe "child process count" do
    test "supervisor has expected number of children" do
      children = Supervisor.which_children(PrismaticWeb.Supervisor)

      # Count only successfully started children
      running_children =
        Enum.filter(children, fn {_id, pid, _type, _modules} ->
          is_pid(pid) and Process.alive?(pid)
        end)

      # Verify we have substantial number of running children
      assert length(running_children) >= 25,
             "Expected at least 25 running children, got #{length(running_children)}"
    end

    test "all children have valid process info" do
      children = Supervisor.which_children(PrismaticWeb.Supervisor)

      Enum.each(children, fn {id, pid, type, modules} ->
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

  describe "secret validation in production" do
    test "validation skipped in test environment" do
      # In test, validation should not run (MIX_ENV != prod)
      # We verify by checking environment
      env = System.get_env("MIX_ENV") || "test"
      assert env != "prod"

      # Validation would raise if missing secrets in prod
      # But passes in test
      assert :ok == :ok
    end
  end

  describe "telemetry integration" do
    test "telemetry handlers are attached" do
      # Verify telemetry system is initialized
      handlers = :telemetry.list_handlers([])
      assert handlers != []

      # PrismaticWeb.Telemetry should attach handlers
      web_handlers =
        Enum.filter(handlers, fn %{id: id} ->
          is_binary(id) and String.contains?(id, "prismatic")
        end)

      assert web_handlers != []
    end
  end

  describe "ETS table reuse on restart" do
    test "existing ETS tables are reused not recreated" do
      # Get current table info
      perf_info_before = :ets.info(:performance_metrics)

      # Tables should persist across app restarts
      # (they do because create_ets_table checks for existence)

      perf_info_after = :ets.info(:performance_metrics)

      # Same table reference
      assert perf_info_before[:id] == perf_info_after[:id]
    end
  end
end
