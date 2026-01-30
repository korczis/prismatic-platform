defmodule Sparkline.Analysis.DualComparison do
  @moduledoc """
  Schema for dual post comparison results with history tracking.

  Stores the results of comparing two posts via the DualComparisonEngine,
  including metadata for billing traceability and optimized history queries.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_winners ~w(post_a post_b tie inconclusive)
  @valid_confidence_levels ~w(low medium high)

  schema "dual_comparisons" do
    field :workspace_id, :binary_id
    field :analysis_a_id, :binary_id
    field :analysis_b_id, :binary_id

    # Associations
    belongs_to :analysis_a, Sparkline.Analysis.Analysis,
      foreign_key: :analysis_a_id,
      define_field: false

    belongs_to :analysis_b, Sparkline.Analysis.Analysis,
      foreign_key: :analysis_b_id,
      define_field: false

    # Core comparison results
    field :winner, :string
    field :confidence, :float
    field :confidence_level, :string
    field :primary_driver_metric, :string
    field :reason_short, :string

    # History-optimized data (avoid heavy JSON parsing)
    field :post_a_preview, :string
    field :post_b_preview, :string
    field :key_metrics, :map, default: %{}

    # Full comparison data (complete DualComparisonEngine output)
    field :comparison_data, :map, default: %{}

    # Metadata
    field :credits_consumed, :integer, default: 2
    field :request_id, :string

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for dual comparison creation.
  """
  def changeset(dual_comparison, attrs) do
    dual_comparison
    |> cast(attrs, [
      :workspace_id,
      :analysis_a_id,
      :analysis_b_id,
      :winner,
      :confidence,
      :confidence_level,
      :primary_driver_metric,
      :reason_short,
      :post_a_preview,
      :post_b_preview,
      :key_metrics,
      :comparison_data,
      :credits_consumed,
      :request_id
    ])
    |> validate_required([
      :workspace_id,
      :analysis_a_id,
      :analysis_b_id,
      :winner,
      :confidence,
      :confidence_level,
      :primary_driver_metric,
      :reason_short,
      :post_a_preview,
      :post_b_preview,
      :key_metrics,
      :comparison_data,
      :request_id
    ])
    |> validate_inclusion(:winner, @valid_winners)
    |> validate_inclusion(:confidence_level, @valid_confidence_levels)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:credits_consumed, greater_than: 0)
    |> validate_length(:reason_short, max: 280)
    |> validate_length(:post_a_preview, max: 120)
    |> validate_length(:post_b_preview, max: 120)
  end

  @doc """
  Builds a dual comparison from dual analysis result and metadata.
  """
  def from_dual_result(dual_result, workspace_id, analysis_a, analysis_b, request_id) do
    comparison = dual_result.comparison

    # Extract preview text from analyses
    post_a_preview = extract_content_preview(analysis_a, 120)
    post_b_preview = extract_content_preview(analysis_b, 120)

    # Build key metrics for history display
    key_metrics = %{
      viral_score_a: get_score(analysis_a, "viral_score"),
      viral_score_b: get_score(analysis_b, "viral_score"),
      engagement_rate_a: get_score(analysis_a, "engagement_rate"),
      engagement_rate_b: get_score(analysis_b, "engagement_rate"),
      winner_advantage: calculate_winner_advantage(comparison)
    }

    # Handle both string keys and atom keys for comparison data
    winner = Map.get(comparison, :winner) || Map.get(comparison, "winner")
    confidence = Map.get(comparison, :confidence) || Map.get(comparison, "confidence")

    confidence_level =
      Map.get(comparison, :confidence_level) || Map.get(comparison, "confidence_level")

    primary_driver_metric =
      Map.get(comparison, :primary_driver_metric) || Map.get(comparison, "primary_driver_metric")

    reason_short = Map.get(comparison, :reason_short) || Map.get(comparison, "reason_short")

    # Handle meta credits_consumed
    credits_consumed =
      get_in(dual_result, [:meta, :credits_consumed]) ||
        get_in(dual_result, ["meta", "credits_consumed"]) || 2

    %{
      workspace_id: workspace_id,
      analysis_a_id: analysis_a.id,
      analysis_b_id: analysis_b.id,
      winner: winner,
      confidence: confidence,
      confidence_level: confidence_level,
      primary_driver_metric: primary_driver_metric,
      reason_short: reason_short,
      post_a_preview: post_a_preview,
      post_b_preview: post_b_preview,
      key_metrics: key_metrics,
      comparison_data: comparison,
      credits_consumed: credits_consumed,
      request_id: request_id
    }
  end

  # Extract content preview (truncate to max_chars)
  defp extract_content_preview(analysis, max_chars) do
    content =
      get_in(analysis.result_data, ["input", "content"]) ||
        analysis.input_content ||
        "No content available"

    if String.length(content) > max_chars do
      String.slice(content, 0, max_chars - 3) <> "..."
    else
      content
    end
  end

  # Get score from analysis result_data
  defp get_score(analysis, metric_name) do
    get_in(analysis.result_data, ["metrics", metric_name]) || 0.0
  end

  # Calculate advantage percentage for winner
  defp calculate_winner_advantage(comparison) do
    winner = Map.get(comparison, :winner) || Map.get(comparison, "winner")
    metrics = Map.get(comparison, :metrics) || Map.get(comparison, "metrics") || %{}

    primary_driver =
      Map.get(comparison, :primary_driver_metric) || Map.get(comparison, "primary_driver_metric")

    case winner do
      "post_a" -> get_primary_advantage(metrics, primary_driver, :positive)
      "post_b" -> get_primary_advantage(metrics, primary_driver, :negative)
      _ -> 0.0
    end
  end

  defp get_primary_advantage(metrics, primary_driver, direction) do
    diff_key = "#{primary_driver}_diff_percent"
    # Try both string and atom keys using safe_to_atom helper
    advantage = Map.get(metrics, safe_to_atom(diff_key)) || Map.get(metrics, diff_key, 0.0)

    case direction do
      :positive -> max(0.0, advantage)
      :negative -> max(0.0, -advantage)
    end
  end

  # Safe atom conversion - tries existing atom first, falls back to string key
  defp safe_to_atom(key) when is_binary(key) do
    String.to_existing_atom(key)
  rescue
    ArgumentError -> key
  end
end
