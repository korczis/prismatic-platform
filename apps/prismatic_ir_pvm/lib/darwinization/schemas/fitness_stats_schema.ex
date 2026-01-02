defmodule Darwinization.Schemas.FitnessStatsSchema do
  @moduledoc """
  Ecto schema for persistent fitness statistics storage.

  Stores aggregated fitness metrics for lineages in PostgreSQL,
  enabling durable storage and complex queries over fitness data.

  ## Table Structure

      darwin_fitness_stats
      - id (uuid, primary key)
      - lineage_id (string, references darwin_lineages.lineage_id)
      - success_count (integer)
      - failure_count (integer)
      - average_latency_ms (float)
      - p95_latency_ms (float)
      - min_latency_ms (float)
      - max_latency_ms (float)
      - average_cost_units (float)
      - total_cost_units (float)
      - ir_lint_error_count (integer)
      - ir_lint_warning_count (integer)
      - epistemic_quality_score (float)
      - fitness_score (float)
      - sample_count (integer)
      - metadata (jsonb)
      - created_at (utc_datetime_usec)
      - updated_at (utc_datetime_usec)

  ## Indexes

  - Unique index on lineage_id
  - Index on fitness_score for ranking
  - Index on sample_count for reliability filtering
  - Composite index on (fitness_score, sample_count)

  ## Examples

      # Create fitness stats record
      changeset = FitnessStatsSchema.changeset(%FitnessStatsSchema{}, %{
        lineage_id: "lin_abc123",
        success_count: 95,
        failure_count: 5,
        fitness_score: 0.87
      })

      # Convert to/from domain struct
      stats_struct = FitnessStatsSchema.to_domain(record)
      attrs = FitnessStatsSchema.from_domain(stats_struct)
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Darwinization.FitnessStats

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime_usec]

  schema "darwin_fitness_stats" do
    field :lineage_id, :string

    # Success/failure tracking
    field :success_count, :integer, default: 0
    field :failure_count, :integer, default: 0

    # Performance metrics
    field :average_latency_ms, :float, default: 0.0
    field :p95_latency_ms, :float, default: 0.0
    field :min_latency_ms, :float
    field :max_latency_ms, :float

    # Cost metrics
    field :average_cost_units, :float, default: 0.0
    field :total_cost_units, :float, default: 0.0

    # Quality metrics
    field :ir_lint_error_count, :integer, default: 0
    field :ir_lint_warning_count, :integer, default: 0
    field :epistemic_quality_score, :float, default: 0.0

    # Derived metrics
    field :fitness_score, :float, default: 0.0
    field :sample_count, :integer, default: 0

    # Additional data
    field :metadata, :map, default: %{}

    timestamps(inserted_at: :created_at)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          lineage_id: String.t(),
          success_count: non_neg_integer(),
          failure_count: non_neg_integer(),
          average_latency_ms: float(),
          p95_latency_ms: float(),
          min_latency_ms: float() | nil,
          max_latency_ms: float() | nil,
          average_cost_units: float(),
          total_cost_units: float(),
          ir_lint_error_count: non_neg_integer(),
          ir_lint_warning_count: non_neg_integer(),
          epistemic_quality_score: float(),
          fitness_score: float(),
          sample_count: non_neg_integer(),
          metadata: map(),
          created_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @doc """
  Creates a changeset for fitness stats insert/update.

  ## Required Fields

  - `lineage_id` - Associated lineage identifier
  - `sample_count` - Number of samples recorded

  ## Optional Fields (with defaults)

  - All count and metric fields (default: 0 or 0.0)
  - `metadata` - Additional metadata (default: %{})

  ## Validations

  - Lineage ID must be unique
  - All numeric fields must be >= 0
  - Fitness score must be between 0.0 and 1.0
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> Darwinization.Schemas.FitnessStatsSchema.changeset(arg_1, %{})
    result

    iex> Darwinization.Schemas.FitnessStatsSchema.changeset(arg_2, %{})
    result

    iex> Darwinization.Schemas.FitnessStatsSchema.changeset(arg_3, %{})
    result
  """
  def changeset(stats, attrs) do
    stats
    |> cast(attrs, [
      :lineage_id,
      :success_count,
      :failure_count,
      :average_latency_ms,
      :p95_latency_ms,
      :min_latency_ms,
      :max_latency_ms,
      :average_cost_units,
      :total_cost_units,
      :ir_lint_error_count,
      :ir_lint_warning_count,
      :epistemic_quality_score,
      :fitness_score,
      :sample_count,
      :metadata
    ])
    |> validate_required([:lineage_id, :sample_count])
    |> validate_number(:success_count, greater_than_or_equal_to: 0)
    |> validate_number(:failure_count, greater_than_or_equal_to: 0)
    |> validate_number(:average_latency_ms, greater_than_or_equal_to: 0.0)
    |> validate_number(:p95_latency_ms, greater_than_or_equal_to: 0.0)
    |> validate_number(:average_cost_units, greater_than_or_equal_to: 0.0)
    |> validate_number(:total_cost_units, greater_than_or_equal_to: 0.0)
    |> validate_number(:ir_lint_error_count, greater_than_or_equal_to: 0)
    |> validate_number(:ir_lint_warning_count, greater_than_or_equal_to: 0)
    |> validate_number(:fitness_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:sample_count, greater_than_or_equal_to: 0)
    |> unique_constraint(:lineage_id)
  end

  @doc """
  Converts Ecto schema to domain FitnessStats struct.

  ## Examples

      stats = FitnessStatsSchema.to_domain(record)
      # => %Darwinization.FitnessStats{...}
  """
  @spec to_domain(t()) :: FitnessStats.t()
  @doc """
  Converts to domain.

    iex> Darwinization.Schemas.FitnessStatsSchema.to_domain(match_1)
    converted_value

    iex> Darwinization.Schemas.FitnessStatsSchema.to_domain(match_2)
    converted_value

    iex> Darwinization.Schemas.FitnessStatsSchema.to_domain(match_3)
    converted_value
  """
  def to_domain(%__MODULE__{} = record) do
    %FitnessStats{
      success_count: record.success_count,
      failure_count: record.failure_count,
      average_latency_ms: record.average_latency_ms,
      p95_latency_ms: record.p95_latency_ms,
      min_latency_ms: record.min_latency_ms,
      max_latency_ms: record.max_latency_ms,
      average_cost_units: record.average_cost_units,
      total_cost_units: record.total_cost_units,
      ir_lint_error_count: record.ir_lint_error_count,
      ir_lint_warning_count: record.ir_lint_warning_count,
      epistemic_quality_score: record.epistemic_quality_score,
      fitness_score: record.fitness_score,
      sample_count: record.sample_count,
      last_updated: record.updated_at,
      metadata: record.metadata
    }
  end

  @doc """
  Converts domain FitnessStats struct to schema attributes.

  ## Parameters

  - `stats` - FitnessStats domain struct
  - `lineage_id` - Associated lineage identifier

  ## Examples

      attrs = FitnessStatsSchema.from_domain(stats_struct, "lin_abc123")
      changeset = FitnessStatsSchema.changeset(%FitnessStatsSchema{}, attrs)
  """
  @spec from_domain(FitnessStats.t(), String.t()) :: map()
  @doc """
  Creates from domain given lineage id.

    iex> Darwinization.Schemas.FitnessStatsSchema.from_domain(match_1, "id_1")
    created_value

    iex> Darwinization.Schemas.FitnessStatsSchema.from_domain(match_2, "id_2")
    created_value

    iex> Darwinization.Schemas.FitnessStatsSchema.from_domain(match_3, "id_3")
    created_value
  """
  def from_domain(%FitnessStats{} = stats, lineage_id) when is_binary(lineage_id) do
    %{
      lineage_id: lineage_id,
      success_count: stats.success_count,
      failure_count: stats.failure_count,
      average_latency_ms: stats.average_latency_ms,
      p95_latency_ms: stats.p95_latency_ms,
      min_latency_ms: stats.min_latency_ms,
      max_latency_ms: stats.max_latency_ms,
      average_cost_units: stats.average_cost_units,
      total_cost_units: stats.total_cost_units,
      ir_lint_error_count: stats.ir_lint_error_count,
      ir_lint_warning_count: stats.ir_lint_warning_count,
      epistemic_quality_score: stats.epistemic_quality_score,
      fitness_score: stats.fitness_score,
      sample_count: stats.sample_count,
      metadata: stats.metadata || %{}
    }
  end

  @doc """
  Creates an empty stats record for a lineage.

  ## Examples

      empty_attrs = FitnessStatsSchema.empty_attrs("lin_abc123")
  """
  @spec empty_attrs(String.t()) :: map()
  @doc """
  Executes empty attrs.

    iex> Darwinization.Schemas.FitnessStatsSchema.empty_attrs("id_1")
    result

    iex> Darwinization.Schemas.FitnessStatsSchema.empty_attrs("id_2")
    result

    iex> Darwinization.Schemas.FitnessStatsSchema.empty_attrs("id_3")
    result
  """
  def empty_attrs(lineage_id) when is_binary(lineage_id) do
    from_domain(FitnessStats.empty(), lineage_id)
  end
end
