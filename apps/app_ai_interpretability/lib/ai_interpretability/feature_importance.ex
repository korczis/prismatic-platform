defmodule AppAiInterpretability.FeatureImportance do
  @moduledoc """
  Feature importance ranking and aggregation.

  Provides ranking of features by their importance to model decisions,
  supporting multiple ranking methods and cross-explanation aggregation.

  ## Ranking Methods

    - `:absolute` - Rank by absolute contribution value (default)
    - `:relative` - Rank by proportion of total contribution
    - `:permutation` - Rank by permutation importance (approximated)

  ## Usage

      contributions = %{"age" => 0.3, "income" => -0.5, "score" => 0.2}
      {:ok, ranked} = AppAiInterpretability.FeatureImportance.rank(contributions)
      # => {:ok, [%{feature: "income", importance: 0.5, rank: 1}, ...]}

  """

  @doc """
  Ranks features by their importance.

  Takes a contributions map (feature_name => numeric value) and returns
  a sorted list of feature importance entries.

  ## Options

    - `:method` - Ranking method (`:absolute` | `:relative` | `:permutation`, default: `:absolute`)

  ## Examples

      iex> {:ok, ranked} = AppAiInterpretability.FeatureImportance.rank(%{"a" => 0.5, "b" => -0.3})
      iex> hd(ranked).feature
      "a"

  """
  @spec rank(map(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def rank(contributions, opts \\ [])

  def rank(contributions, opts) when is_map(contributions) do
    method = Keyword.get(opts, :method, :absolute)

    ranked =
      case method do
        :absolute -> rank_absolute(contributions)
        :relative -> rank_relative(contributions)
        :permutation -> rank_permutation(contributions)
        _ -> rank_absolute(contributions)
      end

    {:ok, ranked}
  end

  def rank(_, _opts), do: {:error, :invalid_contributions}

  @doc """
  Returns the top K most important features from a ranked list.

  ## Examples

      ranked = [%{feature: "a", importance: 0.5, rank: 1}, %{feature: "b", importance: 0.3, rank: 2}]
      AppAiInterpretability.FeatureImportance.top_k(ranked, 1)
      # => [%{feature: "a", importance: 0.5, rank: 1}]

  """
  @spec top_k([map()], non_neg_integer(), keyword()) :: [map()]
  def top_k(ranked, k, _opts \\ []) when is_list(ranked) and is_integer(k) and k >= 0 do
    Enum.take(ranked, k)
  end

  @doc """
  Aggregates feature importance across multiple contribution maps.

  Computes mean importance per feature across multiple explanations,
  providing a stable importance ranking from multiple assessments.

  ## Options

    - `:method` - Aggregation method (`:mean`, default: `:mean`)

  ## Examples

      explanations = [
        %{"a" => 0.5, "b" => 0.3},
        %{"a" => 0.4, "b" => 0.6}
      ]
      {:ok, aggregated} = AppAiInterpretability.FeatureImportance.aggregate(explanations)

  """
  @spec aggregate([map()], keyword()) :: {:ok, map()} | {:error, term()}
  def aggregate(explanations, opts \\ [])

  def aggregate(explanations, _opts) when is_list(explanations) and length(explanations) > 0 do
    # Collect all feature names
    all_features =
      Enum.flat_map(explanations, &Map.keys/1)
      |> Enum.uniq()

    count = length(explanations)

    aggregated =
      Enum.reduce(all_features, %{}, fn feature, acc ->
        values =
          Enum.map(explanations, fn exp ->
            abs(Map.get(exp, feature, 0.0) + 0.0)
          end)

        mean = Enum.sum(values) / count
        Map.put(acc, feature, Float.round(mean, 6))
      end)

    {:ok, aggregated}
  end

  def aggregate([], _opts), do: {:error, :empty_explanations}
  def aggregate(_, _opts), do: {:error, :invalid_explanations}

  # Private ranking implementations

  @spec rank_absolute(map()) :: [map()]
  defp rank_absolute(contributions) do
    contributions
    |> Enum.map(fn {name, value} -> {name, abs(value + 0.0)} end)
    |> Enum.sort_by(fn {_name, imp} -> imp end, :desc)
    |> Enum.with_index(1)
    |> Enum.map(fn {{name, imp}, idx} ->
      %{feature: name, importance: Float.round(imp, 6), rank: idx}
    end)
  end

  @spec rank_relative(map()) :: [map()]
  defp rank_relative(contributions) do
    total = Enum.reduce(contributions, 0.0, fn {_k, v}, acc -> acc + abs(v + 0.0) end)

    contributions
    |> Enum.map(fn {name, value} ->
      relative = if total > 0.0, do: abs(value + 0.0) / total, else: 0.0
      {name, relative}
    end)
    |> Enum.sort_by(fn {_name, imp} -> imp end, :desc)
    |> Enum.with_index(1)
    |> Enum.map(fn {{name, imp}, idx} ->
      %{feature: name, importance: Float.round(imp, 6), rank: idx}
    end)
  end

  @spec rank_permutation(map()) :: [map()]
  defp rank_permutation(contributions) do
    # Approximate permutation importance using contribution squared
    contributions
    |> Enum.map(fn {name, value} -> {name, (value + 0.0) * (value + 0.0)} end)
    |> Enum.sort_by(fn {_name, imp} -> imp end, :desc)
    |> Enum.with_index(1)
    |> Enum.map(fn {{name, imp}, idx} ->
      %{feature: name, importance: Float.round(imp, 6), rank: idx}
    end)
  end
end
