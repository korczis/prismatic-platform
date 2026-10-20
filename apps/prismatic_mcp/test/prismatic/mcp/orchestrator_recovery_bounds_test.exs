defmodule Prismatic.MCP.OrchestratorRecoveryBoundsTest do
  @moduledoc """
  Pins the bounds on AutoBootOrchestrator health-check recovery.

  The cap of five recovery attempts existed but did not hold:

    * the health check rewrote every status to `:running`/`:failed`, so an `:exhausted`
      server became `:failed` again on the next tick and was retried forever;
    * a start that merely opened a port reset the attempt counter, so a server that
      starts and then dies was respawned on every tick forever;
    * a server skipped for a missing env var was recorded as `:failed` and retried.

  These tests drive the real `:health_check` callback against the running
  HealthAggregator and ServerManager singletons. They never start or stop a singleton.

  async: false — init/1 reads OS environment variables and sets trap_exit, and the tests
  insert rows into the shared `:mcp_servers` ETS table.
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.{AutoBootOrchestrator, HealthAggregator, ServerManager}
  alias Prismatic.MCP.AutoBootOrchestrator.State

  @env_vars ~w(MCP_STDIO_MODE PRISMATIC_MCP_DISABLED)
  @max_recovery_attempts 5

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

  describe "terminal statuses" do
    test "an :exhausted server stays :exhausted and gets no new recovery attempt" do
      exhausted = unique_name("exhausted")
      control = unique_name("control")

      entries = %{
        exhausted =>
          server_entry(exhausted, status: :exhausted, recovery_attempts: @max_recovery_attempts),
        control => server_entry(control, status: :failed)
      }

      state = entries |> active_state() |> tick() |> tick()

      # Untouched means untouched: same status, same counter, no health check recorded.
      assert state.servers[exhausted] == entries[exhausted]
      # Positive control: recovery did run in those same ticks, for the plain failed server.
      assert state.servers[control].recovery_attempts == 2
    end

    test "a :skipped server stays :skipped and does not arm recovery" do
      skipped = unique_name("skipped")
      bystander = unique_name("bystander")

      # Why the bystander: recovery covers every failed server once an essential one is
      # failed. An :important failed server is therefore retried only if something armed
      # recovery, which makes arming observable.
      entries = %{
        skipped => server_entry(skipped, status: :skipped),
        bystander => server_entry(bystander, status: :failed, tier: :important, priority: 10)
      }

      state = entries |> active_state() |> tick() |> tick()

      assert state.servers[skipped] == entries[skipped]
      assert state.servers[bystander].status == :failed
      refute Map.has_key?(state.servers[bystander], :recovery_attempts)
    end

    test "positive control: a failed essential server arms recovery for the bystander" do
      essential = unique_name("essential")
      bystander = unique_name("bystander")

      entries = %{
        essential => server_entry(essential, status: :failed),
        bystander => server_entry(bystander, status: :failed, tier: :important, priority: 10)
      }

      state = entries |> active_state() |> tick()

      assert state.servers[essential].recovery_attempts == 1
      assert state.servers[bystander].recovery_attempts == 1
    end

    test "a start skipped for a missing env var marks the server :skipped for good" do
      missing = "PRISMATIC_MCP_BOUNDS_UNSET_#{System.unique_integer([:positive])}"
      name = insert_stdio_server(%{"command" => "true", "skipIfMissingEnv" => [missing]})

      after_first = %{name => server_entry(name, status: :unknown)} |> active_state() |> tick()

      assert after_first.servers[name].status == :skipped
      # A skip is not a failed attempt: it must not eat into the recovery budget.
      assert after_first.servers[name].recovery_attempts == 0

      after_second = tick(after_first)
      assert after_second.servers[name] == after_first.servers[name]
    end
  end

  describe "recovery budget" do
    test "positive control: a plain :failed autoloadable essential server is retried" do
      name = unique_name("retried")

      state = %{name => server_entry(name, status: :failed)} |> active_state() |> tick()

      # The name is unknown to ServerManager, so the start fails and the attempt is counted.
      assert state.servers[name].status == :failed
      assert state.servers[name].recovery_attempts == 1
    end

    test "a server that starts but never passes a health check is exhausted" do
      # `true` opens a port and exits at once: every start succeeds, every check fails.
      name = insert_stdio_server(%{"command" => "true", "args" => []})
      state = active_state(%{name => server_entry(name, status: :unknown)})

      {state, attempts} =
        Enum.reduce(1..@max_recovery_attempts, {state, []}, fn _round, {acc, seen} ->
          next = tick(acc)
          # The start succeeded, so the orchestrator believes the server is running.
          assert next.servers[name].status == :running
          await_port_exit(name)
          {next, seen ++ [next.servers[name].recovery_attempts]}
        end)

      # The counter keeps climbing across successful starts; it used to reset to 0.
      assert attempts == Enum.to_list(1..@max_recovery_attempts)

      exhausted = tick(state)
      assert exhausted.servers[name].status == :exhausted
      assert exhausted.servers[name].recovery_attempts == @max_recovery_attempts

      # Exhaustion is terminal: a further tick changes nothing.
      assert tick(exhausted).servers[name] == exhausted.servers[name]
    end

    test "an observed-healthy server earns its recovery budget back" do
      # `cat` blocks on the port's stdin, so it stays alive until the port is closed.
      name = insert_stdio_server(%{"command" => "cat", "args" => []})
      on_exit(fn -> ServerManager.stop_server(name) end)

      entry = server_entry(name, status: :unknown, recovery_attempts: 3)
      started = %{name => entry} |> active_state() |> tick()

      assert started.servers[name].status == :running
      assert started.servers[name].recovery_attempts == 4
      assert {:ok, _health} = ServerManager.check_server_health(name)

      healthy = tick(started)
      assert healthy.servers[name].status == :running
      assert healthy.servers[name].recovery_attempts == 0
    end
  end

  describe "unexpected messages" do
    test "the orchestrator ignores unknown messages and trapped exits" do
      state = %State{phase: :idle, servers: %{}, errors: []}

      assert {:noreply, ^state} = AutoBootOrchestrator.handle_info(:unknown_message, state)

      assert {:noreply, ^state} =
               AutoBootOrchestrator.handle_info({:EXIT, self(), :normal}, state)

      assert {:noreply, ^state} =
               AutoBootOrchestrator.handle_info({make_ref(), {"late", :task_reply}}, state)
    end

    test "the health aggregator ignores unknown messages and exits" do
      state = %HealthAggregator{overall_health: %{level: :unknown, score: 0}}

      assert {:noreply, ^state} = HealthAggregator.handle_info(:unknown_message, state)
      assert {:noreply, ^state} = HealthAggregator.handle_info({:EXIT, self(), :normal}, state)
    end
  end

  # Builds an active orchestrator state through the real init/1 (auto-boot opted in, as
  # config/test.exs pins it off), then swaps in the given servers and records them all as
  # started by a boot phase: since #2089 recovery manages only started servers. init/1 sets
  # trap_exit on the calling (test) process; that is undone here so nothing leaks into the
  # test body. init/1 arms no health-check timer.
  defp active_state(servers) do
    previous_trap_exit = Process.flag(:trap_exit, false)

    {:ok, state} = AutoBootOrchestrator.init(autoboot: true)

    Process.flag(:trap_exit, previous_trap_exit)

    config = %{"mcpServers" => Map.new(servers, fn {name, entry} -> {name, entry.config} end)}

    %{
      state
      | phase: :idle,
        config: config,
        servers: servers,
        health_check_ref: nil,
        started: MapSet.new(Map.keys(servers))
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

  # Same map shape as AutoBootOrchestrator.initialize_server_states/1. :recovery_attempts
  # is added only when asked for, as the orchestrator adds it only after a recovery.
  defp server_entry(name, opts) do
    priority = Keyword.get(opts, :priority, 1)

    entry = %{
      name: name,
      config: %{"priority" => priority, "command" => "true"},
      status: Keyword.fetch!(opts, :status),
      tier: Keyword.get(opts, :tier, :essential),
      priority: priority,
      last_health_check: nil,
      errors: []
    }

    case Keyword.fetch(opts, :recovery_attempts) do
      {:ok, attempts} -> Map.put(entry, :recovery_attempts, attempts)
      :error -> entry
    end
  end

  defp unique_name(label), do: "bounds-#{label}-#{System.unique_integer([:positive])}"

  # Registers a stdio server with the running ServerManager so a recovery start can
  # actually open a port. Same row shape as ServerManager.load_server_configurations/0.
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

  # Waits until ServerManager reports the short-lived child gone, so the next tick's
  # health check deterministically fails instead of racing the child's exit.
  defp await_port_exit(name, retries \\ 250) do
    case ServerManager.check_server_health(name) do
      {:error, _reason} ->
        :ok

      {:ok, _health} when retries > 0 ->
        receive do
        after
          20 -> await_port_exit(name, retries - 1)
        end

      {:ok, _health} ->
        flunk("stdio server #{name} never exited")
    end
  end

  # Managers that fail in the ways a real one could, so the containment in
  # start_server_safely/2 and recover_server/2 is proven without crashing the singleton.
  defmodule RaisingManager do
    @moduledoc false
    def start_server(_name), do: raise(ArgumentError, "table :mcp_servers is gone")
    def restart_server(_name), do: raise(ArgumentError, "table :mcp_servers is gone")
  end

  defmodule ExitingManager do
    @moduledoc false
    def start_server(_name), do: exit({:noproc, {GenServer, :call, [:manager]}})
  end

  defmodule AliveButRestartRaisesManager do
    @moduledoc false
    def start_server(_name), do: {:error, :already_running}
    def restart_server(_name), do: raise(ErlangError, original: :enoent)
  end

  defmodule HealthyManager do
    @moduledoc false
    def start_server(_name), do: {:ok, self()}
  end

  describe "start containment" do
    # Why: one server's start must not be able to crash the orchestrator. Its restart would
    # drop every server's bookkeeping, and repeated crashes can exhaust the supervisor.
    test "a raising manager becomes an error instead of an exception" do
      assert {:error, {:exception, %ArgumentError{}}} =
               AutoBootOrchestrator.start_server_safely("any", RaisingManager)

      assert {:error, {:exception, %ArgumentError{}}} =
               AutoBootOrchestrator.recover_server("any", RaisingManager)
    end

    test "an exiting manager becomes an error instead of an exit" do
      assert {:error, {:exit, {:noproc, _}}} =
               AutoBootOrchestrator.start_server_safely("any", ExitingManager)

      assert {:error, {:exit, {:noproc, _}}} =
               AutoBootOrchestrator.recover_server("any", ExitingManager)
    end

    test "a restart that raises during recovery is contained too" do
      assert {:error, {:exception, %ErlangError{}}} =
               AutoBootOrchestrator.recover_server("any", AliveButRestartRaisesManager)
    end

    test "positive control: a healthy manager yields :ok through the same path" do
      assert AutoBootOrchestrator.start_server_safely("any", HealthyManager) == :ok
      assert AutoBootOrchestrator.recover_server("any", HealthyManager) == :ok
    end
  end

  describe "recover_server/1" do
    # Why: start_server/1 refuses a live port with :already_running. Recovery reaches this
    # only for a server judged unhealthy, so counting that refusal as success would use up
    # the recovery budget without a single real restart.
    test "restarts a server whose process is alive" do
      name = insert_stdio_server(%{"command" => "cat", "args" => []})
      on_exit(fn -> ServerManager.stop_server(name) end)

      assert {:ok, first} = ServerManager.start_server(name)
      assert Port.info(first) != nil

      assert AutoBootOrchestrator.recover_server(name) == :ok

      [{^name, entry}] = :ets.lookup(:mcp_servers, name)
      assert is_port(entry.pid)
      assert entry.pid != first
      assert Port.info(entry.pid) != nil
      assert Port.info(first) == nil
    end

    test "positive control: starts a server that is not running" do
      name = insert_stdio_server(%{"command" => "cat", "args" => []})
      on_exit(fn -> ServerManager.stop_server(name) end)

      assert AutoBootOrchestrator.recover_server(name) == :ok

      [{^name, entry}] = :ets.lookup(:mcp_servers, name)
      assert Port.info(entry.pid) != nil
    end

    test "reports a refused or unknown server as an error" do
      refused = insert_stdio_server(%{"command" => "mix", "args" => ["help"]})

      assert AutoBootOrchestrator.recover_server(refused) == {:error, :self_spawn_refused}

      assert AutoBootOrchestrator.recover_server(unique_name("missing")) ==
               {:error, :server_not_found}
    end
  end

  describe "probe_outcome/1" do
    test "a successful probe is healthy and a real failure is unhealthy" do
      assert AutoBootOrchestrator.probe_outcome({:ok, %{status: :running}}) == :healthy
      assert AutoBootOrchestrator.probe_outcome({:error, :not_running}) == :unhealthy
      assert AutoBootOrchestrator.probe_outcome({:error, :process_dead}) == :unhealthy
    end

    test "timeouts and callee exits are inconclusive, not failures" do
      assert AutoBootOrchestrator.probe_outcome({:error, :health_check_timeout}) == :inconclusive

      assert AutoBootOrchestrator.probe_outcome({:error, :server_manager_timeout}) ==
               :inconclusive

      assert AutoBootOrchestrator.probe_outcome({:error, {:exit, :noproc}}) == :inconclusive
    end
  end
end
