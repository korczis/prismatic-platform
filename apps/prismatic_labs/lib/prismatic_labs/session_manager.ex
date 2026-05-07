# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# credo:disable-for-this-file Credo.Check.Readability.AliasOrder
# credo:disable-for-this-file Credo.Check.Design.ModuleNaming
# Why: Labs sandbox session manager — experimental dev environment.
defmodule PrismaticLabs.SessionManager do
  @moduledoc """
  Manages lab session lifecycle, coordination, and state persistence.

  Features:
  - Session creation and termination
  - State persistence and recovery
  - Integration with web context layer
  - Resource cleanup coordination
  """

  use GenServer
  require Logger

  alias PrismaticLabs.Schemas.{LabExecution, LabSession}
  alias PrismaticLabs.{ResourceMonitor, SandboxManager, Telemetry}

  defp labs_context do
    Application.get_env(:prismatic_labs, :labs_context, PrismaticLabs.Context)
  end

  # Client API

  @doc """
  Creates a new lab session and associated sandbox.
  """
  @spec create_session(map()) :: {:ok, LabSession.t()} | {:error, term()}
  def create_session(attrs) do
    GenServer.call(__MODULE__, {:create_session, attrs}, 5_000)
  end

  @doc """
  Gets an active session with its sandbox process.
  """
  @spec get_session(binary()) :: {:ok, map()} | {:error, :not_found}
  def get_session(session_id) do
    GenServer.call(__MODULE__, {:get_session, session_id}, 5_000)
  end

  @doc """
  Executes code in a session's sandbox.
  """
  @spec execute_in_session(binary(), map()) :: {:ok, LabExecution.t()} | {:error, term()}
  def execute_in_session(session_id, execution_data) do
    GenServer.call(__MODULE__, {:execute_in_session, session_id, execution_data}, 5_000)
  end

  @doc """
  Terminates a session and cleans up all resources.
  """
  @spec terminate_session(binary(), binary()) :: :ok | {:error, term()}
  def terminate_session(session_id, reason \\ "manual") do
    GenServer.call(__MODULE__, {:terminate_session, session_id, reason}, 5_000)
  end

  @doc """
  Lists all active sessions managed by this node.
  """
  @spec list_active_sessions() :: [map()]
  def list_active_sessions do
    GenServer.call(__MODULE__, :list_active_sessions, 5_000)
  end

  @doc """
  Updates session state and persists to database.
  """
  @spec update_session_state(binary(), map()) :: {:ok, LabSession.t()} | {:error, term()}
  def update_session_state(session_id, state_updates) do
    GenServer.call(__MODULE__, {:update_session_state, session_id, state_updates}, 5_000)
  end

  # GenServer implementation

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(_) do
    # Schedule periodic session cleanup
    # Every minute
    Process.send_after(self(), :cleanup_expired_sessions, 60_000)

    state = %{
      # session_id -> %{session: session, sandbox_pid: pid}
      active_sessions: %{},
      # session_id -> timer_ref
      session_timers: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:create_session, attrs}, _from, state) do
    case labs_context().create_session(attrs) do
      {:ok, session} ->
        case create_and_setup_sandbox(session) do
          {:ok, sandbox_pid} ->
            # Setup session monitoring
            session_info = %{
              session: session,
              sandbox_pid: sandbox_pid,
              created_at: DateTime.utc_now()
            }

            # Schedule expiration cleanup if needed
            timer_ref =
              if session.expires_at do
                expires_in = DateTime.diff(session.expires_at, DateTime.utc_now(), :millisecond)
                Process.send_after(self(), {:expire_session, session.id}, max(expires_in, 0))
              end

            new_state = %{
              state
              | active_sessions: Map.put(state.active_sessions, session.id, session_info),
                session_timers:
                  if(timer_ref,
                    do: Map.put(state.session_timers, session.id, timer_ref),
                    else: state.session_timers
                  )
            }

            Telemetry.emit(:session_created, %{}, %{
              session_id: session.id,
              lab_type: session.lab_type,
              user_id: session.user_id
            })

            {:reply, {:ok, session}, new_state}

          {:error, reason} ->
            # Clean up database session if sandbox creation failed
            labs_context().terminate_session(session.id, "sandbox_creation_failed")
            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    case Map.get(state.active_sessions, session_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      session_info ->
        {:reply, {:ok, session_info}, state}
    end
  end

  @impl true
  def handle_call({:execute_in_session, session_id, execution_data}, _from, state) do
    case Map.get(state.active_sessions, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      %{session: session, sandbox_pid: sandbox_pid} ->
        # Create execution record
        case labs_context().create_execution(session.id, execution_data) do
          {:ok, execution} ->
            # Execute in sandbox
            case SandboxManager.execute(sandbox_pid, execution) do
              {:ok, result} ->
                # Update execution with results
                case labs_context().complete_execution(execution.id, result) do
                  {:ok, completed_execution} ->
                    # Update session activity timestamp
                    labs_context().update_session_state(session.id, %{
                      last_activity_at: DateTime.utc_now()
                    })

                    Telemetry.emit(
                      :execution_completed,
                      %{
                        duration_ms: Map.get(result, :execution_time_ms)
                      },
                      %{
                        session_id: session_id,
                        execution_id: execution.id,
                        execution_type: execution.execution_type
                      }
                    )

                    {:reply, {:ok, completed_execution}, state}

                  {:error, reason} ->
                    {:reply, {:error, reason}, state}
                end

              {:error, reason} ->
                # Mark execution as failed
                labs_context().fail_execution(execution.id, %{error: reason})
                {:reply, {:error, reason}, state}
            end

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:terminate_session, session_id, reason}, _from, state) do
    case Map.get(state.active_sessions, session_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      session_info ->
        new_state = cleanup_session(session_id, session_info, reason, state)
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:list_active_sessions, _from, state) do
    sessions =
      state.active_sessions
      |> Enum.map(fn {session_id, info} ->
        %{
          session_id: session_id,
          lab_type: info.session.lab_type,
          user_id: info.session.user_id,
          status: info.session.status,
          created_at: info.created_at,
          expires_at: info.session.expires_at,
          resource_usage: ResourceMonitor.get_process_usage(info.sandbox_pid)
        }
      end)

    {:reply, sessions, state}
  end

  @impl true
  def handle_call({:update_session_state, session_id, state_updates}, _from, state) do
    case labs_context().update_session_state(session_id, state_updates) do
      {:ok, updated_session} ->
        # Update local cache if session is active
        new_state =
          case Map.get(state.active_sessions, session_id) do
            nil ->
              state

            session_info ->
              updated_info = %{session_info | session: updated_session}
              %{state | active_sessions: Map.put(state.active_sessions, session_id, updated_info)}
          end

        {:reply, {:ok, updated_session}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info({:expire_session, session_id}, state) do
    case Map.get(state.active_sessions, session_id) do
      nil ->
        {:noreply, state}

      session_info ->
        Logger.info("Session #{session_id} expired, cleaning up")
        new_state = cleanup_session(session_id, session_info, "expired", state)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:cleanup_expired_sessions, state) do
    # Check for any sessions that should have expired but weren't cleaned up
    current_time = DateTime.utc_now()

    expired_sessions =
      state.active_sessions
      |> Enum.filter(fn {_id, info} ->
        info.session.expires_at &&
          DateTime.compare(current_time, info.session.expires_at) == :gt
      end)

    new_state =
      Enum.reduce(expired_sessions, state, fn {session_id, session_info}, acc_state ->
        Logger.warning("Found expired session #{session_id}, cleaning up")
        cleanup_session(session_id, session_info, "expired_cleanup", acc_state)
      end)

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_expired_sessions, 60_000)

    {:noreply, new_state}
  end

  # Private functions

  defp create_and_setup_sandbox(session) do
    config = %{
      session_id: session.id,
      lab_type: session.lab_type,
      classification_level: session.classification_level,
      config: session.config
    }

    case SandboxManager.create_sandbox(session, config) do
      {:ok, sandbox_pid} ->
        # Set resource limits based on user quotas
        limits = get_resource_limits(session.user_id, session.lab_type)
        ResourceMonitor.set_limits(sandbox_pid, limits)

        {:ok, sandbox_pid}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_resource_limits(user_id, lab_type) do
    # Get quota from database or use defaults
    case labs_context().get_user_quota(user_id, lab_type) do
      {:ok, quota} ->
        %{
          max_memory_mb: quota.max_memory_mb,
          max_cpu_percent: quota.max_cpu_percent,
          max_execution_time_ms: quota.max_execution_time_ms
        }

      {:error, _} ->
        # Use defaults
        %{
          max_memory_mb: 512,
          max_cpu_percent: 50,
          max_execution_time_ms: 30_000
        }
    end
  end

  defp cleanup_session(session_id, session_info, reason, state) do
    # Terminate sandbox
    SandboxManager.terminate_sandbox(session_info.sandbox_pid)

    # Stop resource monitoring
    ResourceMonitor.unmonitor(session_info.sandbox_pid)

    # Cancel expiration timer if exists
    if timer_ref = Map.get(state.session_timers, session_id) do
      Process.cancel_timer(timer_ref)
    end

    # Update database session status
    labs_context().terminate_session(session_id, reason)

    Telemetry.emit(
      :session_terminated,
      %{
        duration_ms: DateTime.diff(DateTime.utc_now(), session_info.created_at, :millisecond)
      },
      %{
        session_id: session_id,
        reason: reason
      }
    )

    %{
      state
      | active_sessions: Map.delete(state.active_sessions, session_id),
        session_timers: Map.delete(state.session_timers, session_id)
    }
  end
end
