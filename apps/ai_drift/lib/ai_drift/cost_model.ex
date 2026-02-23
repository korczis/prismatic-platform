defmodule AiDrift.CostModel do
  @moduledoc """
  Bayes-optimal decision threshold derivation from cost model.

  Derives detection thresholds mathematically from false positive and
  false negative costs. No hardcoded magic constants.

  ## Bayes Decision Rule

  The optimal classification threshold minimizes expected cost:

      threshold* = cost_fp / (cost_fp + cost_fn)

  Where:
  - `cost_fp` — cost of a false positive (false alarm)
  - `cost_fn` — cost of a false negative (missed drift)

  ## Properties

  - When `cost_fp == cost_fn`, threshold = 0.5 (balanced)
  - When `cost_fp >> cost_fn`, threshold → 1.0 (conservative, fewer alarms)
  - When `cost_fn >> cost_fp`, threshold → 0.0 (aggressive, catch everything)
  - Threshold is always in (0, 1) for positive costs
  """

  @doc """
  Compute the Bayes-optimal detection threshold.

  ## Parameters

  - `cost_fp` — Cost of false positive (must be positive)
  - `cost_fn` — Cost of false negative (must be positive)

  ## Returns

  `{:ok, threshold}` where threshold in (0, 1), or `{:error, reason}`.

  ## Examples

      iex> AiDrift.CostModel.optimal_threshold(10.0, 100.0)
      {:ok, 0.09090909090909091}

      iex> AiDrift.CostModel.optimal_threshold(50.0, 50.0)
      {:ok, 0.5}

  """
  @spec optimal_threshold(number(), number()) :: {:ok, float()} | {:error, String.t()}
  def optimal_threshold(cost_fp, cost_fn)
      when is_number(cost_fp) and is_number(cost_fn) and cost_fp > 0 and cost_fn > 0 do
    {:ok, cost_fp / (cost_fp + cost_fn)}
  end

  def optimal_threshold(cost_fp, cost_fn)
      when is_number(cost_fp) and is_number(cost_fn) do
    {:error, "both cost_fp and cost_fn must be positive, got: #{cost_fp}, #{cost_fn}"}
  end

  def optimal_threshold(_cost_fp, _cost_fn) do
    {:error, "cost_fp and cost_fn must be numbers"}
  end

  @doc """
  Compute expected cost for a given decision under the cost model.

  ## Parameters

  - `detected` — Whether drift was flagged (boolean)
  - `actual_drift` — Whether drift actually occurred (boolean)
  - `cost_fp` — False positive cost
  - `cost_fn` — False negative cost

  ## Returns

  `{:ok, cost}` — the cost incurred by this decision.
  """
  @spec decision_cost(boolean(), boolean(), number(), number()) ::
          {:ok, float()} | {:error, String.t()}
  def decision_cost(detected, actual_drift, cost_fp, cost_fn)
      when is_boolean(detected) and is_boolean(actual_drift) and
             is_number(cost_fp) and is_number(cost_fn) and cost_fp > 0 and cost_fn > 0 do
    cost =
      case {detected, actual_drift} do
        {true, false} -> cost_fp / 1
        {false, true} -> cost_fn / 1
        _ -> 0.0
      end

    {:ok, cost}
  end

  def decision_cost(_detected, _actual_drift, _cost_fp, _cost_fn) do
    {:error, "invalid arguments: need booleans and positive numbers"}
  end

  @doc """
  Compute the expected cost over a batch of decisions.

  ## Parameters

  - `decisions` — List of `{detected, actual_drift}` tuples
  - `cost_fp` — False positive cost
  - `cost_fn` — False negative cost

  ## Returns

  `{:ok, %{total_cost: float, avg_cost: float, fp_count: non_neg_integer, fn_count: non_neg_integer}}`
  """
  @spec batch_cost([{boolean(), boolean()}], number(), number()) ::
          {:ok, map()} | {:error, String.t()}
  def batch_cost([], _cost_fp, _cost_fn), do: {:error, "decisions list must not be empty"}

  def batch_cost(decisions, cost_fp, cost_fn)
      when is_list(decisions) and is_number(cost_fp) and is_number(cost_fn) and
             cost_fp > 0 and cost_fn > 0 do
    {total, fp_count, fn_count} =
      Enum.reduce(decisions, {0.0, 0, 0}, &accumulate_cost(&1, &2, cost_fp, cost_fn))

    {:ok,
     %{
       total_cost: total,
       avg_cost: total / length(decisions),
       fp_count: fp_count,
       fn_count: fn_count
     }}
  end

  def batch_cost(_decisions, _cost_fp, _cost_fn) do
    {:error, "invalid arguments"}
  end

  @spec accumulate_cost({boolean(), boolean()}, {float(), integer(), integer()}, number(), number()) ::
          {float(), integer(), integer()}
  defp accumulate_cost({detected, actual}, {sum, fps, fns}, cost_fp, cost_fn) do
    {:ok, c} = decision_cost(detected, actual, cost_fp, cost_fn)
    new_fps = if detected and not actual, do: fps + 1, else: fps
    new_fns = if not detected and actual, do: fns + 1, else: fns
    {sum + c, new_fps, new_fns}
  end
end
