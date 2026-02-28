defmodule PrismaticWeb.Schemas.LlmPromptAnalytics do
  @moduledoc """
  Schema for LLM Prompt Daily Analytics Aggregation.

  Stores pre-aggregated daily statistics for each prompt template:
  - Usage metrics (total uses, success rate)
  - Performance metrics (average tokens, response time)
  - Cost tracking (total cost per day)
  - Quality metrics (average rating, total ratings)

  This enables efficient historical analysis and trending without
  scanning the entire llm_prompt_usage table. Analytics are typically
  computed via a background job (Oban) that runs daily.

  One record per prompt per day (unique index on prompt_id + date).
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmPrompts

  @type t :: %__MODULE__{
          id: String.t(),
          prompt_id: String.t(),
          date: Date.t(),
          total_uses: integer(),
          successful_uses: integer(),
          failed_uses: integer(),
          avg_tokens: Decimal.t() | nil,
          avg_response_time_ms: integer() | nil,
          total_cost: Decimal.t(),
          avg_rating: Decimal.t() | nil,
          total_ratings: integer(),
          prompt: LlmPrompts.t() | nil,
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :prompt]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_prompt_analytics" do
    # Foreign key
    belongs_to(:prompt, LlmPrompts)

    # Date for this analytics record
    field(:date, :date)

    # Usage metrics
    field(:total_uses, :integer, default: 0)
    field(:successful_uses, :integer, default: 0)
    field(:failed_uses, :integer, default: 0)

    # Performance metrics
    field(:avg_tokens, :decimal)
    field(:avg_response_time_ms, :integer)
    field(:total_cost, :decimal)

    # Quality metrics
    field(:avg_rating, :decimal)
    field(:total_ratings, :integer, default: 0)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for prompt analytics.

  Required fields: prompt_id, date
  Optional fields: total_uses, successful_uses, failed_uses, avg_tokens,
                   avg_response_time_ms, total_cost, avg_rating, total_ratings
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(analytics, attrs) do
    analytics
    |> cast(attrs, [
      :prompt_id,
      :date,
      :total_uses,
      :successful_uses,
      :failed_uses,
      :avg_tokens,
      :avg_response_time_ms,
      :total_cost,
      :avg_rating,
      :total_ratings
    ])
    |> validate_required([:prompt_id, :date])
    |> validate_number(:total_uses, greater_than_or_equal_to: 0)
    |> validate_number(:successful_uses, greater_than_or_equal_to: 0)
    |> validate_number(:failed_uses, greater_than_or_equal_to: 0)
    |> validate_number(:avg_tokens, greater_than_or_equal_to: 0)
    |> validate_number(:avg_response_time_ms, greater_than_or_equal_to: 0)
    |> validate_number(:total_cost, greater_than_or_equal_to: 0)
    |> validate_number(:avg_rating, greater_than_or_equal_to: 0, less_than_or_equal_to: 5)
    |> validate_number(:total_ratings, greater_than_or_equal_to: 0)
    |> validate_usage_consistency()
    |> validate_rating_consistency()
    |> unique_constraint([:prompt_id, :date],
      name: :llm_prompt_analytics_prompt_id_date_index
    )
    |> foreign_key_constraint(:prompt_id)
  end

  @doc """
  Creates a changeset for incrementing usage counters.

  Used when updating analytics incrementally rather than recalculating.
  """
  @spec increment_changeset(t(), map()) :: Ecto.Changeset.t()
  def increment_changeset(analytics, attrs) do
    analytics
    |> cast(attrs, [
      :total_uses,
      :successful_uses,
      :failed_uses,
      :total_cost,
      :total_ratings
    ])
    |> validate_number(:total_uses, greater_than_or_equal_to: 0)
    |> validate_number(:successful_uses, greater_than_or_equal_to: 0)
    |> validate_number(:failed_uses, greater_than_or_equal_to: 0)
    |> validate_number(:total_cost, greater_than_or_equal_to: 0)
    |> validate_number(:total_ratings, greater_than_or_equal_to: 0)
  end

  # Validate that total_uses == successful_uses + failed_uses
  defp validate_usage_consistency(changeset) do
    total = get_field(changeset, :total_uses)
    successful = get_field(changeset, :successful_uses)
    failed = get_field(changeset, :failed_uses)

    if total && successful && failed && total != successful + failed do
      add_error(
        changeset,
        :total_uses,
        "must equal successful_uses + failed_uses"
      )
    else
      changeset
    end
  end

  # Validate that if avg_rating is set, total_ratings should be > 0
  defp validate_rating_consistency(changeset) do
    avg_rating = get_field(changeset, :avg_rating)
    total_ratings = get_field(changeset, :total_ratings)

    case {avg_rating, total_ratings} do
      {nil, _} ->
        changeset

      {_rating, 0} ->
        add_error(changeset, :total_ratings, "must be > 0 when avg_rating is set")

      {_rating, nil} ->
        add_error(changeset, :total_ratings, "must be set when avg_rating is set")

      _ ->
        changeset
    end
  end
end
