defmodule PrismaticStorageDuckdb do
  @moduledoc """
  DuckDB storage adapter facade for PrismaticStorage.DuckDB.Adapter.

  This module provides a simplified interface to the DuckDB storage adapter
  and implements the required behaviour for storage adapters.

  ## Usage

      # Create adapter
      adapter = PrismaticStorageDuckdb.new(database_path: "analytics.duckdb")

      # Store data
      :ok = PrismaticStorageDuckdb.put(adapter, "key", %{data: "value"})

      # Retrieve data
      {:ok, data} = PrismaticStorageDuckdb.get(adapter, "key")

  ## Configuration

      config :prismatic_storage_duckdb, PrismaticStorageDuckdb,
        database_path: "priv/data/analytics.duckdb",
        pool_size: 5,
        timeout: 15_000
  """

  alias PrismaticStorage.DuckDB.Adapter

  # Note: Commented out until the behaviour module is properly defined
  # @behaviour PrismaticStorageCore.Adapter

  # Define struct so that contract tests can verify is_struct(adapter, PrismaticStorageDuckdb)
  defstruct [:adapter]

  @type t :: %__MODULE__{adapter: Adapter.t()}

  @doc """
  Returns adapter configuration as a keyword list for contract test compliance.
  """
  @spec __adapter_config__() :: keyword()
  def __adapter_config__ do
    [
      name: "DuckDB",
      description: "Analytics-optimized storage adapter using DuckDB",
      version: "1.0.0",
      capabilities: [:analytical, :columnar, :sql, :json, :fulltext_search],
      traits: __adapter_traits__()
    ]
  end

  @doc """
  Returns the list of traits implemented by this adapter.
  """
  @spec __adapter_traits__() :: [module()]
  def __adapter_traits__ do
    [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]
  end

  @doc """
  Create new DuckDB adapter instance.

  ## Options

  - `:database_path` - Path to DuckDB database file (default: ":memory:")
  - `:pool_size` - Connection pool size (default: 5)
  - `:timeout` - Query timeout in milliseconds (default: 15_000)

  ## Examples

      # In-memory database
      iex> PrismaticStorageDuckdb.new()
      %PrismaticStorageDuckdb{adapter: %PrismaticStorage.DuckDB.Adapter{database_path: ":memory:"}}

      # File-based database
      iex> PrismaticStorageDuckdb.new(database_path: "./knowledge.duckdb")
      %PrismaticStorageDuckdb{adapter: %PrismaticStorage.DuckDB.Adapter{database_path: "./knowledge.duckdb"}}
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{adapter: Adapter.new(opts)}
  end

  @doc """
  Initialize the DuckDB adapter and create necessary tables.
  """
  @spec init(t() | Adapter.t()) :: {:ok, t() | Adapter.t()} | {:error, term()}
  def init(adapter) do
    Adapter.init(unwrap(adapter))
  end

  @doc """
  Store data in DuckDB with the specified key.
  """
  @spec put(t() | Adapter.t(), String.t() | atom(), term()) :: :ok | {:error, term()}
  def put(adapter, key, data, opts \\ []) do
    case Adapter.put(unwrap(adapter), key, data, opts) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Retrieve data from DuckDB by key.
  """
  @spec get(t() | Adapter.t(), String.t() | atom()) :: {:ok, term()} | {:error, term()}
  def get(adapter, key, opts \\ []) do
    Adapter.get(unwrap(adapter), key, opts)
  end

  @doc """
  Delete data from DuckDB by key.
  """
  @spec delete(t() | Adapter.t(), String.t() | atom()) :: :ok | {:error, term()}
  def delete(adapter, key, opts \\ []) do
    case Adapter.delete(unwrap(adapter), key, opts) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  List all keys in the DuckDB storage.
  """
  @spec list_keys(t() | Adapter.t()) :: {:ok, [String.t()]} | {:error, term()}
  def list_keys(adapter, pattern \\ "*") do
    Adapter.list_keys(unwrap(adapter), pattern)
  end

  @doc """
  Check if a key exists in DuckDB storage.
  """
  @spec exists?(t() | Adapter.t(), String.t() | atom()) :: boolean()
  def exists?(adapter, key) do
    Adapter.exists?(unwrap(adapter), key)
  end

  @doc """
  Count the number of items in storage.
  """
  @spec count(t() | Adapter.t(), term()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count(adapter, filter \\ :all) do
    inner = unwrap(adapter)

    case Adapter.list_keys(inner, "*") do
      {:ok, keys} when filter == :all ->
        {:ok, length(keys)}
      {:ok, keys} ->
        # Apply filter if needed (simplified implementation)
        filtered_keys = if is_binary(filter) do
          Enum.filter(keys, &String.contains?(&1, filter))
        else
          keys
        end
        {:ok, length(filtered_keys)}
      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Query the storage (simplified implementation).
  """
  @spec query(t() | Adapter.t(), term()) :: {:ok, [term()]} | {:error, term()}
  def query(adapter, query_term) do
    inner = unwrap(adapter)

    case query_term do
      :all ->
        # Return all data
        case Adapter.list_keys(inner, "*") do
          {:ok, keys} ->
            results = Enum.map(keys, fn key ->
              case Adapter.get(inner, key, []) do
                {:ok, value} -> {key, value}
                {:error, _} -> nil
              end
            end) |> Enum.reject(&is_nil/1)
            {:ok, results}
          {:error, reason} ->
            {:error, reason}
        end
      _ ->
        {:error, :unsupported_query}
    end
  end

  @doc """
  Stream data from storage (simplified implementation).
  """
  def stream(adapter, _opts \\ []) do
    inner = unwrap(adapter)

    case Adapter.list_keys(inner, "*") do
      {:ok, keys} ->
        keys
        |> Stream.map(fn key ->
          case Adapter.get(inner, key, []) do
            {:ok, value} -> {key, value}
            {:error, _} -> nil
          end
        end)
        |> Stream.reject(&is_nil/1)
      {:error, _reason} ->
        []
    end
  end

  @doc """
  Stream data into storage (simplified implementation).
  """
  def stream_into(adapter, stream_data, _opts \\ []) do
    try do
      stream_data
      |> Enum.each(fn {key, value} ->
        case put(adapter, key, value) do
          :ok -> :ok
          {:error, reason} -> throw({:stream_error, reason})
        end
      end)
      {:ok, adapter}
    catch
      {:stream_error, reason} -> {:error, reason}
    end
  end

  # Unwrap the facade struct to get the inner adapter
  defp unwrap(%__MODULE__{adapter: inner}), do: inner
  defp unwrap(%Adapter{} = adapter), do: adapter

  # Delegate additional functions to the underlying adapter

  @doc """
  Get agent specification by name.
  """
  defdelegate get_agent(name), to: Adapter

  @doc """
  List all agents with optional filtering.
  """
  defdelegate list_agents(filters \\ []), to: Adapter

  @doc """
  Find agents by capability.
  """
  defdelegate find_agents_by_capability(capability), to: Adapter

  @doc """
  Get command by name.
  """
  defdelegate get_command(name), to: Adapter

  @doc """
  List all commands.
  """
  defdelegate list_commands(), to: Adapter

  @doc """
  Get knowledge base analytics.
  """
  defdelegate analytics(), to: Adapter

  @doc """
  Full-text search across all knowledge.
  """
  defdelegate search(query_string), to: Adapter
end
