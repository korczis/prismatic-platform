defmodule PrismaticAlgorithms.Aggregation do
  @moduledoc """
  Multi-criteria aggregation algorithms for decision support.

  Provides methods for aggregating multiple criteria into unified decisions,
  including Pareto optimization, veto rules, and non-linear aggregation.

  ## Mathematical Foundation

  Multi-criteria decision making (MCDM) involves aggregating multiple
  potentially conflicting objectives. This module provides:

  - **Pareto Filtering**: Identify non-dominated solutions
  - **Veto Aggregation**: Apply absolute thresholds with rejection rules
  - **Weighted Aggregation**: Combine criteria with importance weights
  - **Ordered Weighted Averaging (OWA)**: Position-based aggregation

  ## Design Principles

  - Mathematically correct implementations
  - Handles edge cases (empty inputs, ties, boundary conditions)
  - Supports both minimization and maximization objectives
  - Pure functions with deterministic behavior
  """

  alias PrismaticAlgorithms.Core.Validate

  @typedoc "Pareto filter result"
  @type pareto_result :: %{
          pareto_optimal: [non_neg_integer()],
          dominated: [non_neg_integer()],
          dominance_counts: %{non_neg_integer() => non_neg_integer()}
        }

  @typedoc "Veto aggregation result"
  @type veto_result :: %{
          aggregated_score: number(),
          vetoed: boolean(),
          veto_reasons: [String.t()],
          criteria_status: %{atom() => :passed | :vetoed}
        }

  @doc """
  Filter Pareto-optimal (non-dominated) solutions from a set of alternatives.

  A solution is Pareto-optimal if no other solution is better in all criteria.
  This implements correct Pareto dominance checking for multi-objective optimization.

  ## Parameters

  - `criteria` - Matrix of criteria values [n_alternatives, n_criteria]
    Each row is an alternative, each column is a criterion
  - `minimize` - List of criteria indices to minimize (default: minimize all)
    Criteria not in this list are maximized

  ## Returns

  `{:ok, pareto_result()}` containing:
  - `:pareto_optimal` - Indices of non-dominated solutions
  - `:dominated` - Indices of dominated solutions
  - `:dominance_counts` - Number of solutions dominated by each alternative

  ## Examples

      # 4 alternatives, 2 criteria (cost, quality)
      # Want to minimize cost, maximize quality
      criteria = Nx.tensor([
        [100, 80],   # Alternative 0
        [150, 90],   # Alternative 1
        [120, 85],   # Alternative 2
        [180, 95]    # Alternative 3
      ])

      {:ok, result} = PrismaticAlgorithms.Aggregation.pareto_filter(criteria, [0])
      # Pareto optimal: [0, 2, 3] - not dominated by any other

  ## Mathematical Details

  Solution A dominates solution B if:
  - A is at least as good as B in all criteria
  - A is strictly better than B in at least one criterion

  For minimization criteria, "better" means lower value.
  For maximization criteria, "better" means higher value.

  ## Complexity

  - Time: O(n^2 * m) where n = alternatives, m = criteria
  - Space: O(n)

  """
  @spec pareto_filter(Nx.t(), [non_neg_integer()]) ::
          {:ok, pareto_result()} | {:error, String.t()}
  def pareto_filter(criteria, minimize \\ []) do
    with {:ok, criteria} <- Validate.tensor(criteria),
         {:ok, criteria} <- Validate.tensor_rank(criteria, 2),
         {:ok, criteria} <- Validate.tensor_finite(criteria) do
      n_alternatives = Nx.axis_size(criteria, 0)
      n_criteria = Nx.axis_size(criteria, 1)

      # Validate minimize indices
      if Enum.any?(minimize, fn idx -> idx < 0 or idx >= n_criteria end) do
        {:error, "minimize indices must be valid criterion indices"}
      else
        try do
          result = compute_pareto_optimal(criteria, minimize, n_alternatives, n_criteria)
          {:ok, result}
        rescue
          e -> {:error, "Pareto filtering failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Apply veto rules to aggregate multiple criteria.

  Computes an aggregated score while enforcing absolute thresholds.
  If any criterion falls below its veto threshold, the solution is rejected.

  ## Parameters

  - `criteria` - Map or keyword list of criterion values `%{criterion_name => value}`
  - `thresholds` - Map of veto thresholds `%{criterion_name => threshold}`

  ## Options

  - `:weights` - Importance weights for aggregation (default: equal weights)
  - `:aggregation` - Aggregation method (:weighted_mean, :min, :max, default: :weighted_mean)
  - `:veto_mode` - How to handle vetoes (:strict, :soft, default: :strict)
    - `:strict` - Any veto rejects the solution
    - `:soft` - Vetoes reduce score but don't reject

  ## Returns

  `{:ok, veto_result()}` containing:
  - `:aggregated_score` - Combined score (0 if vetoed in strict mode)
  - `:vetoed` - Whether solution was vetoed
  - `:veto_reasons` - List of criteria that triggered vetoes
  - `:criteria_status` - Pass/veto status of each criterion

  ## Examples

      criteria = %{quality: 0.8, cost: 0.7, reliability: 0.3}
      thresholds = %{quality: 0.5, reliability: 0.5}

      {:ok, result} = PrismaticAlgorithms.Aggregation.veto_aggregate(criteria, thresholds)
      # %{
      #   aggregated_score: 0.0,
      #   vetoed: true,
      #   veto_reasons: ["reliability (0.3) below threshold (0.5)"],
      #   criteria_status: %{quality: :passed, cost: :passed, reliability: :vetoed}
      # }

  """
  @spec veto_aggregate(map() | keyword(), map(), keyword()) ::
          {:ok, veto_result()} | {:error, String.t()}
  def veto_aggregate(criteria, thresholds, opts \\ [])

  def veto_aggregate(criteria, thresholds, opts) when is_list(criteria) do
    veto_aggregate(Map.new(criteria), thresholds, opts)
  end

  def veto_aggregate(criteria, thresholds, opts) when is_map(criteria) and is_map(thresholds) do
    # Validate all values are numbers
    criteria_valid =
      Enum.all?(criteria, fn {_k, v} -> is_number(v) end)

    thresholds_valid =
      Enum.all?(thresholds, fn {_k, v} -> is_number(v) end)

    cond do
      not criteria_valid ->
        {:error, "All criteria values must be numbers"}

      not thresholds_valid ->
        {:error, "All threshold values must be numbers"}

      true ->
        try do
          result = compute_veto_aggregation(criteria, thresholds, opts)
          {:ok, result}
        rescue
          e -> {:error, "Veto aggregation failed: #{Exception.message(e)}"}
        end
    end
  end

  def veto_aggregate(_criteria, _thresholds, _opts) do
    {:error, "criteria and thresholds must be maps"}
  end

  @doc """
  Compute weighted aggregation of criteria.

  Combines multiple criteria using importance weights without veto rules.

  ## Parameters

  - `criteria` - Map of criterion values
  - `weights` - Map of criterion weights (must sum to 1 or will be normalized)

  ## Options

  - `:normalize_weights` - Whether to normalize weights to sum to 1 (default: true)

  ## Returns

  `{:ok, aggregated_score}` in range determined by input values

  ## Examples

      criteria = %{accuracy: 0.9, speed: 0.7, cost: 0.6}
      weights = %{accuracy: 0.5, speed: 0.3, cost: 0.2}

      {:ok, score} = PrismaticAlgorithms.Aggregation.weighted_aggregate(criteria, weights)
      # score = 0.9*0.5 + 0.7*0.3 + 0.6*0.2 = 0.78

  """
  @spec weighted_aggregate(map(), map(), keyword()) ::
          {:ok, number()} | {:error, String.t()}
  def weighted_aggregate(criteria, weights, opts \\ [])
      when is_map(criteria) and is_map(weights) do
    with :ok <- validate_weight_coverage(criteria, weights),
         :ok <- validate_criteria_values(criteria),
         :ok <- validate_weight_values(weights) do
      perform_weighted_aggregate(criteria, weights, opts)
    end
  end

  defp validate_weight_coverage(criteria, weights) do
    criteria_keys = Map.keys(criteria) |> MapSet.new()
    weight_keys = Map.keys(weights) |> MapSet.new()
    missing_weights = MapSet.difference(criteria_keys, weight_keys)

    if MapSet.size(missing_weights) == 0 do
      :ok
    else
      {:error, "Missing weights for criteria: #{inspect(MapSet.to_list(missing_weights))}"}
    end
  end

  defp validate_criteria_values(criteria) do
    if Enum.all?(criteria, fn {_k, v} -> is_number(v) end) do
      :ok
    else
      {:error, "All criteria values must be numbers"}
    end
  end

  defp validate_weight_values(weights) do
    if Enum.all?(weights, fn {_k, v} -> is_number(v) and v >= 0 end) do
      :ok
    else
      {:error, "All weights must be non-negative numbers"}
    end
  end

  defp perform_weighted_aggregate(criteria, weights, opts) do
    normalize = Keyword.get(opts, :normalize_weights, true)

    try do
      normalized_weights = maybe_normalize_weights(weights, normalize)

      score =
        criteria
        |> Enum.map(fn {key, value} ->
          weight = Map.get(normalized_weights, key, 0.0)
          value * weight
        end)
        |> Enum.sum()

      {:ok, score}
    rescue
      e -> {:error, "Weighted aggregation failed: #{Exception.message(e)}"}
    end
  end

  defp maybe_normalize_weights(weights, false), do: weights

  defp maybe_normalize_weights(weights, true) do
    total = weights |> Map.values() |> Enum.sum()

    if total > 0 do
      Map.new(weights, fn {k, v} -> {k, v / total} end)
    else
      weights
    end
  end

  @doc """
  Ordered Weighted Averaging (OWA) aggregation.

  OWA sorts criteria values and applies position-based weights,
  enabling aggregation that considers the distribution of values.

  ## Parameters

  - `values` - List or tensor of criteria values
  - `weights` - OWA weights (applied to sorted values)

  ## Options

  - `:order` - Sort order (:ascending or :descending, default: :descending)

  ## Returns

  `{:ok, owa_score}`

  ## Examples

      # Values sorted descending: [0.9, 0.7, 0.6, 0.4]
      # With weights emphasizing best values
      values = [0.6, 0.9, 0.4, 0.7]
      weights = [0.4, 0.3, 0.2, 0.1]  # More weight to better values

      {:ok, score} = PrismaticAlgorithms.Aggregation.owa_aggregate(values, weights)
      # score = 0.9*0.4 + 0.7*0.3 + 0.6*0.2 + 0.4*0.1 = 0.73

  ## Mathematical Details

  OWA is defined as:

      OWA(x) = sum(w_i * x_(i))

  where x_(i) is the i-th largest value in x, and w_i is the i-th weight.

  Special cases:
  - w = [1, 0, ..., 0]: Maximum operator
  - w = [0, ..., 0, 1]: Minimum operator
  - w = [1/n, ..., 1/n]: Arithmetic mean

  """
  @spec owa_aggregate([number()] | Nx.t(), [number()], keyword()) ::
          {:ok, number()} | {:error, String.t()}
  def owa_aggregate(values, weights, opts \\ [])

  def owa_aggregate(values, weights, opts) when is_list(values) and is_list(weights) do
    if length(values) != length(weights) do
      {:error, "Number of values must equal number of weights"}
    else
      if not Enum.all?(values, &is_number/1) or not Enum.all?(weights, &is_number/1) do
        {:error, "All values and weights must be numbers"}
      else
        order = Keyword.get(opts, :order, :descending)

        try do
          # Sort values
          sorted_values =
            case order do
              :descending -> Enum.sort(values, :desc)
              :ascending -> Enum.sort(values, :asc)
            end

          # Normalize weights
          weight_sum = Enum.sum(weights)

          normalized_weights =
            if weight_sum > 0 do
              Enum.map(weights, &(&1 / weight_sum))
            else
              weights
            end

          # Compute OWA
          score =
            Enum.zip(sorted_values, normalized_weights)
            |> Enum.map(fn {v, w} -> v * w end)
            |> Enum.sum()

          {:ok, score}
        rescue
          e -> {:error, "OWA aggregation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  def owa_aggregate(values, weights, opts) when is_struct(values, Nx.Tensor) do
    owa_aggregate(Nx.to_list(values), weights, opts)
  end

  @doc """
  Compute Choquet integral for non-linear aggregation.

  The Choquet integral is a generalization of weighted average that
  accounts for interactions between criteria.

  ## Parameters

  - `values` - Map of criterion values
  - `capacities` - Fuzzy measure capacities for all subsets

  ## Returns

  `{:ok, choquet_integral}`

  ## Examples

      values = %{a: 0.8, b: 0.6, c: 0.4}
      capacities = %{
        [] => 0.0,
        [:a] => 0.3,
        [:b] => 0.3,
        [:c] => 0.2,
        [:a, :b] => 0.7,
        [:a, :c] => 0.5,
        [:b, :c] => 0.6,
        [:a, :b, :c] => 1.0
      }

      {:ok, score} = PrismaticAlgorithms.Aggregation.choquet_integral(values, capacities)

  """
  @spec choquet_integral(map(), map()) :: {:ok, number()} | {:error, String.t()}
  def choquet_integral(values, capacities) when is_map(values) and is_map(capacities) do
    all_numbers = Enum.all?(values, fn {_k, v} -> is_number(v) end)

    if all_numbers do
      compute_choquet_integral(values, capacities)
    else
      {:error, "All values must be numbers"}
    end
  end

  defp compute_choquet_integral(values, capacities) do
    # Sort criteria by value (ascending)
    sorted_criteria =
      values
      |> Enum.sort_by(fn {_k, v} -> v end, :asc)

    # Compute Choquet integral
    {integral, _} =
      sorted_criteria
      |> Enum.with_index()
      |> Enum.reduce({0.0, 0.0}, fn {{_key, value}, idx}, {acc, prev_value} ->
        capacity = get_remaining_capacity(sorted_criteria, idx, capacities)
        contribution = (value - prev_value) * capacity
        {acc + contribution, value}
      end)

    {:ok, integral}
  rescue
    e -> {:error, "Choquet integral computation failed: #{Exception.message(e)}"}
  end

  defp get_remaining_capacity(sorted_criteria, idx, capacities) do
    remaining_keys =
      sorted_criteria
      |> Enum.drop(idx)
      |> Enum.map(fn {k, _v} -> k end)
      |> Enum.sort()

    Map.get(capacities, remaining_keys, 0.0)
  end

  @doc """
  Compute ideal and nadir points for a criteria matrix.

  The ideal point has the best value for each criterion.
  The nadir point has the worst value for each criterion.

  ## Parameters

  - `criteria` - Matrix of criteria values [n_alternatives, n_criteria]
  - `minimize` - List of criteria indices to minimize

  ## Returns

  `{:ok, %{ideal: Nx.t(), nadir: Nx.t()}}`

  """
  @spec ideal_nadir_points(Nx.t(), [non_neg_integer()]) ::
          {:ok, %{ideal: Nx.t(), nadir: Nx.t()}} | {:error, String.t()}
  def ideal_nadir_points(criteria, minimize \\ []) do
    with {:ok, criteria} <- Validate.tensor(criteria),
         {:ok, criteria} <- Validate.tensor_rank(criteria, 2),
         {:ok, criteria} <- Validate.tensor_finite(criteria) do
      n_criteria = Nx.axis_size(criteria, 1)

      if Enum.any?(minimize, fn idx -> idx < 0 or idx >= n_criteria end) do
        {:error, "minimize indices must be valid criterion indices"}
      else
        try do
          {ideal, nadir} = compute_ideal_nadir(criteria, minimize, n_criteria)
          {:ok, %{ideal: ideal, nadir: nadir}}
        rescue
          e -> {:error, "Ideal/nadir computation failed: #{Exception.message(e)}"}
        end
      end
    end
  end

  @doc """
  Compute TOPSIS (Technique for Order of Preference by Similarity to Ideal Solution).

  Ranks alternatives based on their distance to ideal and nadir points.

  ## Parameters

  - `criteria` - Matrix of criteria values [n_alternatives, n_criteria]
  - `weights` - List of criterion weights
  - `minimize` - List of criteria indices to minimize

  ## Returns

  `{:ok, %{rankings: [indices], scores: Nx.t()}}`

  """
  @spec topsis(Nx.t(), [number()], [non_neg_integer()]) ::
          {:ok, %{rankings: [non_neg_integer()], scores: Nx.t()}} | {:error, String.t()}
  def topsis(criteria, weights, minimize \\ []) do
    with {:ok, criteria} <- Validate.tensor(criteria),
         {:ok, criteria} <- Validate.tensor_rank(criteria, 2),
         {:ok, criteria} <- Validate.tensor_finite(criteria) do
      n_criteria = Nx.axis_size(criteria, 1)

      cond do
        length(weights) != n_criteria ->
          {:error, "Number of weights must equal number of criteria"}

        not Enum.all?(weights, &(is_number(&1) and &1 >= 0)) ->
          {:error, "All weights must be non-negative numbers"}

        Enum.any?(minimize, fn idx -> idx < 0 or idx >= n_criteria end) ->
          {:error, "minimize indices must be valid criterion indices"}

        true ->
          try do
            result = compute_topsis(criteria, weights, minimize, n_criteria)
            {:ok, result}
          rescue
            e -> {:error, "TOPSIS computation failed: #{Exception.message(e)}"}
          end
      end
    end
  end

  # Private implementation functions

  defp compute_pareto_optimal(criteria, minimize, n_alternatives, n_criteria) do
    criteria_list = extract_criteria_list(criteria, n_alternatives, n_criteria)
    minimize_set = MapSet.new(minimize)

    {pareto_optimal, dominated, dominance_counts} =
      Enum.reduce(0..(n_alternatives - 1), {[], [], %{}}, fn i, {pareto, dom, counts} ->
        alt_i = Enum.at(criteria_list, i)
        process_alternative(i, alt_i, criteria_list, minimize_set, n_alternatives, pareto, dom, counts)
      end)

    %{
      pareto_optimal: Enum.reverse(pareto_optimal),
      dominated: Enum.reverse(dominated),
      dominance_counts: dominance_counts
    }
  end

  defp extract_criteria_list(criteria, n_alternatives, n_criteria) do
    0..(n_alternatives - 1)
    |> Enum.map(fn i ->
      row = Nx.slice(criteria, [i, 0], [1, n_criteria])
      Nx.to_list(Nx.squeeze(row))
    end)
  end

  defp process_alternative(i, alt_i, criteria_list, minimize_set, n_alternatives, pareto, dom, counts) do
    is_dominated = check_is_dominated(i, alt_i, criteria_list, minimize_set, n_alternatives)
    dominated_by_i = count_dominated(i, alt_i, criteria_list, minimize_set, n_alternatives)
    counts = Map.put(counts, i, dominated_by_i)

    if is_dominated do
      {pareto, [i | dom], counts}
    else
      {[i | pareto], dom, counts}
    end
  end

  defp check_is_dominated(i, alt_i, criteria_list, minimize_set, n_alternatives) do
    Enum.any?(0..(n_alternatives - 1), fn j ->
      j != i and dominates?(Enum.at(criteria_list, j), alt_i, minimize_set)
    end)
  end

  defp count_dominated(i, alt_i, criteria_list, minimize_set, n_alternatives) do
    Enum.count(0..(n_alternatives - 1), fn j ->
      j != i and dominates?(alt_i, Enum.at(criteria_list, j), minimize_set)
    end)
  end

  defp dominates?(a, b, minimize_set) do
    # A dominates B if:
    # - A is at least as good as B in all criteria
    # - A is strictly better in at least one criterion

    comparisons =
      a
      |> Enum.with_index()
      |> Enum.map(fn {val_a, idx} ->
        val_b = Enum.at(b, idx)
        compare_values(val_a, val_b, MapSet.member?(minimize_set, idx))
      end)

    # A dominates B if never worse and at least once better
    never_worse = Enum.all?(comparisons, fn c -> c in [:better, :equal] end)
    at_least_once_better = Enum.any?(comparisons, fn c -> c == :better end)

    never_worse and at_least_once_better
  end

  defp compare_values(val_a, val_b, true = _minimize) do
    # Minimize: lower is better
    cond do
      val_a < val_b -> :better
      val_a == val_b -> :equal
      true -> :worse
    end
  end

  defp compare_values(val_a, val_b, false = _maximize) do
    # Maximize: higher is better
    cond do
      val_a > val_b -> :better
      val_a == val_b -> :equal
      true -> :worse
    end
  end

  defp compute_veto_aggregation(criteria, thresholds, opts) do
    weights = Keyword.get(opts, :weights, nil)
    aggregation = Keyword.get(opts, :aggregation, :weighted_mean)
    veto_mode = Keyword.get(opts, :veto_mode, :strict)

    # Check each criterion against its threshold
    {criteria_status, veto_reasons} =
      Enum.reduce(thresholds, {%{}, []}, fn {criterion, threshold}, {status, reasons} ->
        check_threshold(criteria, criterion, threshold, status, reasons)
      end)

    # Add remaining criteria as passed
    criteria_status =
      Enum.reduce(criteria, criteria_status, fn {criterion, _value}, status ->
        Map.put_new(status, criterion, :passed)
      end)

    vetoed = veto_reasons != []

    # Compute aggregated score
    aggregated_score =
      if vetoed and veto_mode == :strict do
        0.0
      else
        compute_aggregated_score(criteria, weights, aggregation)
      end

    %{
      aggregated_score: aggregated_score,
      vetoed: vetoed,
      veto_reasons: Enum.reverse(veto_reasons),
      criteria_status: criteria_status
    }
  end

  defp check_threshold(criteria, criterion, threshold, status, reasons) do
    case Map.get(criteria, criterion) do
      nil ->
        {Map.put(status, criterion, :passed), reasons}

      value when value < threshold ->
        reason = "#{criterion} (#{value}) below threshold (#{threshold})"
        {Map.put(status, criterion, :vetoed), [reason | reasons]}

      _value ->
        {Map.put(status, criterion, :passed), reasons}
    end
  end

  defp compute_aggregated_score(criteria, weights, :weighted_mean) do
    compute_weighted_mean(criteria, weights)
  end

  defp compute_aggregated_score(criteria, _weights, :min) do
    criteria |> Map.values() |> Enum.min()
  end

  defp compute_aggregated_score(criteria, _weights, :max) do
    criteria |> Map.values() |> Enum.max()
  end

  defp compute_weighted_mean(criteria, nil) do
    values = Map.values(criteria)
    Enum.sum(values) / length(values)
  end

  defp compute_weighted_mean(criteria, weights) do
    weight_sum = weights |> Map.values() |> Enum.sum()

    criteria
    |> Enum.map(fn {k, v} ->
      w = Map.get(weights, k, 1.0)
      v * w / weight_sum
    end)
    |> Enum.sum()
  end

  defp compute_ideal_nadir(criteria, minimize, n_criteria) do
    ideal =
      Enum.map(0..(n_criteria - 1), fn j ->
        column = Nx.slice(criteria, [0, j], [Nx.axis_size(criteria, 0), 1])

        if j in minimize do
          Nx.reduce_min(column) |> Nx.to_number()
        else
          Nx.reduce_max(column) |> Nx.to_number()
        end
      end)

    nadir =
      Enum.map(0..(n_criteria - 1), fn j ->
        column = Nx.slice(criteria, [0, j], [Nx.axis_size(criteria, 0), 1])

        if j in minimize do
          Nx.reduce_max(column) |> Nx.to_number()
        else
          Nx.reduce_min(column) |> Nx.to_number()
        end
      end)

    {Nx.tensor(ideal), Nx.tensor(nadir)}
  end

  defp compute_topsis(criteria, weights, minimize, n_criteria) do
    n_alternatives = Nx.axis_size(criteria, 0)

    # Normalize weights
    weight_sum = Enum.sum(weights)
    norm_weights = Enum.map(weights, &(&1 / weight_sum))

    # Normalize criteria matrix (vector normalization)
    normalized = normalize_topsis_criteria(criteria, n_alternatives, n_criteria, norm_weights)

    # Compute ideal and anti-ideal
    {ideal, anti_ideal} = compute_ideal_anti_ideal(normalized, minimize, n_criteria)

    # Compute distances and scores
    scores = compute_topsis_scores(normalized, ideal, anti_ideal)

    # Rank alternatives (higher score = better)
    rankings = rank_by_scores(scores)

    %{rankings: rankings, scores: Nx.tensor(scores)}
  end

  defp normalize_topsis_criteria(criteria, n_alternatives, n_criteria, norm_weights) do
    Enum.map(0..(n_criteria - 1), fn j ->
      normalize_column(criteria, n_alternatives, j, Enum.at(norm_weights, j))
    end)
    |> Enum.zip()
    |> Enum.map(&Tuple.to_list/1)
  end

  defp normalize_column(criteria, n_alternatives, j, weight) do
    column = Nx.slice(criteria, [0, j], [n_alternatives, 1]) |> Nx.squeeze()
    column_list = Nx.to_list(column)
    sum_sq = Enum.reduce(column_list, 0.0, fn v, acc -> acc + v * v end)
    norm = :math.sqrt(sum_sq)

    if norm > 1.0e-10 do
      Enum.map(column_list, &(&1 / norm * weight))
    else
      Enum.map(column_list, fn _ -> 0.0 end)
    end
  end

  defp compute_ideal_anti_ideal(normalized, minimize, n_criteria) do
    {ideal, anti_ideal} =
      Enum.reduce(0..(n_criteria - 1), {[], []}, fn j, {ideal_acc, anti_acc} ->
        column_vals = Enum.map(normalized, &Enum.at(&1, j))
        compute_ideal_pair(j, column_vals, minimize, ideal_acc, anti_acc)
      end)

    {Enum.reverse(ideal), Enum.reverse(anti_ideal)}
  end

  defp compute_ideal_pair(j, column_vals, minimize, ideal_acc, anti_acc) do
    if j in minimize do
      {[Enum.min(column_vals) | ideal_acc], [Enum.max(column_vals) | anti_acc]}
    else
      {[Enum.max(column_vals) | ideal_acc], [Enum.min(column_vals) | anti_acc]}
    end
  end

  defp compute_topsis_scores(normalized, ideal, anti_ideal) do
    Enum.map(normalized, fn alt ->
      dist_ideal = euclidean_distance(alt, ideal)
      dist_anti = euclidean_distance(alt, anti_ideal)
      compute_topsis_score(dist_ideal, dist_anti)
    end)
  end

  defp euclidean_distance(a, b) do
    Enum.zip(a, b)
    |> Enum.map(fn {x, y} -> (x - y) * (x - y) end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  defp compute_topsis_score(dist_ideal, dist_anti) do
    total = dist_ideal + dist_anti

    if total > 1.0e-10 do
      dist_anti / total
    else
      0.5
    end
  end

  defp rank_by_scores(scores) do
    scores
    |> Enum.with_index()
    |> Enum.sort_by(fn {score, _idx} -> -score end)
    |> Enum.map(fn {_score, idx} -> idx end)
  end
end
