defmodule Prismatic.MCP.StdioSelfSpawnRegressionTest do
  @moduledoc """
  Regression tests for the 2026-10-06 runaway `mix mcp.stdio` process tree.

  Each stdio server ran an AutoBootOrchestrator whose 30-second health check
  "recovered" the never-started essential server `prismatic-mcp-stdio`, which is
  `mix mcp.stdio` itself. A reply-shape mismatch (`{:ok, port}` vs `:ok`) made
  every successful spawn count as a failure, so recovery repeated up to five times
  per node. The result was 26 nested BEAMs and 65 GB of swap.

  Each guard is tested separately because each one alone stops the recursion:
  dormant orchestrator in stdio mode, `autoLoad: false` honoured, start replies
  normalised, ServerManager refusing self-spawn, and the task refusing to nest.

  async: false — these tests mutate OS environment variables read at init.
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.{AutoBootOrchestrator, ServerManager}

  @env_vars ~w(MCP_STDIO_MODE PRISMATIC_MCP_DISABLED PRISMATIC_MCP_STDIO_PARENT)

  setup do
    saved = Map.new(@env_vars, &{&1, System.get_env(&1)})
    Enum.each(@env_vars, &System.delete_env/1)

    on_exit(fn ->
      Enum.each(saved, fn
        {var, nil} -> System.delete_env(var)
        {var, value} -> System.put_env(var, value)
      end)
    end)

    :ok
  end

  describe "AutoBootOrchestrator.dormant_reason/0" do
    # Since #2089 auto-boot is opt-in and config/test.exs pins it off, so the bare check
    # reports :not_enabled; an explicit `autoboot: true` is what clears every reason.
    test "is nil outside stdio mode with MCP enabled and auto-boot opted in" do
      assert AutoBootOrchestrator.dormant_reason(autoboot: true) == nil
      assert {:not_enabled, _} = AutoBootOrchestrator.dormant_reason()
    end

    test "is :stdio_mode inside a mix mcp.stdio server" do
      System.put_env("MCP_STDIO_MODE", "1")
      assert {:stdio_mode, message} = AutoBootOrchestrator.dormant_reason()
      assert message =~ "mcp.stdio"
    end

    test "PRISMATIC_MCP_DISABLED takes precedence over stdio mode" do
      System.put_env("MCP_STDIO_MODE", "1")
      System.put_env("PRISMATIC_MCP_DISABLED", "true")
      assert {:mcp_disabled, _} = AutoBootOrchestrator.dormant_reason()
    end
  end

  # The application already runs the named orchestrator in the test env, so these tests
  # drive the GenServer callbacks directly instead of registering a second instance.
  describe "AutoBootOrchestrator in stdio mode" do
    setup do
      trap_exit = Process.flag(:trap_exit, false)
      on_exit(fn -> Process.flag(:trap_exit, trap_exit) end)
      :ok
    end

    test "init is dormant: no servers, no health check scheduled" do
      System.put_env("MCP_STDIO_MODE", "1")

      assert {:ok, state} = AutoBootOrchestrator.init([])
      assert state.phase == :dormant
      assert state.servers == %{}
      assert state.health_check_ref == nil
      refute_received :health_check
    end

    test "start_all_servers is refused with the stdio reason" do
      System.put_env("MCP_STDIO_MODE", "1")
      {:ok, state} = AutoBootOrchestrator.init([])

      assert {:reply, {:error, :stdio_mode}, ^state} =
               AutoBootOrchestrator.handle_call(:start_all_servers, {self(), make_ref()}, state)
    end

    test "a health-check tick does not trigger recovery while dormant" do
      System.put_env("MCP_STDIO_MODE", "1")
      {:ok, state} = AutoBootOrchestrator.init([])

      assert {:noreply, ^state} = AutoBootOrchestrator.handle_info(:health_check, state)
    end

    test "stdio mode wins over an explicit autoboot opt-in" do
      System.put_env("MCP_STDIO_MODE", "1")

      assert {:ok, state} = AutoBootOrchestrator.init(autoboot: true)
      assert state.phase == :dormant
      assert [{:stdio_mode, _}] = state.errors
    end

    # Since #2089 init/1 arms no health check even when active; start_all_servers/0 does.
    test "positive control: outside stdio mode an opted-in init is active, timer unarmed" do
      assert {:ok, state} = AutoBootOrchestrator.init(autoboot: true)
      assert state.phase == :idle
      assert state.health_check_ref == nil
      refute_received :health_check
    end
  end

  describe "AutoBootOrchestrator recovery wiring" do
    # Testing autoloadable?/1 alone leaves its call sites unguarded: dropping it from the
    # recovery path would keep every predicate test green. This drives the real
    # :health_check -> recovery path against the running HealthAggregator/ServerManager.
    setup do
      trap_exit = Process.flag(:trap_exit, false)
      on_exit(fn -> Process.flag(:trap_exit, trap_exit) end)
      :ok
    end

    test "health-check recovery retries failed autoloadable servers only" do
      suffix = System.unique_integer([:positive])
      essential = "regression-essential-#{suffix}"
      opted_out = "regression-autoload-false-#{suffix}"

      config = %{
        "mcpServers" => %{
          essential => %{"priority" => 1, "command" => "true"},
          opted_out => %{"priority" => 1, "command" => "true", "autoLoad" => false}
        }
      }

      {:ok, state} = AutoBootOrchestrator.init(autoboot: true)

      servers =
        Map.new(config["mcpServers"], fn {name, server_config} ->
          {name,
           %{
             name: name,
             config: server_config,
             status: :unknown,
             tier: :essential,
             priority: 1,
             last_health_check: nil,
             errors: []
           }}
        end)

      # Both entries count as started by a boot phase (#2089): recovery manages only those.
      assert {:noreply, after_tick} =
               AutoBootOrchestrator.handle_info(:health_check, %{
                 state
                 | config: config,
                   servers: servers,
                   started: MapSet.new([essential, opted_out])
               })

      Process.cancel_timer(after_tick.health_check_ref)

      # Positive control: the essential server was found failed and recovery was attempted.
      assert after_tick.servers[essential].recovery_attempts == 1
      # The opted-out server is failed too, but recovery never touched it.
      assert after_tick.servers[opted_out].status == :failed
      refute Map.has_key?(after_tick.servers[opted_out], :recovery_attempts)
    end
  end

  describe "AutoBootOrchestrator.autoloadable?/1" do
    test "missing keys default to autoloadable" do
      assert AutoBootOrchestrator.autoloadable?(%{"command" => "npx"})
    end

    test "autoLoad: false opts out even when enabled" do
      refute AutoBootOrchestrator.autoloadable?(%{"enabled" => true, "autoLoad" => false})
    end

    test "enabled: false opts out" do
      refute AutoBootOrchestrator.autoloadable?(%{"enabled" => false, "autoLoad" => true})
    end

    test "non-map configs are never autoloadable" do
      refute AutoBootOrchestrator.autoloadable?(nil)
    end
  end

  describe "AutoBootOrchestrator.normalize_start_result/1" do
    test "a started port counts as success (was CaseClauseError -> retried spawn)" do
      port = Port.open({:spawn_executable, System.find_executable("true")}, [:exit_status])
      assert AutoBootOrchestrator.normalize_start_result({:ok, port}) == :ok
    end

    test "already running counts as success" do
      assert AutoBootOrchestrator.normalize_start_result({:error, :already_running}) == :ok
    end

    test "skipped and errors stay failures" do
      assert {:error, {:skipped, ["X"]}} =
               AutoBootOrchestrator.normalize_start_result({:skipped, ["X"]})

      assert {:error, :boom} = AutoBootOrchestrator.normalize_start_result({:error, :boom})

      assert {:error, {:unexpected_start_result, :ok}} =
               AutoBootOrchestrator.normalize_start_result(:ok)
    end
  end

  describe "ServerManager.self_spawn?/1" do
    test "detects mix mcp.stdio in every launcher form" do
      assert ServerManager.self_spawn?(%{"command" => "mix", "args" => ["mcp.stdio"]})

      assert ServerManager.self_spawn?(%{
               "command" => "/usr/local/bin/mix",
               "args" => ["mcp.stdio"]
             })

      assert ServerManager.self_spawn?(%{
               "command" => "elixir",
               "args" => ["-S", "mix", "mcp.stdio"]
             })

      assert ServerManager.self_spawn?(%{
               "command" => "iex",
               "args" => ["-S", "mix", "mcp.serve"]
             })
    end

    test "does not flag foreign servers" do
      refute ServerManager.self_spawn?(%{"command" => "npx", "args" => ["-y", "mcp.stdio"]})
      refute ServerManager.self_spawn?(%{"baseUrl" => "http://localhost:4000"})
    end
  end

  describe "ServerManager.start_server/1 self-spawn refusal" do
    setup do
      if Process.whereis(ServerManager) == nil, do: start_supervised!(ServerManager)
      :ok
    end

    test "refuses a config that launches mix mcp.stdio and opens no port" do
      # Why: if this guard ever regresses the entry really spawns; with the parent marker set
      # the child's own nesting guard refuses to boot instead of starting a nested umbrella.
      System.put_env("PRISMATIC_MCP_STDIO_PARENT", "regression-test")
      name = insert_stdio_server(%{"command" => "mix", "args" => ["mcp.stdio"]})

      assert ServerManager.start_server(name) == {:error, :self_spawn_refused}

      [{^name, entry}] = :ets.lookup(:mcp_servers, name)
      assert entry.status == :failed
      assert entry.pid == nil
    end

    test "positive control: a foreign stdio command is actually spawned" do
      name = insert_stdio_server(%{"command" => "true", "args" => []})

      assert {:ok, port} = ServerManager.start_server(name)
      assert is_port(port)
    end
  end

  describe "mix mcp.stdio nesting guard" do
    test "nested_parent/1 treats unset and empty as top-level" do
      assert Mix.Tasks.Mcp.Stdio.nested_parent(nil) == nil
      assert Mix.Tasks.Mcp.Stdio.nested_parent("") == nil
      assert Mix.Tasks.Mcp.Stdio.nested_parent("4242") == "4242"
    end

    test "run/1 refuses to boot inside another stdio server" do
      System.put_env("PRISMATIC_MCP_STDIO_PARENT", "4242")

      # Bounded so a broken guard fails the test instead of blocking on stdin.
      task =
        Task.async(fn ->
          try do
            Mix.Tasks.Mcp.Stdio.run([])
            :booted
          rescue
            e in Mix.Error -> {:refused, Exception.message(e)}
          end
        end)

      assert {:ok, {:refused, message}} = Task.yield(task, 5_000) || Task.shutdown(task)
      assert message =~ "4242"
      assert System.get_env("MCP_STDIO_MODE") == nil
    end
  end

  defp insert_stdio_server(config) do
    name = "regression-#{System.unique_integer([:positive])}"

    :ets.insert(
      :mcp_servers,
      {name,
       %{
         name: name,
         type: :stdio,
         config: config,
         status: :stopped,
         pid: nil,
         uptime_seconds: 0,
         health_status: :unknown,
         last_health_check: nil,
         restart_count: 0
       }}
    )

    on_exit(fn ->
      if :ets.whereis(:mcp_servers) != :undefined, do: :ets.delete(:mcp_servers, name)
    end)

    name
  end
end
