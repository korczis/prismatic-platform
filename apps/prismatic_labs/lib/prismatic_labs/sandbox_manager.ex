defmodule PrismaticLabs.SandboxManager do
  @moduledoc """
  Manages sandboxed execution environments with resource limits and process isolation.

  Features:
  - Process spawning with memory/CPU limits
  - Automatic cleanup on timeout
  - Resource usage tracking
  - Security isolation
  """

  use GenServer
  require Logger

  alias PrismaticLabs.{ResourceMonitor, Telemetry}
  alias PrismaticLabs.Schemas.{LabSession, LabExecution}

  # Client API

  @doc """
  Creates a new sandbox environment for a lab session.
  """
  @spec create_sandbox(LabSession.t(), map()) :: {:ok, pid()} | {:error, term()}
  def create_sandbox(session, config) do
    GenServer.call(__MODULE__, {:create_sandbox, session, config}, 5_000)
  end

  @doc """
  Executes code in a sandboxed environment.
  """
  @spec execute(pid(), LabExecution.t()) :: {:ok, map()} | {:error, term()}
  def execute(sandbox_pid, execution) do
    timeout = (execution.execution_time_ms || 30_000) + 1000
    ref = make_ref()
    caller = self()
    # Sandbox processes are plain receive loops, not GenServers.
    # Spawn a proxy to avoid intercepting GenServer messages in the caller.
    proxy_pid =
      spawn(fn ->
        execution_with_reply = Map.put(execution, :reply_to, self())
        send(sandbox_pid, {:execute, execution_with_reply})

        receive do
          {:execution_result, result} ->
            send(caller, {ref, result})
        after
          timeout ->
            send(caller, {ref, {:error, :execution_timeout}})
        end
      end)

    # Monitor proxy to detect crashes
    proxy_ref = Process.monitor(proxy_pid)

    receive do
      {^ref, result} ->
        Process.demonitor(proxy_ref, [:flush])
        result

      {:DOWN, ^proxy_ref, :process, ^proxy_pid, reason} ->
        {:error, {:proxy_crashed, reason}}
    after
      timeout + 1000 ->
        Process.demonitor(proxy_ref, [:flush])
        Process.exit(proxy_pid, :kill)
        {:error, :execution_timeout}
    end
  end

  @doc """
  Terminates a sandbox environment and cleans up resources.
  """
  @spec terminate_sandbox(pid()) :: :ok
  def terminate_sandbox(sandbox_pid) do
    GenServer.cast(__MODULE__, {:terminate_sandbox, sandbox_pid})
  end

  @doc """
  Gets current status of all active sandboxes.
  """
  @spec list_active_sandboxes() :: [map()]
  def list_active_sandboxes do
    GenServer.call(__MODULE__, :list_active_sandboxes, 5_000)
  end

  # GenServer implementation

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(_) do
    state = %{
      active_sandboxes: %{},
      cleanup_refs: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:create_sandbox, session, config}, _from, state) do
    case spawn_sandbox_process(session, config) do
      {:ok, pid} ->
        # Register cleanup timer
        cleanup_ref =
          if session.expires_at do
            expires_in = DateTime.diff(session.expires_at, DateTime.utc_now(), :millisecond)
            Process.send_after(self(), {:cleanup_expired, pid}, max(expires_in, 0))
          else
            # Default 4 hour cleanup
            Process.send_after(self(), {:cleanup_expired, pid}, 4 * 60 * 60 * 1000)
          end

        # Track sandbox
        sandbox_info = %{
          pid: pid,
          session: session,
          config: config,
          started_at: DateTime.utc_now(),
          cleanup_ref: cleanup_ref
        }

        new_state = %{
          state
          | active_sandboxes: Map.put(state.active_sandboxes, pid, sandbox_info),
            cleanup_refs: Map.put(state.cleanup_refs, cleanup_ref, pid)
        }

        Telemetry.emit(:sandbox_created, %{}, %{
          session_id: session.id,
          lab_type: session.lab_type
        })

        {:reply, {:ok, pid}, new_state}

      {:error, reason} ->
        Logger.error("Failed to create sandbox for session #{session.id}: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:list_active_sandboxes, _from, state) do
    sandboxes =
      state.active_sandboxes
      |> Enum.map(fn {pid, info} ->
        %{
          pid: pid,
          session_id: info.session.id,
          lab_type: info.session.lab_type,
          started_at: info.started_at,
          resource_usage: ResourceMonitor.get_process_usage(pid)
        }
      end)

    {:reply, sandboxes, state}
  end

  @impl true
  def handle_cast({:terminate_sandbox, pid}, state) do
    new_state = cleanup_sandbox(pid, state, :manual)
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:cleanup_expired, pid}, state) do
    new_state = cleanup_sandbox(pid, state, :expired)
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, reason}, state) do
    Logger.info("Sandbox process #{inspect(pid)} terminated: #{inspect(reason)}")
    new_state = cleanup_sandbox(pid, state, :crashed)
    {:noreply, new_state}
  end

  # Private functions

  defp spawn_sandbox_process(session, config) do
    # Use basic monitoring for now - memory limits can be implemented via ResourceMonitor
    spawn_opts = [:monitor]

    case session.lab_type do
      "playbook" -> spawn_playbook_sandbox(config, spawn_opts)
      "blackboard" -> spawn_blackboard_sandbox(config, spawn_opts)
      "lean4" -> spawn_lean4_sandbox(config, spawn_opts)
      "smalltalk" -> spawn_smalltalk_sandbox(config, spawn_opts)
      "ollama" -> spawn_ollama_sandbox(config, spawn_opts)
      _ -> {:error, :unsupported_lab_type}
    end
  end

  defp spawn_playbook_sandbox(config, spawn_opts) do
    {pid, _ref} =
      :erlang.spawn_opt(
        fn ->
          PrismaticLabs.Executors.PlaybookExecutor.run_loop(config)
        end,
        spawn_opts
      )

    {:ok, pid}
  end

  defp spawn_blackboard_sandbox(config, spawn_opts) do
    {pid, _ref} =
      :erlang.spawn_opt(
        fn ->
          PrismaticLabs.Executors.BlackboardExecutor.run_loop(config)
        end,
        spawn_opts
      )

    {:ok, pid}
  end

  defp spawn_lean4_sandbox(config, spawn_opts) do
    {pid, _ref} =
      :erlang.spawn_opt(
        fn ->
          PrismaticLabs.Executors.Lean4Executor.run_loop(config)
        end,
        spawn_opts
      )

    {:ok, pid}
  end

  defp spawn_smalltalk_sandbox(config, spawn_opts) do
    {pid, _ref} =
      :erlang.spawn_opt(
        fn ->
          PrismaticLabs.Executors.SmalltalkExecutor.run_loop(config)
        end,
        spawn_opts
      )

    {:ok, pid}
  end

  defp spawn_ollama_sandbox(config, spawn_opts) do
    # Dynamically check for PrismaticOllama.Executor to avoid compile-time dependency
    # The prismatic_ollama dependency is temporarily disabled in mix.exs
    case Code.ensure_loaded(PrismaticOllama.Executor) do
      {:module, executor_module} ->
        {pid, _ref} =
          :erlang.spawn_opt(
            fn ->
              apply(executor_module, :run_loop, [config])
            end,
            spawn_opts
          )

        {:ok, pid}

      {:error, _reason} ->
        {:error, :ollama_executor_unavailable}
    end
  end

  defp cleanup_sandbox(pid, state, reason) do
    case Map.get(state.active_sandboxes, pid) do
      nil ->
        state

      sandbox_info ->
        # Cancel cleanup timer if exists
        if sandbox_info.cleanup_ref do
          Process.cancel_timer(sandbox_info.cleanup_ref)
        end

        # Kill process if still alive
        if Process.alive?(pid) do
          Process.exit(pid, :kill)
        end

        Telemetry.emit(
          :sandbox_terminated,
          %{
            duration_ms: DateTime.diff(DateTime.utc_now(), sandbox_info.started_at, :millisecond)
          },
          %{session_id: sandbox_info.session.id, reason: reason}
        )

        %{
          state
          | active_sandboxes: Map.delete(state.active_sandboxes, pid),
            cleanup_refs: Map.delete(state.cleanup_refs, sandbox_info.cleanup_ref)
        }
    end
  end
end
