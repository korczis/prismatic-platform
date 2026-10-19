defmodule Prismatic.MCP.AutobootOptInTest do
  @moduledoc """
  Regression tests for #2089: MCP auto-boot is opt-in, and an enabled orchestrator manages
  only the servers a boot phase started.

  Before the fix every non-stdio BEAM ran an active orchestrator, `init/1` armed the
  30-second health check while the phase was still `:idle`, a never-started entry probed
  unhealthy and became `:failed`, and recovery started it. The orchestrator also read
  `.claude/mcp-servers.json` from `File.cwd!/0` while ServerManager read it from `PWD`.

  The application runs the named singletons in the test env, so these tests drive the
  callbacks directly on state values and use unique server names and ETS rows.

  async: false — the tests change application env, OS env and the shared `:mcp_servers`
  ETS table.
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.{AutoBootOrchestrator, HealthAggregator, ServerManager}

  @env_vars ~w(MCP_STDIO_MODE PRISMATIC_MCP_DISABLED)

  setup do
    saved_env = Map.new(@env_vars, &{&1, System.get_env(&1)})
    Enum.each(@env_vars, &System.delete_env/1)
    saved_autoboot = Application.fetch_env(:prismatic_mcp, :autoboot)

    on_exit(fn ->
      Enum.each(saved_env, fn
        {var, nil} -> System.delete_env(var)
        {var, value} -> System.put_env(var, value)
      end)

      restore_app_env(:autoboot, saved_autoboot)
    end)

    :ok
  end

  describe "opt-in" do
    test "config/test.exs pins auto-boot off" do
      assert Application.get_env(:prismatic_mcp, :autoboot) == false
    end

    test "without an opt-in init/1 is dormant with :not_enabled and arms nothing" do
      assert {:ok, state} = AutoBootOrchestrator.init([])

      assert state.phase == :dormant
      assert [{:not_enabled, _message}] = state.errors
      assert state.servers == %{}
      assert state.health_check_ref == nil
      refute_received :health_check
    end

    test "a dormant orchestrator refuses start_all_servers with :not_enabled" do
      {:ok, state} = AutoBootOrchestrator.init([])

      assert {:reply, {:error, :not_enabled}, ^state} =
               AutoBootOrchestrator.handle_call(:start_all_servers, from(), state)
    end

    # Regression (#2089 review): the web start actions rendered the refusal as an inspected
    # atom, a failure with no remedy.
    test "refusal_message/1 names the remedy for each dormant cause" do
      assert AutoBootOrchestrator.refusal_message(:not_enabled) =~
               "PRISMATIC_MCP_AUTOBOOT=1"

      assert AutoBootOrchestrator.refusal_message(:mcp_disabled) =~ "PRISMATIC_MCP_DISABLED"
      assert AutoBootOrchestrator.refusal_message(:stdio_mode) =~ "mcp.stdio"

      assert AutoBootOrchestrator.refusal_message({:already_starting, :phase_2}) =~
               "phase_2"

      assert AutoBootOrchestrator.refusal_message(:boom) =~ ":boom"
    end

    # Regression (#2089 review): a dormant orchestrator answered recover with :ok, so
    # `mix mcp.autoboot recover` in a fresh BEAM reported a recovery that could not run.
    test "a dormant orchestrator refuses recover_failed_servers with :not_enabled" do
      {:ok, state} = AutoBootOrchestrator.init([])

      assert {:reply, {:error, :not_enabled}, ^state} =
               AutoBootOrchestrator.handle_call(:recover_failed_servers, from(), state)
    end

    test "positive control: the application env or an explicit option enables it" do
      assert {:ok, %{phase: :idle}} = AutoBootOrchestrator.init(autoboot: true)

      Application.put_env(:prismatic_mcp, :autoboot, true)
      assert {:ok, %{phase: :idle}} = AutoBootOrchestrator.init([])
      assert AutoBootOrchestrator.dormant_reason() == nil
    end

    # Regression (#2089 review): enabling auto-boot used to arm nothing and call nothing, so
    # `PRISMATIC_MCP_AUTOBOOT=1 just serve` booted no server and ready?/0 stayed false.
    test "the application env boots the fleet on init; the init option alone does not" do
      {:ok, _enabled_only} = AutoBootOrchestrator.init(autoboot: true)
      refute_received :autoboot_start

      Application.put_env(:prismatic_mcp, :autoboot, true)
      {:ok, idle} = AutoBootOrchestrator.init([])
      assert_received :autoboot_start

      idle = %{idle | servers: %{}, config: %{"mcpServers" => %{}}}
      assert {:noreply, booting} = AutoBootOrchestrator.handle_info(:autoboot_start, idle)
      cancel_startup(booting)
      Process.cancel_timer(booting.health_check_ref)

      assert booting.phase == :foundation
      assert is_reference(booting.health_check_ref)
    end

    # Regression (#2089 review): stop rewrote :dormant to :idle, which unlocked
    # start_all_servers/0 on a node that must start nothing.
    test "stop on a dormant orchestrator keeps it dormant" do
      {:ok, dormant} = AutoBootOrchestrator.init([])

      assert {:reply, :ok, ^dormant} =
               AutoBootOrchestrator.handle_call(:stop_all_servers, from(), dormant)

      assert {:reply, {:error, :not_enabled}, _state} =
               AutoBootOrchestrator.handle_call(:start_all_servers, from(), dormant)
    end

    test "PRISMATIC_MCP_DISABLED still wins over an explicit opt-in" do
      System.put_env("PRISMATIC_MCP_DISABLED", "1")

      assert {:mcp_disabled, _} = AutoBootOrchestrator.dormant_reason(autoboot: true)
    end
  end

  describe "health-check timer" do
    test "start_all_servers arms one timer, a repeated start reuses it, stop cancels it" do
      {:ok, idle} = AutoBootOrchestrator.init(autoboot: true)
      idle = %{idle | servers: %{}, config: %{"mcpServers" => %{}}}
      assert idle.health_check_ref == nil

      {:reply, :ok, starting} = AutoBootOrchestrator.handle_call(:start_all_servers, from(), idle)
      cancel_startup(starting)
      first_ref = starting.health_check_ref
      assert is_reference(first_ref)

      # A second start from :idle while the chain is live must not add a second chain.
      {:reply, :ok, restarted} =
        AutoBootOrchestrator.handle_call(:start_all_servers, from(), %{starting | phase: :idle})

      cancel_startup(restarted)
      assert restarted.health_check_ref == first_ref

      {:reply, :ok, stopped} =
        AutoBootOrchestrator.handle_call(:stop_all_servers, from(), %{
          restarted
          | started: MapSet.new(["was-started"])
        })

      assert stopped.health_check_ref == nil
      assert Process.read_timer(first_ref) == false
      assert stopped.started == MapSet.new()
      refute_received :health_check
    end
  end

  # Regression (#2089 review): stop cancelled the health-check timer but not the boot chain,
  # so a pending phase started the servers the stop had just stopped.
  describe "stop ends the boot chain" do
    test "stop cancels the pending boot step" do
      {:ok, idle} = AutoBootOrchestrator.init(autoboot: true)
      idle = %{idle | servers: %{}, config: %{"mcpServers" => %{}}}

      {:reply, :ok, starting} = AutoBootOrchestrator.handle_call(:start_all_servers, from(), idle)
      pending = starting.startup_ref
      assert is_reference(pending)

      {:reply, :ok, stopped} =
        AutoBootOrchestrator.handle_call(:stop_all_servers, from(), starting)

      assert stopped.startup_ref == nil
      assert Process.read_timer(pending) == false
      refute_received :execute_foundation_phase
    end

    test "stop drops a queued auto-boot start, so it cannot boot after the stop" do
      {:ok, idle} = AutoBootOrchestrator.init(autoboot: true)
      idle = %{idle | servers: %{}, config: %{"mcpServers" => %{}}}
      send(self(), :autoboot_start)

      {:reply, :ok, _stopped} = AutoBootOrchestrator.handle_call(:stop_all_servers, from(), idle)

      refute_received :autoboot_start
    end

    test "a boot step that arrives after a stop starts nothing" do
      {:ok, idle} = AutoBootOrchestrator.init(autoboot: true)
      stopped = %{idle | servers: %{}, config: %{"mcpServers" => %{}}}

      # The steps that run with no servers configured; the foundation step would start the
      # Daemon if the guard were broken, so it is covered by the clause, not exercised here.
      for step <- [
            :execute_priority_servers_phase,
            :execute_external_servers_phase,
            :execute_validation_phase
          ] do
        assert {:noreply, ^stopped} = AutoBootOrchestrator.handle_info(step, stopped)
      end
    end
  end

  describe "recovery manages started servers only" do
    test "a never-started essential server is not spawned and does not become :failed" do
      # `cat` stays alive once spawned, so a wrongly recovered entry is observable.
      name = insert_stdio_server(%{"command" => "cat", "args" => []})
      on_exit(fn -> ServerManager.stop_server(name) end)

      state = active_state(%{name => server_entry(name, status: :unknown)}, [])
      after_tick = tick(state)

      assert after_tick.servers[name].status == :not_started
      refute Map.has_key?(after_tick.servers[name], :recovery_attempts)
      assert [{^name, %{pid: nil}}] = :ets.lookup(:mcp_servers, name)
    end

    test "a started server that fails is recovered; a never-started one beside it is not" do
      started = unique_name("started")
      bystander = insert_stdio_server(%{"command" => "cat", "args" => []})
      on_exit(fn -> ServerManager.stop_server(bystander) end)

      servers = %{
        started => server_entry(started, status: :failed),
        bystander => server_entry(bystander, status: :failed)
      }

      after_tick = servers |> active_state([started]) |> tick()

      # Positive control: recovery ran for the started server (its start fails: the name is
      # unknown to ServerManager, so the attempt is counted).
      assert after_tick.servers[started].recovery_attempts == 1
      # The never-started server was not spawned, even with a :failed status going in.
      refute Map.has_key?(after_tick.servers[bystander], :recovery_attempts)
      assert after_tick.servers[bystander].status == :not_started
      assert [{^bystander, %{pid: nil}}] = :ets.lookup(:mcp_servers, bystander)
    end

    test "an explicit recover_failed_servers call honours the same filter" do
      never_started = unique_name("never-started")
      state = active_state(%{never_started => server_entry(never_started, status: :failed)}, [])

      assert {:reply, :ok, after_recover} =
               AutoBootOrchestrator.handle_call(:recover_failed_servers, from(), state)

      refute Map.has_key?(after_recover.servers[never_started], :recovery_attempts)
    end
  end

  describe "one project root" do
    setup do
      root = Path.join(System.tmp_dir!(), "autoboot-root-#{System.unique_integer([:positive])}")
      other = Path.join(System.tmp_dir!(), "autoboot-pwd-#{System.unique_integer([:positive])}")
      name = unique_name("rooted")

      File.mkdir_p!(Path.join(root, ".claude"))
      File.mkdir_p!(Path.join(other, ".claude"))

      write_config(root, %{name => %{"priority" => 9, "command" => "true"}})
      write_config(other, %{"#{name}-wrong-root" => %{"priority" => 9, "command" => "true"}})

      saved_guard = Application.fetch_env(:prismatic_mcp, :path_guard)
      saved_pwd = System.get_env("PWD")

      Application.put_env(:prismatic_mcp, :path_guard, %{project_root: root})
      System.put_env("PWD", other)

      on_exit(fn ->
        restore_app_env(:path_guard, saved_guard)
        if saved_pwd, do: System.put_env("PWD", saved_pwd), else: System.delete_env("PWD")
        File.rm_rf!(root)
        File.rm_rf!(other)

        if :ets.whereis(:mcp_servers) != :undefined do
          :ets.delete(:mcp_servers, name)
          :ets.delete(:mcp_servers, "#{name}-wrong-root")
        end
      end)

      {:ok, name: name}
    end

    test "the orchestrator and ServerManager read the config from the same root", %{name: name} do
      {:ok, state} = AutoBootOrchestrator.init(autoboot: true)
      assert Map.keys(state.servers) == [name]

      # ServerManager.init/1 only (re)loads rows into the shared table; it starts nothing.
      {:ok, _manager_state} = ServerManager.init([])
      assert [{^name, _row}] = :ets.lookup(:mcp_servers, name)
      assert :ets.lookup(:mcp_servers, "#{name}-wrong-root") == []
    end
  end

  describe "HealthAggregator.orchestrator_level/1" do
    test "a dormant orchestrator is :inactive, not an alarm" do
      assert HealthAggregator.orchestrator_level(:dormant) == :inactive
      # Positive controls: a failed boot is an alarm, a booting node a warning.
      assert HealthAggregator.orchestrator_level(:error) == :critical
      assert HealthAggregator.orchestrator_level(:priority_servers) == :warning
      assert HealthAggregator.orchestrator_level(:ready) == :healthy
    end

    test "while dormant, stopped servers are :inactive, not a critical essential tier" do
      tiers = %{
        essential: %{healthy: 0, total: 3, level: :critical},
        optional: %{healthy: 0, total: 0, level: :unknown}
      }

      assert %{essential: %{level: :inactive, healthy: 0, total: 3}} =
               HealthAggregator.server_tiers_for(%{level: :inactive}, tiers)

      # Positive control: an orchestrator that manages servers keeps the alarm.
      assert HealthAggregator.server_tiers_for(%{level: :healthy}, tiers) == tiers
    end
  end

  # Regression (#2089 review): the variable was read in config/config.exs, which a release
  # evaluates on the build host, so the runtime environment could not enable auto-boot.
  describe "PRISMATIC_MCP_AUTOBOOT" do
    @runtime_exs Path.expand("../../../../../config/runtime.exs", __DIR__)
    @config_exs Path.expand("../../../../../config/config.exs", __DIR__)

    test "config/runtime.exs reads it at boot, and leaves the test env pinned off" do
      with_os_env(%{"PRISMATIC_MCP_AUTOBOOT" => "1", "MIX_ENV" => "dev"}, fn ->
        assert Config.Reader.read!(@runtime_exs, env: :dev)[:prismatic_mcp][:autoboot] == true
      end)

      with_os_env(%{"PRISMATIC_MCP_AUTOBOOT" => nil, "MIX_ENV" => "dev"}, fn ->
        assert Config.Reader.read!(@runtime_exs, env: :dev)[:prismatic_mcp][:autoboot] == false
      end)

      with_os_env(%{"PRISMATIC_MCP_AUTOBOOT" => "1", "MIX_ENV" => "test"}, fn ->
        assert Config.Reader.read!(@runtime_exs, env: :test)[:prismatic_mcp][:autoboot] == nil
      end)
    end

    test "config/config.exs does not read it at build time" do
      refute File.read!(@config_exs) =~ ~s{System.get_env("PRISMATIC_MCP_AUTOBOOT")}
    end
  end

  # -- helpers ------------------------------------------------------------------------------

  defp from, do: {self(), make_ref()}

  defp active_state(servers, started_names) do
    {:ok, state} = AutoBootOrchestrator.init(autoboot: true)

    config = %{"mcpServers" => Map.new(servers, fn {name, entry} -> {name, entry.config} end)}

    %{
      state
      | phase: :idle,
        config: config,
        servers: servers,
        health_check_ref: nil,
        started: MapSet.new(started_names)
    }
  end

  # One health-check tick. The read-only call first waits out any periodic check the
  # aggregator is in the middle of, so the orchestrator's 2 s health call is not a timeout.
  defp tick(state) do
    {:ok, _status} = HealthAggregator.get_health_status()

    assert {:noreply, next} = AutoBootOrchestrator.handle_info(:health_check, state)
    Process.cancel_timer(next.health_check_ref)

    next
  end

  defp cancel_startup(state) do
    if state.startup_ref, do: Process.cancel_timer(state.startup_ref)

    receive do
      :execute_foundation_phase -> :ok
    after
      0 -> :ok
    end
  end

  defp server_entry(name, opts) do
    %{
      name: name,
      config: %{"priority" => 1, "command" => "true"},
      status: Keyword.fetch!(opts, :status),
      tier: :essential,
      priority: 1,
      last_health_check: nil,
      errors: []
    }
  end

  defp unique_name(label), do: "optin-#{label}-#{System.unique_integer([:positive])}"

  defp insert_stdio_server(config) do
    name = unique_name("stdio")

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

  defp write_config(root, servers) do
    File.write!(
      Path.join([root, ".claude", "mcp-servers.json"]),
      Jason.encode!(%{"mcpServers" => servers})
    )
  end

  defp with_os_env(vars, fun) do
    saved = Map.new(vars, fn {var, _value} -> {var, System.get_env(var)} end)
    Enum.each(vars, &put_os_env/1)

    try do
      fun.()
    after
      Enum.each(saved, &put_os_env/1)
    end
  end

  defp put_os_env({var, nil}), do: System.delete_env(var)
  defp put_os_env({var, value}), do: System.put_env(var, value)

  defp restore_app_env(key, {:ok, value}), do: Application.put_env(:prismatic_mcp, key, value)
  defp restore_app_env(key, :error), do: Application.delete_env(:prismatic_mcp, key)
end
