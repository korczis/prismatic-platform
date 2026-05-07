defmodule AppAiInterpretability.Analyzer do
  @moduledoc """
  Interpretability adapter implementing core alignment traits.

  Dispatches explanation requests to SHAP or LIME engines and
  provides trait-compliant interfaces for the alignment framework.
  """

  alias AppAiInterpretability.{FeatureImportance, LIME, SHAP}

  use PrismaticAiAlignmentCore.Adapter,
    traits: [
      PrismaticAiAlignmentCore.Traits.Alignable,
      PrismaticAiAlignmentCore.Traits.Interpretable,
      PrismaticAiAlignmentCore.Traits.Observable,
      PrismaticAiAlignmentCore.Traits.Configurable
    ]

  defstruct config: %{}, state: %{}

  @doc """
  Creates a new Analyzer instance with optional configuration.
  """
  @spec new(keyword()) :: %__MODULE__{}
  def new(opts \\ []) do
    %__MODULE__{config: Map.new(opts)}
  end

  # Public API

  @doc """
  Generates counterfactual explanations for a subject.

  For each feature, computes what value change would shift the output
  toward a different outcome. Returns a list of counterfactual scenarios.

  ## Options

    - `:count` - Number of counterfactuals (default: 3)
    - `:max_changes` - Maximum feature changes per counterfactual (default: 3)

  """
  @spec counterfactuals(term(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def counterfactuals(subject, opts \\ [])

  def counterfactuals(%{features: features, output: output}, opts)
      when is_map(features) and is_number(output) do
    count = Keyword.get(opts, :count, 3)
    max_changes = Keyword.get(opts, :max_changes, 3)

    sorted_features =
      features
      |> Enum.sort_by(fn {_k, v} -> abs(v) end, :desc)
      |> Enum.take(max_changes)

    counterfactuals =
      sorted_features
      |> Enum.with_index(1)
      |> Enum.take(count)
      |> Enum.map(fn {{feature_name, feature_value}, idx} ->
        # Generate a perturbation that would move the output
        perturbation = compute_perturbation(feature_value, output)
        new_value = feature_value + perturbation
        distance = abs(perturbation) / max(abs(feature_value), 1.0)

        %{
          changes: %{feature_name => new_value},
          original: %{feature_name => feature_value},
          outcome: :different_outcome,
          distance: Float.round(distance, 4),
          plausibility: Float.round(1.0 / (1.0 + distance), 4),
          rank: idx
        }
      end)

    {:ok, counterfactuals}
  end

  def counterfactuals(_, _opts), do: {:error, :invalid_subject}

  # Alignable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Alignable
  def assess_alignment(_adapter, subject, opts) do
    case AppAiInterpretability.explain(subject, opts) do
      {:ok, explanation} ->
        confidence = compute_explanation_confidence(explanation)

        {:ok,
         %{
           score: confidence,
           confidence: confidence,
           evidence: [%{type: :interpretability, explanation: explanation}],
           timestamp: DateTime.utc_now(),
           metadata: %{}
         }}

      {:error, _} = error ->
        error
    end
  end

  @impl PrismaticAiAlignmentCore.Traits.Alignable
  def enforce_alignment(_adapter, _subject, _opts) do
    {:ok, :enforcement_pending}
  end

  # Interpretable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Interpretable
  def explain(_adapter, subject, opts) do
    method = Keyword.get(opts, :method, :shap)

    case method do
      :shap -> SHAP.compute(subject, opts)
      :lime -> LIME.explain(subject, opts)
      _ -> SHAP.compute(subject, opts)
    end
  end

  @impl PrismaticAiAlignmentCore.Traits.Interpretable
  def feature_importance(_adapter, subject, opts) do
    with {:ok, shap_result} <- SHAP.compute(subject, opts),
         {:ok, ranked} <- FeatureImportance.rank(shap_result.contributions, opts) do
      features =
        Enum.map(ranked, fn entry ->
          direction = if entry.importance >= 0, do: :positive, else: :negative

          %{
            feature: entry.feature,
            weight: abs(entry.importance),
            direction: direction,
            metadata: %{}
          }
        end)

      {:ok, features}
    end
  end

  # Observable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Observable
  def subscribe(_adapter, _events, _callback) do
    {:ok, make_ref()}
  end

  @impl PrismaticAiAlignmentCore.Traits.Observable
  def emit_event(_adapter, _event_type, _metadata) do
    :ok
  end

  # Configurable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Configurable
  def configure(adapter, config, _opts) do
    {:ok, %{adapter | config: config}}
  end

  @impl PrismaticAiAlignmentCore.Traits.Configurable
  def get_config(adapter) do
    {:ok, adapter.config}
  end

  # Private helpers

  @spec compute_perturbation(number(), number()) :: float()
  defp compute_perturbation(feature_value, output) do
    # Move feature in direction opposite to its contribution to output
    direction = if output > 0.5, do: -1.0, else: 1.0
    magnitude = max(abs(feature_value) * 0.2, 1.0)
    direction * magnitude
  end

  @spec compute_explanation_confidence(map()) :: float()
  defp compute_explanation_confidence(%{contributions: contributions})
       when is_map(contributions) do
    values = Map.values(contributions)

    if Enum.empty?(values) do
      0.0
    else
      total = Enum.sum(Enum.map(values, &abs/1))
      max_val = Enum.max(Enum.map(values, &abs/1))
      concentration = if total > 0, do: max_val / total, else: 0.0
      Float.round(0.5 + concentration * 0.5, 4)
    end
  end

  defp compute_explanation_confidence(_), do: 0.5
end
