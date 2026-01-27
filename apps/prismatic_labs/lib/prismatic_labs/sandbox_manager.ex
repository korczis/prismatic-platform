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
  alias PrismaticWebWeb.Schemas.{LabSession, LabExecution}

  # Client API

  @doc """
  Creates a new sandbox environment for a lab session.
  """
  @spec create_sandbox(LabSession.t(), map()) :: {:ok, pid()} | {:error, term()}
  def create_sandbox(session, config) do
    GenServer.call(__MODULE__, {:create_sandbox, session, config})
  end

  @doc """
  Executes code in a sandboxed environment.
  """
  @spec execute(pid(), LabExecution.t()) :: {:ok, map()} | {:error, term()}
  def execute(sandbox_pid, execution) do
    GenServer.call(sandbox_pid, {:execute, execution}, execution.execution_time_ms + 1000)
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
    GenServer.call(__MODULE__, :list_active_sandboxes)
  end

  # GenServer implementation

  @impl true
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
          state |
          active_sandboxes: Map.put(state.active_sandboxes, pid, sandbox_info),
          cleanup_refs: Map.put(state.cleanup_refs, cleanup_ref, pid)
        }

        Telemetry.emit(:sandbox_created, %{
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
    # Extract resource limits
    max_memory_kb = get_memory_limit(session.user_id, session.lab_type) * 1024
    max_heap_size = max_memory_kb * 1024 # Convert to bytes

    spawn_opts = [
      max_heap_size: max_heap_size,
      message_queue_len: 1000,
      monitor: true
    ]

    case session.lab_type do
      "playbook" -> spawn_playbook_sandbox(config, spawn_opts)
      "blackboard" -> spawn_blackboard_sandbox(config, spawn_opts)
      "lean4" -> spawn_lean4_sandbox(config, spawn_opts)
      "smalltalk" -> spawn_smalltalk_sandbox(config, spawn_opts)
      _ -> {:error, :unsupported_lab_type}
    end
  end

  defp spawn_playbook_sandbox(config, spawn_opts) do
    pid = Process.spawn(fn ->
      PrismaticLabs.Executors.PlaybookExecutor.run_loop(config)
    end, spawn_opts)

    {:ok, pid}
  end

  defp spawn_blackboard_sandbox(config, spawn_opts) do
    pid = Process.spawn(fn ->
      PrismaticLabs.Executors.BlackboardExecutor.run_loop(config)
    end, spawn_opts)

    {:ok, pid}
  end

  defp spawn_lean4_sandbox(config, spawn_opts) do
    pid = Process.spawn(fn ->
      PrismaticLabs.Executors.Lean4Executor.run_loop(config)
    end, spawn_opts)

    {:ok, pid}
  end

  defp spawn_smalltalk_sandbox(config, spawn_opts) do
    pid = Process.spawn(fn ->
      PrismaticLabs.Executors.SmalltalkExecutor.run_loop(config)
    end, spawn_opts)

    {:ok, pid}
  end

  defp get_memory_limit(user_id, lab_type) do
    # This will integrate with quota system
    case {user_id, lab_type} do
      {_, "lean4"} -> 1024  # 1GB for Lean4
      {_, _} -> 512         # 512MB default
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

        Telemetry.emit(:sandbox_terminated, %{
          session_id: sandbox_info.session.id,
          reason: reason,
          duration_ms: DateTime.diff(DateTime.utc_now(), sandbox_info.started_at, :millisecond)
        })

        %{
          state |
          active_sandboxes: Map.delete(state.active_sandboxes, pid),
          cleanup_refs: Map.delete(state.cleanup_refs, sandbox_info.cleanup_ref)
        }
    end
  end
end