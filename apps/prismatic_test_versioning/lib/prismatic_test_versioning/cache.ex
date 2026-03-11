defmodule PrismaticTestVersioning.Cache do
  @moduledoc """
  ETS-backed cache for versioned test fixtures.

  Provides fast access to loaded fixtures without repeated disk I/O.
  Cache entries are keyed by {version, type, id} tuples.
  """

  use GenServer
  require Logger

  @ets_table :versioned_fixtures_cache

  # Client API

  @doc """
  Starts the cache server.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores a fixture in the cache.
  """
  @spec put(String.t(), atom(), String.t(), map()) :: :ok
  def put(version, type, id, fixture) do
    :ets.insert(@ets_table, {{version, type, id}, fixture})
    :ok
  end

  @doc """
  Retrieves a fixture from the cache.
  """
  @spec get(String.t(), atom(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(version, type, id) do
    case :ets.lookup(@ets_table, {version, type, id}) do
      [{{^version, ^type, ^id}, fixture}] -> {:ok, fixture}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all cached fixtures for a version and type.
  """
  @spec list(String.t(), atom()) :: list(map())
  def list(version, type) do
    # Pattern match on version and type, extract fixtures
    @ets_table
    |> :ets.match({{version, type, :_}, :"$1"})
    |> List.flatten()
  end

  @doc """
  Stores all fixtures for a version.
  """
  @spec put_version(String.t(), map()) :: :ok
  def put_version(version, fixtures) do
    # Store manifest
    :ets.insert(@ets_table, {{version, :manifest}, Map.get(fixtures, :manifest)})

    # Store individual fixtures by type
    Enum.each([:queries, :responses, :scenarios], fn type ->
      type_fixtures = Map.get(fixtures, type, [])

      Enum.each(type_fixtures, fn fixture ->
        put(version, type, fixture["id"], fixture)
      end)
    end)

    :ok
  end

  @doc """
  Gets the manifest for a version.
  """
  @spec get_manifest(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_manifest(version) do
    case :ets.lookup(@ets_table, {version, :manifest}) do
      [{{^version, :manifest}, manifest}] -> {:ok, manifest}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Clears all cached fixtures for a version.
  """
  @spec clear_version(String.t()) :: :ok
  def clear_version(version) do
    # Delete all entries matching the version
    :ets.match_delete(@ets_table, {{version, :_, :_}, :_})
    :ets.delete(@ets_table, {version, :manifest})
    :ok
  end

  @doc """
  Clears the entire cache.
  """
  @spec clear_all() :: :ok
  def clear_all do
    :ets.delete_all_objects(@ets_table)
    :ok
  end

  @doc """
  Returns cache statistics.
  """
  @spec stats() :: map()
  def stats do
    %{
      size: :ets.info(@ets_table, :size),
      memory: :ets.info(@ets_table, :memory)
    }
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table if it does not exist
    case :ets.info(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])
        Logger.debug("[TestVersioning.Cache] ETS table created")

      _ ->
        Logger.debug("[TestVersioning.Cache] ETS table already exists")
    end

    {:ok, %{}}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.warning("[TestVersioning.Cache] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end
end
