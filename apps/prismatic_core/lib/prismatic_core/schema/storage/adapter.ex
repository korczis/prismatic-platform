defmodule PrismaticCore.Schema.Storage.Adapter do
  @moduledoc """
  Core schema for Storage Adapters shared across the Prismatic Platform.

  This schema defines the structure for storage adapter configurations,
  which represent different storage backends (ETS, PostgreSQL, Meilisearch,
  KuzuDB, Redis, etc.) and their specific configurations.

  ## Fields

  - `id` - Unique identifier (UUID)
  - `name` - Human-readable adapter name
  - `adapter_type` - Type of storage adapter
  - `config` - Adapter-specific configuration
  - `is_active` - Whether the adapter is active
  - `health_status` - Current health status
  - `metadata` - Additional metadata

  ## Adapter Types

  - `:ets` - In-memory ETS tables
  - `:ecto` - PostgreSQL via Ecto
  - `:meilisearch` - Full-text search engine
  - `:kuzudb` - Graph database
  - `:redis` - Redis cache
  - `:s3` - Object storage

  ## Usage

      adapter = %PrismaticCore.Schema.Storage.Adapter{
        name: "Primary Database",
        adapter_type: :ecto,
        config: %{
          repo: MyApp.Repo,
          pool_size: 20,
          timeout: 5000
        },
        is_active: true
      }

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type adapter_type :: :ets | :ecto | :meilisearch | :kuzudb | :redis | :s3
  @type health_status :: :healthy | :degraded | :unhealthy | :unknown

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          adapter_type: adapter_type(),
          config: map(),
          is_active: boolean(),
          health_status: health_status(),
          last_health_check: NaiveDateTime.t() | nil,
          metadata: map(),
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__]}
  @primary_key {:id, :binary_id, autogenerate: true}

  schema "storage_adapters" do
    field(:name, :string)
    field(:adapter_type, Ecto.Enum, values: [:ets, :ecto, :meilisearch, :kuzudb, :redis, :s3])
    field(:config, :map, default: %{})
    field(:is_active, :boolean, default: true)
    field(:health_status, Ecto.Enum, values: [:healthy, :degraded, :unhealthy, :unknown], default: :unknown)
    field(:last_health_check, :utc_datetime_usec)
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a storage adapter.

  ## Parameters

    - `adapter` - Adapter struct (can be empty for creation)
    - `attrs` - Attributes to change

  ## Returns

    - Ecto changeset

  ## Examples

      changeset = PrismaticCore.Schema.Storage.Adapter.changeset(%PrismaticCore.Schema.Storage.Adapter{}, %{
        name: "Cache Layer",
        adapter_type: :ets,
        config: %{table_name: :cache, read_concurrency: true}
      })

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.Storage.Adapter.changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.Storage.Adapter.changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.Storage.Adapter.changeset(arg_3, %{})
    result
  """
  def changeset(adapter, attrs) do
    adapter
    |> cast(attrs, [
      :name,
      :adapter_type,
      :config,
      :is_active,
      :health_status,
      :last_health_check,
      :metadata
    ])
    |> validate_required([:name, :adapter_type])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_adapter_config()
    |> validate_metadata()
    |> unique_constraint(:name)
    |> trim_fields()
  end

  @doc """
  Creates a changeset for updating health status.

  ## Parameters

    - `adapter` - Existing adapter struct
    - `status` - New health status
    - `timestamp` - Health check timestamp (defaults to now)

  ## Returns

    - Ecto changeset

  """
  @spec health_changeset(t(), health_status(), NaiveDateTime.t() | nil) :: Ecto.Changeset.t()
  @doc """
  Executes health changeset.

    iex> PrismaticCore.Schema.Storage.Adapter.health_changeset(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Storage.Adapter.health_changeset(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Storage.Adapter.health_changeset(arg_3, arg_3, arg_3)
    result
  """
  def health_changeset(adapter, status, timestamp \\ nil) do
    timestamp = timestamp || DateTime.utc_now() |> DateTime.truncate(:second)

    adapter
    |> cast(%{health_status: status, last_health_check: timestamp}, [:health_status, :last_health_check])
    |> validate_required([:health_status, :last_health_check])
  end

  @doc """
  Gets the default configuration for an adapter type.

  ## Parameters

    - `adapter_type` - Type of adapter

  ## Returns

    - Default configuration map

  ## Examples

      config = PrismaticCore.Schema.Storage.Adapter.default_config(:ets)

  """
  @spec default_config(adapter_type()) :: map()
  @doc """
  Executes default config.

    iex> PrismaticCore.Schema.Storage.Adapter.default_config(:value)
    result

    iex> PrismaticCore.Schema.Storage.Adapter.default_config(:value)
    result

    iex> PrismaticCore.Schema.Storage.Adapter.default_config(:value)
    result
  """
  def default_config(:ets) do
    %{
      table_name: :storage,
      table_type: :set,
      read_concurrency: true,
      write_concurrency: true,
      compressed: false
    }
  end

  @spec default_config(term()) :: term()
  def default_config(:ecto) do
    %{
      pool_size: 10,
      timeout: 5000,
      queue_target: 50,
      queue_interval: 1000
    }
  end

  @spec default_config(term()) :: term()
  def default_config(:meilisearch) do
    %{
      host: "localhost:7700",
      api_key: nil,
      index_name: "storage",
      timeout: 5000
    }
  end

  @spec default_config(term()) :: term()
  def default_config(:kuzudb) do
    %{
      database_path: "./kuzu_db",
      buffer_pool_size: 1024,
      max_num_threads: 4
    }
  end

  @spec default_config(term()) :: term()
  def default_config(:redis) do
    %{
      host: "localhost",
      port: 6379,
      database: 0,
      pool_size: 10,
      timeout: 5000
    }
  end

  @spec default_config(term()) :: term()
  def default_config(:s3) do
    %{
      bucket: "prismatic-storage",
      region: "us-east-1",
      access_key_id: nil,
      secret_access_key: nil
    }
  end

  @doc """
  Validates adapter configuration against adapter type requirements.

  ## Parameters

    - `adapter_type` - Type of adapter
    - `config` - Configuration to validate

  ## Returns

    - `{:ok, config}` or `{:error, reasons}`

  ## Examples

      {:ok, config} = PrismaticCore.Schema.Storage.Adapter.validate_config(:ets, %{
        table_name: :my_table,
        read_concurrency: true
      })

  """
  @spec validate_config(adapter_type(), map()) :: {:ok, map()} | {:error, [String.t()]}
  @doc """
  Validates config given adapter type and given config.

    iex> PrismaticCore.Schema.Storage.Adapter.validate_config(arg_1, %{})
    {:ok, validated}

    iex> PrismaticCore.Schema.Storage.Adapter.validate_config(arg_2, %{})
    {:ok, validated}

    iex> PrismaticCore.Schema.Storage.Adapter.validate_config(arg_3, %{})
    {:ok, validated}
  """
  def validate_config(adapter_type, config) when is_map(config) do
    case adapter_type do
      :ets -> validate_ets_config(config)
      :ecto -> validate_ecto_config(config)
      :meilisearch -> validate_meilisearch_config(config)
      :kuzudb -> validate_kuzudb_config(config)
      :redis -> validate_redis_config(config)
      :s3 -> validate_s3_config(config)
    end
  end

  @doc """
  Creates a deterministic UUID for an adapter based on name and type.

  ## Parameters

    - `name` - Adapter name
    - `adapter_type` - Adapter type

  ## Returns

    - UUID string

  """
  @spec deterministic_id(String.t(), adapter_type()) :: String.t()
  @doc """
  Executes deterministic id.

    iex> PrismaticCore.Schema.Storage.Adapter.deterministic_id("name_1", arg_1)
    result

    iex> PrismaticCore.Schema.Storage.Adapter.deterministic_id("name_2", arg_2)
    result

    iex> PrismaticCore.Schema.Storage.Adapter.deterministic_id("name_3", arg_3)
    result
  """
  def deterministic_id(name, adapter_type) do
    PrismaticCore.Utils.UUID.from_adapter(name, to_string(adapter_type))
  end

  @doc """
  Gets all available adapter types.

  ## Returns

    - List of adapter type atoms

  """
  @spec adapter_types() :: [adapter_type()]
  def adapter_types do
    [:ets, :ecto, :meilisearch, :kuzudb, :redis, :s3]
  end

  @doc """
  Gets all available health status values.

  ## Returns

    - List of health status atoms

  """
  @spec health_statuses() :: [health_status()]
  def health_statuses do
    [:healthy, :degraded, :unhealthy, :unknown]
  end

  # Private helper functions

  defp trim_fields(changeset) do
    case get_change(changeset, :name) do
      nil -> changeset
      name -> put_change(changeset, :name, String.trim(name))
    end
  end

  defp validate_adapter_config(changeset) do
    adapter_type = get_field(changeset, :adapter_type)
    config = get_field(changeset, :config, %{})

    if adapter_type do
      case validate_config(adapter_type, config) do
        {:ok, _} -> changeset
        {:error, errors} -> add_error(changeset, :config, Enum.join(errors, "; "))
      end
    else
      changeset
    end
  end

  defp validate_metadata(changeset) do
    validate_change(changeset, :metadata, fn :metadata, metadata ->
      case metadata do
        %{} = _map -> []
        _ -> [metadata: "must be a map"]
      end
    end)
  end

  # Adapter-specific validation functions

  defp validate_ets_config(config) do
    errors = []

    # Validate table_name
    errors =
      case Map.get(config, :table_name) do
        nil -> ["table_name is required" | errors]
        name when is_atom(name) -> errors
        _ -> ["table_name must be an atom" | errors]
      end

    # Validate table_type
    errors =
      case Map.get(config, :table_type) do
        nil -> errors  # Optional
        type when type in [:set, :ordered_set, :bag, :duplicate_bag] -> errors
        _ -> ["table_type must be one of: set, ordered_set, bag, duplicate_bag" | errors]
      end

    if errors == [] do
      {:ok, config}
    else
      {:error, Enum.reverse(errors)}
    end
  end

  defp validate_ecto_config(config) do
    errors = []

    # Validate pool_size
    errors =
      case Map.get(config, :pool_size) do
        nil -> errors  # Optional
        size when is_integer(size) and size > 0 -> errors
        _ -> ["pool_size must be a positive integer" | errors]
      end

    # Validate timeout
    errors =
      case Map.get(config, :timeout) do
        nil -> errors  # Optional
        timeout when is_integer(timeout) and timeout > 0 -> errors
        _ -> ["timeout must be a positive integer" | errors]
      end

    if errors == [] do
      {:ok, config}
    else
      {:error, Enum.reverse(errors)}
    end
  end

  defp validate_meilisearch_config(config) do
    errors = []

    # Validate host
    errors =
      case Map.get(config, :host) do
        nil -> ["host is required" | errors]
        host when is_binary(host) -> errors
        _ -> ["host must be a string" | errors]
      end

    if errors == [] do
      {:ok, config}
    else
      {:error, Enum.reverse(errors)}
    end
  end

  defp validate_kuzudb_config(config) do
    errors = []

    # Validate database_path
    errors =
      case Map.get(config, :database_path) do
        nil -> ["database_path is required" | errors]
        path when is_binary(path) -> errors
        _ -> ["database_path must be a string" | errors]
      end

    if errors == [] do
      {:ok, config}
    else
      {:error, Enum.reverse(errors)}
    end
  end

  defp validate_redis_config(config) do
    errors = []

    # Validate host
    errors =
      case Map.get(config, :host) do
        nil -> ["host is required" | errors]
        host when is_binary(host) -> errors
        _ -> ["host must be a string" | errors]
      end

    # Validate port
    errors =
      case Map.get(config, :port) do
        nil -> errors  # Optional
        port when is_integer(port) and port > 0 and port <= 65535 -> errors
        _ -> ["port must be an integer between 1 and 65535" | errors]
      end

    if errors == [] do
      {:ok, config}
    else
      {:error, Enum.reverse(errors)}
    end
  end

  defp validate_s3_config(config) do
    errors = []

    # Validate bucket
    errors =
      case Map.get(config, :bucket) do
        nil -> ["bucket is required" | errors]
        bucket when is_binary(bucket) -> errors
        _ -> ["bucket must be a string" | errors]
      end

    # Validate region
    errors =
      case Map.get(config, :region) do
        nil -> ["region is required" | errors]
        region when is_binary(region) -> errors
        _ -> ["region must be a string" | errors]
      end

    if errors == [] do
      {:ok, config}
    else
      {:error, Enum.reverse(errors)}
    end
  end
end
