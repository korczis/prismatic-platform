defmodule Prismatic.Adapters.Adapter do
  @moduledoc """
  Ecto schema for storage adapters.

  Manages the configuration and state of storage adapters in the Prismatic system.
  Each adapter represents a connection to a specific storage backend (ETS, PostgreSQL,
  Meilisearch, KuzuDB, etc.) with its own configuration and health metrics.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          name: String.t(),
          type: String.t(),
          description: String.t() | nil,
          configuration: map(),
          status: String.t(),
          healthy: boolean(),
          last_health_check: DateTime.t() | nil,
          operations_per_second: integer(),
          average_latency_ms: integer(),
          total_operations: integer(),
          error_count: integer(),
          last_error: String.t() | nil,
          last_error_at: DateTime.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "adapters" do
    field :name, :string
    field :type, :string
    field :description, :string
    field :configuration, :map, default: %{}
    field :status, :string, default: "inactive"
    field :healthy, :boolean, default: false
    field :last_health_check, :utc_datetime
    field :operations_per_second, :integer, default: 0
    field :average_latency_ms, :integer, default: 0
    field :total_operations, :integer, default: 0
    field :error_count, :integer, default: 0
    field :last_error, :string
    field :last_error_at, :utc_datetime
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @valid_types ~w(ets ecto meilisearch kuzudb redis s3)
  @valid_statuses ~w(active inactive error maintenance)

  @doc """
  Builds a changeset for creating a new adapter.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(adapter, attrs) do
    adapter
    |> cast(attrs, [:name, :type, :description, :configuration, :status, :metadata])
    |> validate_required([:name, :type])
    |> validate_inclusion(:type, @valid_types)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> unique_constraint(:name)
    |> validate_configuration()
  end

  @doc """
  Builds a changeset for updating adapter health metrics.
  """
  @spec health_changeset(term(), term()) :: term()
  def health_changeset(adapter, attrs) do
    adapter
    |> cast(attrs, [
      :healthy,
      :last_health_check,
      :operations_per_second,
      :average_latency_ms,
      :total_operations,
      :error_count,
      :last_error,
      :last_error_at
    ])
    |> validate_number(:operations_per_second, greater_than_or_equal_to: 0)
    |> validate_number(:average_latency_ms, greater_than_or_equal_to: 0)
    |> validate_number(:total_operations, greater_than_or_equal_to: 0)
    |> validate_number(:error_count, greater_than_or_equal_to: 0)
  end

  @doc """
  Builds a changeset for updating adapter status.
  """
  @spec status_changeset(term(), term()) :: term()
  def status_changeset(adapter, attrs) do
    adapter
    |> cast(attrs, [:status])
    |> validate_inclusion(:status, @valid_statuses)
  end

  @doc """
  Returns all valid adapter types.
  """
  def valid_types, do: @valid_types

  @doc """
  Returns all valid adapter statuses.
  """
  def valid_statuses, do: @valid_statuses

  @doc """
  Returns the display name for an adapter type.
  """
  @spec type_display_name(term()) :: term()
  def type_display_name(type) do
    case type do
      "ets" -> "In-Memory (ETS)"
      "ecto" -> "Database (PostgreSQL)"
      "meilisearch" -> "Search Engine (Meilisearch)"
      "kuzudb" -> "Graph Database (KuzuDB)"
      "redis" -> "Cache (Redis)"
      "s3" -> "Object Storage (S3)"
      _ -> String.capitalize(type)
    end
  end

  @doc """
  Returns the status color class for Flowbite badges.
  """
  @spec status_color_class(term()) :: term()
  def status_color_class(status) do
    case status do
      "active" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      "inactive" -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
      "error" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      "maintenance" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  @doc """
  Returns the health color class for indicators.
  """
  @spec health_color_class(term()) :: term()
  def health_color_class(healthy) do
    if healthy do
      "text-green-600 dark:text-green-400"
    else
      "text-red-600 dark:text-red-400"
    end
  end

  # Private function to validate configuration based on adapter type
  defp validate_configuration(changeset) do
    case get_field(changeset, :type) do
      "ets" -> validate_ets_configuration(changeset)
      "ecto" -> validate_ecto_configuration(changeset)
      "meilisearch" -> validate_meilisearch_configuration(changeset)
      "kuzudb" -> validate_kuzudb_configuration(changeset)
      "redis" -> validate_redis_configuration(changeset)
      "s3" -> validate_s3_configuration(changeset)
      _ -> changeset
    end
  end

  defp validate_ets_configuration(changeset) do
    configuration = get_field(changeset, :configuration) || %{}

    # ETS adapters can have optional max_size and ttl settings
    if Map.has_key?(configuration, "max_size") do
      case Integer.parse(to_string(configuration["max_size"])) do
        {size, ""} when size > 0 -> changeset
        _ -> add_error(changeset, :configuration, "max_size must be a positive integer")
      end
    else
      changeset
    end
  end

  defp validate_ecto_configuration(changeset) do
    configuration = get_field(changeset, :configuration) || %{}

    # Ecto adapters should have database connection settings
    required_fields = ["database", "username", "hostname"]
    missing_fields = Enum.filter(required_fields, &(!Map.has_key?(configuration, &1)))

    if Enum.empty?(missing_fields) do
      changeset
    else
      add_error(
        changeset,
        :configuration,
        "missing required fields: #{Enum.join(missing_fields, ", ")}"
      )
    end
  end

  defp validate_meilisearch_configuration(changeset) do
    configuration = get_field(changeset, :configuration) || %{}

    # Meilisearch adapters need host and optionally api_key
    if Map.has_key?(configuration, "host") do
      changeset
    else
      add_error(changeset, :configuration, "host is required for Meilisearch adapters")
    end
  end

  defp validate_kuzudb_configuration(changeset) do
    configuration = get_field(changeset, :configuration) || %{}

    # KuzuDB adapters need database_path
    if Map.has_key?(configuration, "database_path") do
      changeset
    else
      add_error(changeset, :configuration, "database_path is required for KuzuDB adapters")
    end
  end

  defp validate_redis_configuration(changeset) do
    configuration = get_field(changeset, :configuration) || %{}

    # Redis adapters need host and port
    required_fields = ["host", "port"]
    missing_fields = Enum.filter(required_fields, &(!Map.has_key?(configuration, &1)))

    if Enum.empty?(missing_fields) do
      changeset
    else
      add_error(
        changeset,
        :configuration,
        "missing required fields: #{Enum.join(missing_fields, ", ")}"
      )
    end
  end

  defp validate_s3_configuration(changeset) do
    configuration = get_field(changeset, :configuration) || %{}

    # S3 adapters need bucket, access_key_id, and secret_access_key
    required_fields = ["bucket", "access_key_id", "secret_access_key"]
    missing_fields = Enum.filter(required_fields, &(!Map.has_key?(configuration, &1)))

    if Enum.empty?(missing_fields) do
      changeset
    else
      add_error(
        changeset,
        :configuration,
        "missing required fields: #{Enum.join(missing_fields, ", ")}"
      )
    end
  end
end
