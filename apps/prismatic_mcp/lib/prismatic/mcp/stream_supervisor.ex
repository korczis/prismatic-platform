defmodule Prismatic.MCP.StreamSupervisor do
  @moduledoc """
  Dynamic Supervisor for managing real-time collaboration streams.

  Supervises CollaborationStream processes with fault tolerance and isolation.
  Each stream process is supervised independently for maximum resilience.
  """

  use DynamicSupervisor
  require Logger

  alias Prismatic.MCP.CollaborationStream

  # ===========================================================================
  # PUBLIC API
  # ===========================================================================

  @doc """
  Starts the StreamSupervisor.
  """
  @spec start_link(keyword()) :: DynamicSupervisor.on_start()
  def start_link(opts \\ []) do
    DynamicSupervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts a new collaboration stream under supervision.
  """
  @spec start_stream(String.t(), [String.t()]) :: DynamicSupervisor.on_start_child()
  def start_stream(session_id, agents) do
    child_spec = {CollaborationStream, session_id: session_id, agents: agents}

    case DynamicSupervisor.start_child(__MODULE__, child_spec) do
      {:ok, pid} = result ->
        Logger.info("Started collaboration stream",
          session_id: session_id,
          agents: agents,
          pid: inspect(pid)
        )

        result

      {:error, {:already_started, pid}} ->
        Logger.warning("Collaboration stream already exists",
          session_id: session_id,
          pid: inspect(pid)
        )

        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("Failed to start collaboration stream",
          session_id: session_id,
          agents: agents,
          reason: inspect(reason)
        )

        error
    end
  end

  @doc """
  Terminates a collaboration stream.
  """
  @spec terminate_stream(pid()) :: :ok | {:error, :not_found}
  def terminate_stream(pid) when is_pid(pid) do
    case DynamicSupervisor.terminate_child(__MODULE__, pid) do
      :ok ->
        Logger.info("Terminated collaboration stream", pid: inspect(pid))
        :ok

      {:error, :not_found} = error ->
        Logger.warning("Collaboration stream not found", pid: inspect(pid))
        error
    end
  end

  @doc """
  Terminates a collaboration stream by session ID.
  """
  @spec terminate_stream_by_session(String.t()) :: :ok | {:error, :not_found}
  def terminate_stream_by_session(session_id) do
    case find_stream_by_session(session_id) do
      {:ok, pid} ->
        terminate_stream(pid)

      {:error, :not_found} = error ->
        Logger.warning("No collaboration stream found for session", session_id: session_id)
        error
    end
  end

  @doc """
  Lists all active collaboration streams.
  """
  @spec list_streams() :: [%{pid: pid(), session_id: String.t(), agents: [String.t()]}]
  def list_streams do
    __MODULE__
    |> DynamicSupervisor.which_children()
    |> Enum.map(fn {_, pid, :worker, [CollaborationStream]} ->
      case CollaborationStream.get_info(pid) do
        {:ok, info} ->
          %{
            pid: pid,
            session_id: info.session_id,
            agents: info.agents
          }

        {:error, _} ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  @doc """
  Gets stream count and health metrics.
  """
  @spec get_metrics() :: %{
          active_streams: non_neg_integer(),
          total_children: non_neg_integer(),
          healthy_streams: non_neg_integer(),
          unhealthy_streams: non_neg_integer()
        }
  def get_metrics do
    children = DynamicSupervisor.which_children(__MODULE__)
    active_streams = length(children)

    {healthy, unhealthy} =
      children
      |> Enum.map(fn {_, pid, :worker, [CollaborationStream]} ->
        case CollaborationStream.health_check(pid) do
          {:ok, :healthy} -> :healthy
          _ -> :unhealthy
        end
      end)
      |> Enum.split_with(&(&1 == :healthy))

    %{
      active_streams: active_streams,
      total_children: active_streams,
      healthy_streams: length(healthy),
      unhealthy_streams: length(unhealthy)
    }
  end

  @doc """
  Finds a stream process by session ID.
  """
  @spec find_stream_by_session(String.t()) :: {:ok, pid()} | {:error, :not_found}
  def find_stream_by_session(session_id) do
    __MODULE__
    |> DynamicSupervisor.which_children()
    |> Enum.find_value({:error, :not_found}, fn {_, pid, :worker, [CollaborationStream]} ->
      case CollaborationStream.get_info(pid) do
        {:ok, %{session_id: ^session_id}} -> {:ok, pid}
        _ -> nil
      end
    end)
  end

  # ===========================================================================
  # DynamicSupervisor Callbacks
  # ===========================================================================

  @impl true
  def init(_opts) do
    DynamicSupervisor.init(
      strategy: :one_for_one,
      max_restarts: 5,
      max_seconds: 30
    )
  end
end
