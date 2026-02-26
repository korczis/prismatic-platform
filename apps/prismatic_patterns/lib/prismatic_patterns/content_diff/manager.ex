defmodule PrismaticPatterns.ContentDiff.Manager do
  @moduledoc """
  GenServer for managing content diff detection with persistent storage.

  Provides automatic hash storage and retrieval with configurable backends.
  """

  use GenServer
  require Logger

  alias PrismaticPatterns.ContentDiff

  defstruct [:storage_backend, :storage_opts, :cache]

  @type source_id :: ContentDiff.source_id()
  @type content :: ContentDiff.content()
  @type hash :: ContentDiff.hash()

  # Client API

  @doc """
  Starts the ContentDiff Manager.

  ## Options
  - `:storage_backend` - :memory | :ets | :file (default: :memory)
  - `:storage_opts` - Backend-specific options
  - `:name` - Process name (default: __MODULE__)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Checks if content changed and updates stored hash if it did.

  Returns `{:changed, old_hash, new_hash}` or `{:unchanged, hash}`.
  """
  @spec check_and_update(GenServer.server(), source_id(), content()) ::
          {:changed, hash() | nil, hash()} | {:unchanged, hash()}
  def check_and_update(server \\ __MODULE__, source_id, content) do
    GenServer.call(server, {:check_and_update, source_id, content})
  end

  @doc """
  Gets stored hash for a source.
  """
  @spec get_hash(GenServer.server(), source_id()) :: hash() | nil
  def get_hash(server \\ __MODULE__, source_id) do
    GenServer.call(server, {:get_hash, source_id})
  end

  @doc """
  Stores hash for a source.
  """
  @spec put_hash(GenServer.server(), source_id(), hash()) :: :ok
  def put_hash(server \\ __MODULE__, source_id, hash) do
    GenServer.call(server, {:put_hash, source_id, hash})
  end

  @doc """
  Gets all stored hashes.
  """
  @spec get_all_hashes(GenServer.server()) :: %{source_id() => hash()}
  def get_all_hashes(server \\ __MODULE__) do
    GenServer.call(server, :get_all_hashes)
  end

  @doc """
  Clears all stored hashes.
  """
  @spec clear_all(GenServer.server()) :: :ok
  def clear_all(server \\ __MODULE__) do
    GenServer.call(server, :clear_all)
  end

  @doc """
  Batch check for multiple sources.
  """
  @spec batch_check(GenServer.server(), [{source_id(), content()}]) ::
          [{source_id(), {:changed | :unchanged, hash() | nil, hash()}}]
  def batch_check(server \\ __MODULE__, sources) do
    GenServer.call(server, {:batch_check, sources})
  end

  # GenServer implementation

  @impl true
  def init(opts) do
    storage_backend = Keyword.get(opts, :storage_backend, :memory)
    storage_opts = Keyword.get(opts, :storage_opts, [])

    state = %__MODULE__{
      storage_backend: storage_backend,
      storage_opts: storage_opts,
      cache: %{}
    }

    case initialize_storage(storage_backend, storage_opts) do
      {:ok, updated_state} ->
        Logger.info("ContentDiff.Manager started with #{storage_backend} backend")
        {:ok, updated_state}

      {:error, reason} ->
        Logger.error("Failed to initialize ContentDiff.Manager: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:check_and_update, source_id, content}, _from, state) do
    new_hash = ContentDiff.hash_content(content)
    old_hash = get_stored_hash(source_id, state)

    if new_hash == old_hash do
      {:reply, {:unchanged, new_hash}, state}
    else
      updated_state = put_stored_hash(source_id, new_hash, state)
      {:reply, {:changed, old_hash, new_hash}, updated_state}
    end
  end

  @impl true
  def handle_call({:get_hash, source_id}, _from, state) do
    hash = get_stored_hash(source_id, state)
    {:reply, hash, state}
  end

  @impl true
  def handle_call({:put_hash, source_id, hash}, _from, state) do
    updated_state = put_stored_hash(source_id, hash, state)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:get_all_hashes, _from, state) do
    all_hashes = get_all_stored_hashes(state)
    {:reply, all_hashes, state}
  end

  @impl true
  def handle_call(:clear_all, _from, state) do
    updated_state = clear_all_stored_hashes(state)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:batch_check, sources}, _from, state) do
    {results, updated_state} =
      Enum.map_reduce(sources, state, fn {source_id, content}, acc_state ->
        new_hash = ContentDiff.hash_content(content)
        old_hash = get_stored_hash(source_id, acc_state)

        if new_hash == old_hash do
          result = {source_id, {:unchanged, old_hash, new_hash}}
          {result, acc_state}
        else
          updated_acc_state = put_stored_hash(source_id, new_hash, acc_state)
          result = {source_id, {:changed, old_hash, new_hash}}
          {result, updated_acc_state}
        end
      end)

    {:reply, results, updated_state}
  end

  # Storage backend implementations

  defp initialize_storage(:memory, _opts) do
    state = %__MODULE__{
      storage_backend: :memory,
      storage_opts: [],
      cache: %{}
    }

    {:ok, state}
  end

  defp initialize_storage(:ets, opts) do
    table_name = Keyword.get(opts, :table_name, :content_diff_hashes)
    ets_opts = Keyword.get(opts, :ets_opts, [:set, :public, :named_table])

    case :ets.info(table_name) do
      :undefined ->
        :ets.new(table_name, ets_opts)

      _info ->
        :ok  # Table already exists
    end

    state = %__MODULE__{
      storage_backend: :ets,
      storage_opts: [table_name: table_name],
      cache: %{}
    }

    {:ok, state}
  end

  defp initialize_storage(:file, opts) do
    file_path = Keyword.get(opts, :file_path, "content_diff_hashes.dat")

    # Load existing hashes from file
    cache =
      case File.read(file_path) do
        {:ok, binary} ->
          :erlang.binary_to_term(binary)

        {:error, :enoent} ->
          %{}

        {:error, reason} ->
          Logger.warn("Failed to load hash cache from #{file_path}: #{inspect(reason)}")
          %{}
      end

    state = %__MODULE__{
      storage_backend: :file,
      storage_opts: [file_path: file_path],
      cache: cache
    }

    {:ok, state}
  end

  defp get_stored_hash(source_id, %{storage_backend: :memory, cache: cache}) do
    Map.get(cache, source_id)
  end

  defp get_stored_hash(source_id, %{storage_backend: :ets, storage_opts: opts}) do
    table_name = Keyword.get(opts, :table_name)

    case :ets.lookup(table_name, source_id) do
      [{^source_id, hash}] -> hash
      [] -> nil
    end
  end

  defp get_stored_hash(source_id, %{storage_backend: :file, cache: cache}) do
    Map.get(cache, source_id)
  end

  defp put_stored_hash(source_id, hash, %{storage_backend: :memory, cache: cache} = state) do
    %{state | cache: Map.put(cache, source_id, hash)}
  end

  defp put_stored_hash(source_id, hash, %{storage_backend: :ets, storage_opts: opts} = state) do
    table_name = Keyword.get(opts, :table_name)
    :ets.insert(table_name, {source_id, hash})
    state
  end

  defp put_stored_hash(source_id, hash, %{storage_backend: :file, cache: cache} = state) do
    updated_cache = Map.put(cache, source_id, hash)
    save_cache_to_file(updated_cache, state.storage_opts)
    %{state | cache: updated_cache}
  end

  defp get_all_stored_hashes(%{storage_backend: :memory, cache: cache}) do
    cache
  end

  defp get_all_stored_hashes(%{storage_backend: :ets, storage_opts: opts}) do
    table_name = Keyword.get(opts, :table_name)
    :ets.tab2list(table_name) |> Map.new()
  end

  defp get_all_stored_hashes(%{storage_backend: :file, cache: cache}) do
    cache
  end

  defp clear_all_stored_hashes(%{storage_backend: :memory} = state) do
    %{state | cache: %{}}
  end

  defp clear_all_stored_hashes(%{storage_backend: :ets, storage_opts: opts} = state) do
    table_name = Keyword.get(opts, :table_name)
    :ets.delete_all_objects(table_name)
    state
  end

  defp clear_all_stored_hashes(%{storage_backend: :file} = state) do
    save_cache_to_file(%{}, state.storage_opts)
    %{state | cache: %{}}
  end

  defp save_cache_to_file(cache, opts) do
    file_path = Keyword.get(opts, :file_path)
    binary = :erlang.term_to_binary(cache)

    case File.write(file_path, binary) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.error("Failed to save hash cache to #{file_path}: #{inspect(reason)}")
        :error
    end
  end
end