defmodule Darwinization.Schemas.FitnessSampleSchema do
  @moduledoc """
  Ecto schema for persistent fitness sample storage.

  Stores individual execution outcomes for lineages in PostgreSQL,
  enabling detailed analysis and historical fitness tracking.

  ## Table Structure

      darwin_fitness_samples
      - id (uuid, primary key)
      - lineage_id (string, references darwin_lineages.lineage_id)
      - task_type (string)
      - success (boolean)
      - latency_ms (float)
      - cost_units (integer)
      - ir_lint_errors (integer)
      - ir_lint_warnings (integer)
      - session_id (string)
      - recorded_at (utc_datetime_usec)
      - metadata (jsonb)
      - created_at (utc_datetime_usec)

  ## Indexes

  - Index on lineage_id for per-lineage queries
  - Index on (lineage_id, recorded_at) for time-range queries
  - Index on session_id for session-based queries
  - Index on task_type for task-based analysis

  ## Retention Policy

  Samples older than the configured retention period (default: 90 days)
  may be archived or purged to manage storage.

  ## Examples

      # Create sample record
      changeset = FitnessSampleSchema.changeset(%FitnessSampleSchema{}, %{
        lineage_id: "lin_abc123",
        task_type: "email_investigation",
        success: true,
        latency_ms: 1250.5,
        cost_units: 850
      })

      # Convert from domain struct
      attrs = FitnessSampleSchema.from_domain(sample_struct)
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Darwinization.FitnessSample

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime_usec]

  schema "darwin_fitness_samples" do
    field :lineage_id, :string
    field :task_type, :string
    field :success, :boolean, default: false
    field :latency_ms, :float
    field :cost_units, :integer
    field :ir_lint_errors, :integer, default: 0
    field :ir_lint_warnings, :integer, default: 0
    field :session_id, :string
    field :recorded_at, :utc_datetime_usec
    field :metadata, :map, default: %{}

    timestamps(inserted_at: :created_at, updated_at: false)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          lineage_id: String.t(),
          task_type: String.t(),
          success: boolean(),
          latency_ms: float() | nil,
          cost_units: non_neg_integer() | nil,
          ir_lint_errors: non_neg_integer(),
          ir_lint_warnings: non_neg_integer(),
          session_id: String.t() | nil,
          recorded_at: DateTime.t() | nil,
          metadata: map(),
          created_at: DateTime.t() | nil
        }

  @doc """
  Creates a changeset for fitness sample insert.

  Samples are append-only; once created they cannot be modified.

  ## Required Fields

  - `lineage_id` - Associated lineage identifier
  - `task_type` - Type of task executed
  - `success` - Whether execution succeeded
  - `recorded_at` - When the execution completed

  ## Optional Fields

  - `latency_ms` - Execution duration
  - `cost_units` - Resource consumption
  - `ir_lint_errors` - IR linting errors (default: 0)
  - `ir_lint_warnings` - IR linting warnings (default: 0)
  - `session_id` - Session identifier
  - `metadata` - Additional context

  ## Validations

  - Required fields must be present
  - Numeric fields must be >= 0
  - Task type must match allowed format
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> Darwinization.Schemas.FitnessSampleSchema.changeset(arg_1, %{})
    result

    iex> Darwinization.Schemas.FitnessSampleSchema.changeset(arg_2, %{})
    result

    iex> Darwinization.Schemas.FitnessSampleSchema.changeset(arg_3, %{})
    result
  """
  def changeset(sample, attrs) do
    sample
    |> cast(attrs, [
      :lineage_id,
      :task_type,
      :success,
      :latency_ms,
      :cost_units,
      :ir_lint_errors,
      :ir_lint_warnings,
      :session_id,
      :recorded_at,
      :metadata
    ])
    |> validate_required([:lineage_id, :task_type, :success, :recorded_at])
    |> validate_format(:task_type, ~r/^[a-z_]+$/, message: "must be lowercase with underscores")
    |> validate_number(:latency_ms, greater_than: 0.0)
    |> validate_number(:cost_units, greater_than_or_equal_to: 0)
    |> validate_number(:ir_lint_errors, greater_than_or_equal_to: 0)
    |> validate_number(:ir_lint_warnings, greater_than_or_equal_to: 0)
    |> put_recorded_at()
  end

  @doc """
  Converts Ecto schema to domain FitnessSample struct.

  ## Examples

      sample = FitnessSampleSchema.to_domain(record)
      # => %Darwinization.FitnessSample{...}
  """
  @spec to_domain(t()) :: FitnessSample.t()
  @doc """
  Converts to domain.

    iex> Darwinization.Schemas.FitnessSampleSchema.to_domain(match_1)
    converted_value

    iex> Darwinization.Schemas.FitnessSampleSchema.to_domain(match_2)
    converted_value

    iex> Darwinization.Schemas.FitnessSampleSchema.to_domain(match_3)
    converted_value
  """
  def to_domain(%__MODULE__{} = record) do
    %FitnessSample{
      lineage_id: record.lineage_id,
      task_type: record.task_type,
      success?: record.success,
      timestamp: record.recorded_at,
      latency_ms: record.latency_ms,
      cost_units: record.cost_units,
      ir_lint_errors: record.ir_lint_errors,
      ir_lint_warnings: record.ir_lint_warnings,
      session_id: record.session_id,
      metadata: record.metadata
    }
  end

  @doc """
  Converts domain FitnessSample struct to schema attributes.

  ## Examples

      attrs = FitnessSampleSchema.from_domain(sample_struct)
      changeset = FitnessSampleSchema.changeset(%FitnessSampleSchema{}, attrs)
  """
  @spec from_domain(FitnessSample.t()) :: map()
  @doc """
  Creates from domain.

    iex> Darwinization.Schemas.FitnessSampleSchema.from_domain(match_1)
    created_value

    iex> Darwinization.Schemas.FitnessSampleSchema.from_domain(match_2)
    created_value

    iex> Darwinization.Schemas.FitnessSampleSchema.from_domain(match_3)
    created_value
  """
  def from_domain(%FitnessSample{} = sample) do
    %{
      lineage_id: sample.lineage_id,
      task_type: sample.task_type,
      success: sample.success?,
      latency_ms: sample.latency_ms,
      cost_units: sample.cost_units,
      ir_lint_errors: sample.ir_lint_errors,
      ir_lint_warnings: sample.ir_lint_warnings,
      session_id: sample.session_id,
      recorded_at: sample.timestamp,
      metadata: sample.metadata || %{}
    }
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  @spec put_recorded_at(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp put_recorded_at(changeset) do
    case get_field(changeset, :recorded_at) do
      nil -> put_change(changeset, :recorded_at, DateTime.utc_now())
      _existing -> changeset
    end
  end
end
