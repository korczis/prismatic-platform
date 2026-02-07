defmodule AppAiInterpretability.DecisionPaths do
  @moduledoc """
  Decision path tracing and visualization.

  Traces the evaluation path through features that led to a model
  decision, identifying critical features and providing structured
  summaries of the decision process.

  ## Usage

      shap_result = %{contributions: %{"age" => 0.3, "income" => -0.5}, baseline: 0.0}
      {:ok, path} = AppAiInterpretability.DecisionPaths.trace(shap_result)

  """

  @typedoc "A node in the decision path representing a single feature's contribution."
  @type path_node :: %{
          feature: String.t(),
          value: float(),
          contribution: float(),
          direction: :positive | :negative
        }

  @doc """
  Traces the decision path from SHAP contributions.

  Takes a SHAP result map with `:contributions` and optionally `:baseline`,
  and returns an ordered list of path nodes sorted by contribution magnitude.

  ## Options

    - `:threshold` - Minimum absolute contribution to include (default: 0.0)

  ## Examples

      shap = %{contributions: %{"a" => 0.3, "b" => -0.5}, baseline: 0.0}
      {:ok, path} = AppAiInterpretability.DecisionPaths.trace(shap)
      # => {:ok, [%{feature: "b", value: -0.5, contribution: 0.5, direction: :negative}, ...]}

  """
  @spec trace(map(), keyword()) :: {:ok, [path_node()]} | {:error, term()}
  def trace(shap_result, opts \\ [])

  def trace(%{contributions: contributions}, opts) when is_map(contributions) do
    threshold = Keyword.get(opts, :threshold, 0.0)

    nodes =
      contributions
      |> Enum.map(fn {feature, value} ->
        float_value = value + 0.0
        abs_contribution = abs(float_value)
        direction = if float_value >= 0, do: :positive, else: :negative

        %{
          feature: feature,
          value: Float.round(float_value, 6),
          contribution: Float.round(abs_contribution, 6),
          direction: direction
        }
      end)
      |> Enum.filter(fn node -> node.contribution >= threshold end)
      |> Enum.sort_by(fn node -> node.contribution end, :desc)

    {:ok, nodes}
  end

  def trace(_, _opts), do: {:error, :invalid_shap_result}

  @doc """
  Identifies the most critical features from a decision path.

  Returns path nodes sorted by absolute contribution, optionally
  filtered by a minimum threshold.

  ## Options

    - `:threshold` - Minimum absolute contribution (default: 0.0)
    - `:top_k` - Return only top K features

  ## Examples

      path = [
        %{feature: "a", value: 0.3, contribution: 0.3, direction: :positive},
        %{feature: "b", value: -0.5, contribution: 0.5, direction: :negative}
      ]
      AppAiInterpretability.DecisionPaths.critical_features(path)
      # => [%{feature: "b", ...}, %{feature: "a", ...}]

  """
  @spec critical_features([path_node()], keyword()) :: [path_node()]
  def critical_features(path_nodes, opts \\ []) when is_list(path_nodes) do
    threshold = Keyword.get(opts, :threshold, 0.0)
    top_k = Keyword.get(opts, :top_k)

    filtered =
      path_nodes
      |> Enum.filter(fn node -> node.contribution >= threshold end)
      |> Enum.sort_by(fn node -> node.contribution end, :desc)

    if top_k do
      Enum.take(filtered, top_k)
    else
      filtered
    end
  end

  @doc """
  Summarizes a decision path into aggregate statistics.

  Returns a map with total features, counts of positive and negative
  influences, and the top contributing feature.

  ## Examples

      path = [
        %{feature: "a", value: 0.3, contribution: 0.3, direction: :positive},
        %{feature: "b", value: -0.5, contribution: 0.5, direction: :negative}
      ]
      AppAiInterpretability.DecisionPaths.summarize(path)
      # => %{total_features: 2, positive_influences: 1, negative_influences: 1, top_feature: "b"}

  """
  @spec summarize([path_node()]) :: map()
  def summarize(path_nodes) when is_list(path_nodes) do
    positive_count = Enum.count(path_nodes, fn n -> n.direction == :positive end)
    negative_count = Enum.count(path_nodes, fn n -> n.direction == :negative end)

    top_feature =
      case Enum.sort_by(path_nodes, fn n -> n.contribution end, :desc) do
        [top | _] -> top.feature
        [] -> nil
      end

    %{
      total_features: length(path_nodes),
      positive_influences: positive_count,
      negative_influences: negative_count,
      top_feature: top_feature
    }
  end
end
