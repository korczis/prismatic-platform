defmodule Prismatic.Societies.Runtime.SocietyRegistry do
  @moduledoc """
  Registry for tracking running society coordinator processes.

  Provides a centralized registry for society coordinators using Elixir's
  built-in Registry module. Each society can have at most one running
  coordinator process at a time.

  ## Usage

      # Register a society coordinator
      {:ok, pid} = SocietyRegistry.register_society(society_id)

      # Lookup a running society
      {:ok, pid} = SocietyRegistry.lookup_society(society_id)

      # List all running societies
      running = SocietyRegistry.list_running_societies()

  """

  @registry_name :society_registry

  @doc """
  Starts the registry.
  """
  @spec start_link() :: {:ok, pid()}
  def start_link do
    Registry.start_link(keys: :unique, name: @registry_name)
  end

  @doc """
  Registers a society coordinator process.

  ## Parameters

  - `society_id` - Unique society identifier

  ## Returns

  - `{:ok, pid}` - Registration successful
  - `{:error, {:already_registered, pid}}` - Society already has a running coordinator

  """
  @spec register_society(binary()) :: {:ok, pid()} | {:error, term()}
  def register_society(society_id) do
    case Registry.register(@registry_name, {:society, society_id}, %{
           started_at: DateTime.utc_now() |> DateTime.truncate(:second),
           society_id: society_id
         }) do
      {:ok, _partition_pid} ->
        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :registry, :registered],
          %{count: 1},
          %{society_id: society_id}
        )

        # Return the actual registered process PID, not the partition PID
        {:ok, self()}

      {:error, {:already_registered, pid}} ->
        {:error, {:already_registered, pid}}
    end
  end

  @doc """
  Unregisters a society coordinator.
  """
  @spec unregister_society(binary()) :: :ok
  def unregister_society(society_id) do
    Registry.unregister(@registry_name, {:society, society_id})

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :registry, :unregistered],
      %{count: 1},
      %{society_id: society_id}
    )

    :ok
  end

  @doc """
  Looks up a society coordinator process.

  ## Returns

  - `{:ok, pid}` - Society coordinator found
  - `{:error, :not_found}` - No coordinator running for this society

  """
  @spec lookup_society(binary()) :: {:ok, pid()} | {:error, :not_found}
  def lookup_society(society_id) do
    case Registry.lookup(@registry_name, {:society, society_id}) do
      [{pid, _metadata}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all running society coordinators.

  ## Returns

  List of maps with society information:
  - `:society_id` - Society identifier
  - `:pid` - Coordinator process PID
  - `:started_at` - When the coordinator was started

  """
  @spec list_running_societies() :: [map()]
  def list_running_societies do
    Registry.select(@registry_name, [
      {
        {{:society, :"$1"}, :"$2", :"$3"},
        [],
        [%{society_id: :"$1", pid: :"$2", metadata: :"$3"}]
      }
    ])
  end

  @doc """
  Gets the count of running society coordinators.
  """
  @spec count_running_societies() :: non_neg_integer()
  def count_running_societies do
    Registry.count(@registry_name)
  end

  @doc """
  Checks if a society has a running coordinator.
  """
  @spec society_running?(binary()) :: boolean()
  def society_running?(society_id) do
    case lookup_society(society_id) do
      {:ok, _pid} -> true
      {:error, :not_found} -> false
    end
  end

  @doc """
  Gets metadata for a running society coordinator.
  """
  @spec get_society_metadata(binary()) :: {:ok, map()} | {:error, :not_found}
  def get_society_metadata(society_id) do
    case Registry.lookup(@registry_name, {:society, society_id}) do
      [{_pid, metadata}] -> {:ok, metadata}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Updates metadata for a running society coordinator.
  """
  @spec update_society_metadata(binary(), map()) :: :ok | {:error, :not_found}
  def update_society_metadata(society_id, new_metadata) do
    case Registry.update_value(@registry_name, {:society, society_id}, fn old_metadata ->
           Map.merge(old_metadata, new_metadata)
         end) do
      {_new_value, _old_value} -> :ok
      :error -> {:error, :not_found}
    end
  end
end
