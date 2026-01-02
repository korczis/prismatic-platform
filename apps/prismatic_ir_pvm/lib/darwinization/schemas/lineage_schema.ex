defmodule Darwinization.Schemas.LineageSchema do
  @moduledoc """
  Ecto schema for persistent lineage storage.

  Represents a Darwin Engine lineage in PostgreSQL, enabling durable storage
  of lineage definitions with full query capabilities.

  ## Table Structure

      lineages
      - id (uuid, primary key)
      - lineage_id (string, unique identifier)
      - name (string)
      - version (string, semver format)
      - origin (string, nullable - parent lineage_id or "root")
      - task_type (string)
      - ir_case_ref (jsonb or string)
      - pvm_strategy (jsonb or string)
      - status (string: active, experimental, deprecated)
      - metadata (jsonb)
      - created_at (utc_datetime_usec)
      - updated_at (utc_datetime_usec)

  ## Indexes

  - Unique index on lineage_id
  - Index on task_type for task-based queries
  - Index on status for status filtering
  - Composite index on (task_type, status) for selection queries

  ## Examples

      # Create lineage record
      changeset = LineageSchema.changeset(%LineageSchema{}, %{
        lineage_id: "lin_abc123",
        name: "email-investigation-v1",
        version: "1.0.0",
        task_type: "email_investigation",
        status: "active"
      })

      # Convert to/from domain struct
      lineage_struct = LineageSchema.to_domain(lineage_record)
      lineage_record = LineageSchema.from_domain(lineage_struct)
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Darwinization.Lineage

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime_usec]

  @valid_statuses ~w(active experimental deprecated)

  schema "darwin_lineages" do
    field :lineage_id, :string
    field :name, :string
    field :version, :string
    field :origin, :string
    field :task_type, :string
    field :ir_case_ref, :map
    field :pvm_strategy, :map
    field :status, :string, default: "experimental"
    field :metadata, :map, default: %{}

    timestamps(inserted_at: :created_at)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          lineage_id: String.t(),
          name: String.t(),
          version: String.t(),
          origin: String.t() | nil,
          task_type: String.t(),
          ir_case_ref: map() | nil,
          pvm_strategy: map() | nil,
          status: String.t(),
          metadata: map(),
          created_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @doc """
  Creates a changeset for lineage insert/update.

  ## Required Fields

  - `lineage_id` - Unique identifier (e.g., "lin_abc123")
  - `name` - Human-readable name
  - `version` - Semantic version (e.g., "1.0.0")
  - `task_type` - Task type key (e.g., "email_investigation")
  - `status` - Lifecycle status

  ## Optional Fields

  - `origin` - Parent lineage ID or "root"
  - `ir_case_ref` - IR case definition (JSON map)
  - `pvm_strategy` - PVM execution parameters
  - `metadata` - Additional metadata

  ## Validations

  - Lineage ID must be unique
  - Version must match semver format
  - Task type must match allowed format
  - Status must be one of: active, experimental, deprecated
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> Darwinization.Schemas.LineageSchema.changeset(arg_1, %{})
    result

    iex> Darwinization.Schemas.LineageSchema.changeset(arg_2, %{})
    result

    iex> Darwinization.Schemas.LineageSchema.changeset(arg_3, %{})
    result
  """
  def changeset(lineage, attrs) do
    lineage
    |> cast(attrs, [
      :lineage_id,
      :name,
      :version,
      :origin,
      :task_type,
      :ir_case_ref,
      :pvm_strategy,
      :status,
      :metadata
    ])
    |> validate_required([:lineage_id, :name, :version, :task_type, :status])
    |> validate_length(:lineage_id, min: 1, max: 100)
    |> validate_length(:name, min: 1, max: 255)
    |> validate_format(:version, ~r/^[0-9]+\.[0-9]+\.[0-9]+$/, message: "must be semver format")
    |> validate_format(:task_type, ~r/^[a-z_]+$/, message: "must be lowercase with underscores")
    |> validate_inclusion(:status, @valid_statuses)
    |> unique_constraint(:lineage_id)
  end

  @doc """
  Converts Ecto schema to domain Lineage struct.

  ## Examples

      lineage = LineageSchema.to_domain(record)
      # => %Darwinization.Lineage{...}
  """
  @spec to_domain(t()) :: Lineage.t()
  @doc """
  Converts to domain.

    iex> Darwinization.Schemas.LineageSchema.to_domain(match_1)
    converted_value

    iex> Darwinization.Schemas.LineageSchema.to_domain(match_2)
    converted_value

    iex> Darwinization.Schemas.LineageSchema.to_domain(match_3)
    converted_value
  """
  def to_domain(%__MODULE__{} = record) do
    %Lineage{
      id: record.lineage_id,
      name: record.name,
      version: record.version,
      origin: record.origin || "root",
      task_type: record.task_type,
      ir_case_ref: record.ir_case_ref,
      pvm_strategy: normalize_pvm_strategy(record.pvm_strategy),
      status: String.to_existing_atom(record.status),
      created_at: record.created_at,
      updated_at: record.updated_at,
      metadata: record.metadata
    }
  end

  @doc """
  Converts domain Lineage struct to schema attributes.

  ## Examples

      attrs = LineageSchema.from_domain(lineage_struct)
      changeset = LineageSchema.changeset(%LineageSchema{}, attrs)
  """
  @spec from_domain(Lineage.t()) :: map()
  @doc """
  Creates from domain.

    iex> Darwinization.Schemas.LineageSchema.from_domain(match_1)
    created_value

    iex> Darwinization.Schemas.LineageSchema.from_domain(match_2)
    created_value

    iex> Darwinization.Schemas.LineageSchema.from_domain(match_3)
    created_value
  """
  def from_domain(%Lineage{} = lineage) do
    %{
      lineage_id: lineage.id,
      name: lineage.name,
      version: lineage.version,
      origin: lineage.origin,
      task_type: lineage.task_type,
      ir_case_ref: lineage.ir_case_ref,
      pvm_strategy: serialize_pvm_strategy(lineage.pvm_strategy),
      status: to_string(lineage.status),
      metadata: lineage.metadata || %{},
      created_at: lineage.created_at,
      updated_at: lineage.updated_at
    }
  end

  @doc """
  Returns list of valid status values.
  """
  @spec valid_statuses() :: [String.t()]
  def valid_statuses, do: @valid_statuses

  # ============================================================================
  # Private Helpers
  # ============================================================================

  @spec normalize_pvm_strategy(map() | nil) :: atom() | map() | nil
  defp normalize_pvm_strategy(nil), do: nil

  defp normalize_pvm_strategy(%{"type" => "atom", "value" => value}) when is_binary(value) do
    String.to_existing_atom(value)
  rescue
    ArgumentError ->
      # Instead of creating new atom, return as string in map format
      # This preserves the original value without memory leak risk
      %{"type" => "string", "value" => value}
  end

  defp normalize_pvm_strategy(strategy) when is_map(strategy), do: strategy

  @spec serialize_pvm_strategy(atom() | map() | nil) :: map() | nil
  defp serialize_pvm_strategy(nil), do: nil

  defp serialize_pvm_strategy(strategy) when is_atom(strategy) do
    %{"type" => "atom", "value" => to_string(strategy)}
  end

  defp serialize_pvm_strategy(strategy) when is_map(strategy), do: strategy
end
