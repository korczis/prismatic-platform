defmodule PrismaticReleaseManagement.Supervisor do
  @moduledoc """
  Main supervisor for release management components.

  Supervises core release management processes including version management,
  changelog generation, Git operations coordination, and quality gates.
  """
  use Supervisor

  require Logger

  @doc """
  Start the supervisor with hierarchical fault-tolerant supervision tree.

  ## Examples

      iex> {:ok, pid} = PrismaticReleaseManagement.Supervisor.start_link([])
      iex> is_pid(pid)
      true

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Core release coordination
      {PrismaticReleaseManagement.ReleaseCoordinator, []},

      # Version management
      {PrismaticReleaseManagement.VersionManager, []},

      # Git operations handler
      {PrismaticReleaseManagement.GitOperations, []},

      # Quality gates coordinator
      {PrismaticReleaseManagement.QualityGates, []},

      # Changelog generation
      {PrismaticReleaseManagement.ChangelogGenerator, []},

      # Release metrics collector
      {PrismaticReleaseManagement.MetricsCollector, []}
    ]

    Supervisor.init(children, strategy: :one_for_one, max_restarts: 5, max_seconds: 60)
  end

  @doc """
  Get status of all supervised children.

  ## Returns

  * `{:ok, children}` - List of child processes with their status
  * `{:error, reason}` - Error getting children status

  """
  @spec children_status() :: {:ok, [map()]} | {:error, term()}
  def children_status do
    try do
      children =
        __MODULE__
        |> Supervisor.which_children()
        |> Enum.map(&format_child_status/1)

      {:ok, children}
    rescue
      error ->
        Logger.error("Failed to get children status: #{inspect(error)}")
        {:error, {:supervisor_error, error}}
    end
  end

  @doc """
  Restart a specific child process.

  ## Parameters

  * `child_id` - The ID of the child process to restart

  ## Returns

  * `:ok` - Child successfully restarted
  * `{:error, reason}` - Failed to restart child

  """
  @spec restart_child(term()) :: :ok | {:error, term()}
  def restart_child(child_id) do
    case Supervisor.restart_child(__MODULE__, child_id) do
      {:ok, _pid} ->
        Logger.info("Successfully restarted child: #{inspect(child_id)}")
        :ok

      {:ok, _pid, _info} ->
        Logger.info("Successfully restarted child with info: #{inspect(child_id)}")
        :ok

      {:error, reason} = error ->
        Logger.error("Failed to restart child #{inspect(child_id)}: #{inspect(reason)}")
        error
    end
  end

  # Private helper functions

  @spec format_child_status({term(), pid() | :undefined, atom(), [module()]}) :: map()
  defp format_child_status({id, pid, type, modules}) do
    %{
      id: id,
      pid: pid,
      type: type,
      modules: modules,
      status: determine_child_status(pid),
      memory_usage: get_child_memory(pid),
      message_queue_len: get_message_queue_len(pid)
    }
  end

  @spec determine_child_status(pid() | :undefined) :: :running | :stopped | :unknown
  defp determine_child_status(pid) when is_pid(pid) do
    if Process.alive?(pid), do: :running, else: :stopped
  end

  defp determine_child_status(_), do: :unknown

  @spec get_child_memory(pid() | :undefined) :: non_neg_integer() | nil
  defp get_child_memory(pid) when is_pid(pid) do
    case Process.info(pid, :memory) do
      {:memory, bytes} -> bytes
      _ -> nil
    end
  end

  defp get_child_memory(_), do: nil

  @spec get_message_queue_len(pid() | :undefined) :: non_neg_integer() | nil
  defp get_message_queue_len(pid) when is_pid(pid) do
    case Process.info(pid, :message_queue_len) do
      {:message_queue_len, len} -> len
      _ -> nil
    end
  end

  defp get_message_queue_len(_), do: nil
end