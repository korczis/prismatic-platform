defmodule PVM.Scheduler.CostBudget do
  @moduledoc """
  Cost budget management for PVM instruction scheduling.

  PVM 3.0 Core Component - Phase 2.3

  ## Purpose

  Provides cost-aware scheduling capabilities:
  - Per-session cost budgets (financial + compute)
  - Per-instruction cost limits
  - Budget tracking and enforcement
  - Cost-based instruction ordering

  ## Budget Types

  - `:financial` - USD cost budget
  - `:compute` - CPU/memory cost budget
  - `:time` - Execution time budget (ms)
  - `:combined` - Weighted combination

  ## Example

      # Create a budget
      {:ok, budget} = CostBudget.new(%{
        financial_usd: 10.0,
        compute_units: 1000,
        time_limit_ms: 60_000
      })

      # Check if instruction fits budget
      {:ok, :within_budget} = CostBudget.check_instruction(budget, instruction, estimate)

      # Record cost after execution
      {:ok, updated_budget} = CostBudget.record_cost(budget, actual_cost)

  """

  require Logger

  alias PVM.CostModel.Estimate

  # ============================================================================
  # Types
  # ============================================================================

  @type budget_config :: %{
    optional(:financial_usd) => float(),
    optional(:compute_units) => non_neg_integer(),
    optional(:time_limit_ms) => non_neg_integer(),
    optional(:priority_weight) => float()
  }

  @type t :: %__MODULE__{
    financial_limit: float() | :unlimited,
    compute_limit: non_neg_integer() | :unlimited,
    time_limit_ms: non_neg_integer() | :unlimited,
    financial_spent: float(),
    compute_spent: non_neg_integer(),
    time_spent_ms: non_neg_integer(),
    instructions_executed: non_neg_integer(),
    priority_weight: float(),
    created_at: DateTime.t(),
    last_updated_at: DateTime.t()
  }

  defstruct [
    :financial_limit,
    :compute_limit,
    :time_limit_ms,
    :financial_spent,
    :compute_spent,
    :time_spent_ms,
    :instructions_executed,
    :priority_weight,
    :created_at,
    :last_updated_at
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Creates a new cost budget with specified limits.

  ## Options

  - `:financial_usd` - Maximum financial cost (default: unlimited)
  - `:compute_units` - Maximum compute units (default: unlimited)
  - `:time_limit_ms` - Maximum execution time in ms (default: unlimited)
  - `:priority_weight` - Weight for priority calculation (default: 1.0)

  ## Example

      {:ok, budget} = CostBudget.new(%{financial_usd: 5.0, time_limit_ms: 30_000})

  """
  @spec new(budget_config()) :: {:ok, t()} | {:error, term()}
  @doc """
  Executes new.

    iex> PVM.Scheduler.CostBudget.new(arg_1)
    result

    iex> PVM.Scheduler.CostBudget.new(arg_2)
    result

    iex> PVM.Scheduler.CostBudget.new(arg_3)
    result
  """
  def new(config \\ %{}) do
    with :ok <- validate_config(config) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      budget = %__MODULE__{
        financial_limit: Map.get(config, :financial_usd, :unlimited),
        compute_limit: Map.get(config, :compute_units, :unlimited),
        time_limit_ms: Map.get(config, :time_limit_ms, :unlimited),
        financial_spent: 0.0,
        compute_spent: 0,
        time_spent_ms: 0,
        instructions_executed: 0,
        priority_weight: Map.get(config, :priority_weight, 1.0),
        created_at: now,
        last_updated_at: now
      }

      {:ok, budget}
    end
  end

  @doc false
  @spec validate_config(budget_config()) :: :ok | {:error, term()}
  defp validate_config(config) when is_map(config) do
    with :ok <- validate_financial_limit(Map.get(config, :financial_usd, :unlimited)),
         :ok <- validate_compute_limit(Map.get(config, :compute_units, :unlimited)),
         :ok <- validate_time_limit(Map.get(config, :time_limit_ms, :unlimited)),
         :ok <- validate_priority_weight(Map.get(config, :priority_weight, 1.0)) do
      :ok
    end
  end

  defp validate_config(_invalid), do: {:error, :invalid_config_type}

  defp validate_financial_limit(:unlimited), do: :ok
  defp validate_financial_limit(limit) when is_number(limit) and limit >= 0, do: :ok
  defp validate_financial_limit(_invalid), do: {:error, {:invalid_financial_limit, "must be :unlimited or a non-negative number"}}

  defp validate_compute_limit(:unlimited), do: :ok
  defp validate_compute_limit(limit) when is_integer(limit) and limit >= 0, do: :ok
  defp validate_compute_limit(_invalid), do: {:error, {:invalid_compute_limit, "must be :unlimited or a non-negative integer"}}

  defp validate_time_limit(:unlimited), do: :ok
  defp validate_time_limit(limit) when is_integer(limit) and limit >= 0, do: :ok
  defp validate_time_limit(_invalid), do: {:error, {:invalid_time_limit, "must be :unlimited or a non-negative integer"}}

  defp validate_priority_weight(weight) when is_number(weight) and weight > 0, do: :ok
  defp validate_priority_weight(_invalid), do: {:error, {:invalid_priority_weight, "must be a positive number"}}

  @doc """
  Checks if an instruction's estimated cost fits within the budget.

  ## Returns

  - `{:ok, :within_budget}` - Instruction fits within remaining budget
  - `{:ok, :approaching_limit}` - Instruction fits but will use > 80% of remaining budget
  - `{:error, :exceeds_financial_budget}` - Would exceed financial limit
  - `{:error, :exceeds_compute_budget}` - Would exceed compute limit
  - `{:error, :exceeds_time_budget}` - Would exceed time limit

  """
  @spec check_instruction(t(), Estimate.t()) ::
    {:ok, :within_budget | :approaching_limit}
    | {:error, :exceeds_financial_budget | :exceeds_compute_budget | :exceeds_time_budget}
  def check_instruction(%__MODULE__{} = budget, %Estimate{} = estimate) do
    with :ok <- check_financial(budget, estimate),
         :ok <- check_compute(budget, estimate),
         :ok <- check_time(budget, estimate) do
      # Check if approaching limits (> 80% used)
      if approaching_limits?(budget, estimate) do
        {:ok, :approaching_limit}
      else
        {:ok, :within_budget}
      end
    end
  end

  @doc """
  Records actual cost after instruction execution.

  Updates the budget with the actual costs incurred.
  """
  @spec record_cost(t(), map()) :: {:ok, t()}
  @doc """
  Executes record cost.

    iex> PVM.Scheduler.CostBudget.record_cost(match_1, arg_1)
    result

    iex> PVM.Scheduler.CostBudget.record_cost(match_2, arg_2)
    result

    iex> PVM.Scheduler.CostBudget.record_cost(match_3, arg_3)
    result
  """
  def record_cost(%__MODULE__{} = budget, actual_cost) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated = %{budget |
      financial_spent: budget.financial_spent + Map.get(actual_cost, :financial_usd, 0.0),
      compute_spent: budget.compute_spent + Map.get(actual_cost, :compute_units, 0),
      time_spent_ms: budget.time_spent_ms + Map.get(actual_cost, :time_ms, 0),
      instructions_executed: budget.instructions_executed + 1,
      last_updated_at: now
    }

    {:ok, updated}
  end

  @doc """
  Calculates the remaining budget as a percentage (0.0 - 1.0).
  """
  @spec remaining_percentage(t()) :: %{financial: float(), compute: float(), time: float()}
  @doc """
  Executes remaining percentage.

    iex> PVM.Scheduler.CostBudget.remaining_percentage(match_1)
    result

    iex> PVM.Scheduler.CostBudget.remaining_percentage(match_2)
    result

    iex> PVM.Scheduler.CostBudget.remaining_percentage(match_3)
    result
  """
  def remaining_percentage(%__MODULE__{} = budget) do
    %{
      financial: calculate_remaining(budget.financial_limit, budget.financial_spent),
      compute: calculate_remaining(budget.compute_limit, budget.compute_spent),
      time: calculate_remaining(budget.time_limit_ms, budget.time_spent_ms)
    }
  end

  @doc """
  Calculates a priority boost/penalty based on budget status.

  Returns a multiplier (0.5 - 2.0) that can be applied to instruction priority:
  - Low cost relative to remaining budget: Higher priority (up to 2.0x)
  - High cost relative to remaining budget: Lower priority (down to 0.5x)
  """
  @spec calculate_priority_modifier(t(), Estimate.t()) :: float()
  @doc """
  Calculates priority modifier.

    iex> PVM.Scheduler.CostBudget.calculate_priority_modifier(match_1, match_1)
    result

    iex> PVM.Scheduler.CostBudget.calculate_priority_modifier(match_2, match_2)
    result

    iex> PVM.Scheduler.CostBudget.calculate_priority_modifier(match_3, match_3)
    result
  """
  def calculate_priority_modifier(%__MODULE__{} = budget, %Estimate{} = estimate) do
    _remaining = remaining_percentage(budget)

    # Calculate cost ratio for each dimension
    financial_ratio = calculate_cost_ratio(
      budget.financial_limit,
      budget.financial_spent,
      estimate.financial_usd
    )

    time_ratio = calculate_cost_ratio(
      budget.time_limit_ms,
      budget.time_spent_ms,
      estimate.time_ms
    )

    # Combined ratio (weighted average)
    avg_ratio = (financial_ratio * 0.6 + time_ratio * 0.4)

    # Convert to priority modifier (inverse relationship)
    # Low cost ratio = high modifier (boost), high cost ratio = low modifier (penalty)
    modifier = cond do
      avg_ratio < 0.1 -> 2.0    # Very cheap: 2x boost
      avg_ratio < 0.3 -> 1.5    # Cheap: 1.5x boost
      avg_ratio < 0.5 -> 1.2    # Moderate: 1.2x boost
      avg_ratio < 0.7 -> 1.0    # Normal: no change
      avg_ratio < 0.9 -> 0.8    # Expensive: 0.8x penalty
      true -> 0.5               # Very expensive: 0.5x penalty
    end

    modifier * budget.priority_weight
  end

  @doc """
  Reorders instructions by cost efficiency within budget constraints.

  Takes a list of {instruction, estimate} pairs and returns them sorted
  by cost-efficiency (lowest cost-to-value ratio first).
  """
  @spec reorder_by_cost_efficiency(t(), [{term(), Estimate.t()}]) :: [{term(), Estimate.t()}]
  @doc """
  Executes reorder by cost efficiency.

    iex> PVM.Scheduler.CostBudget.reorder_by_cost_efficiency(match_1, arg_1)
    result

    iex> PVM.Scheduler.CostBudget.reorder_by_cost_efficiency(match_2, arg_2)
    result

    iex> PVM.Scheduler.CostBudget.reorder_by_cost_efficiency(match_3, arg_3)
    result
  """
  def reorder_by_cost_efficiency(%__MODULE__{} = budget, instruction_estimates) do
    instruction_estimates
    |> Enum.map(fn {instruction, estimate} ->
      modifier = calculate_priority_modifier(budget, estimate)
      efficiency = calculate_efficiency_score(estimate) * modifier
      {instruction, estimate, efficiency}
    end)
    |> Enum.sort_by(fn {_instr, _est, efficiency} -> -efficiency end)
    |> Enum.map(fn {instruction, estimate, _efficiency} -> {instruction, estimate} end)
  end

  @doc """
  Gets a summary of the current budget status.
  """
  @spec status(t()) :: map()
  @doc """
  Executes status.

    iex> PVM.Scheduler.CostBudget.status(match_1)
    result

    iex> PVM.Scheduler.CostBudget.status(match_2)
    result

    iex> PVM.Scheduler.CostBudget.status(match_3)
    result
  """
  def status(%__MODULE__{} = budget) do
    remaining = remaining_percentage(budget)
    elapsed_ms = DateTime.diff(DateTime.utc_now(), budget.created_at, :millisecond)

    %{
      financial: %{
        limit: budget.financial_limit,
        spent: budget.financial_spent,
        remaining_pct: remaining.financial
      },
      compute: %{
        limit: budget.compute_limit,
        spent: budget.compute_spent,
        remaining_pct: remaining.compute
      },
      time: %{
        limit: budget.time_limit_ms,
        spent: budget.time_spent_ms,
        remaining_pct: remaining.time
      },
      instructions_executed: budget.instructions_executed,
      elapsed_ms: elapsed_ms,
      efficiency: calculate_overall_efficiency(budget, elapsed_ms)
    }
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp check_financial(%{financial_limit: :unlimited}, _estimate), do: :ok
  defp check_financial(budget, estimate) do
    remaining = budget.financial_limit - budget.financial_spent
    if estimate.financial_usd <= remaining do
      :ok
    else
      {:error, :exceeds_financial_budget}
    end
  end

  defp check_compute(%{compute_limit: :unlimited}, _estimate), do: :ok
  defp check_compute(budget, estimate) do
    remaining = budget.compute_limit - budget.compute_spent
    # Estimate compute units from time (rough approximation)
    estimated_compute = round(estimate.time_ms / 10)
    if estimated_compute <= remaining do
      :ok
    else
      {:error, :exceeds_compute_budget}
    end
  end

  defp check_time(%{time_limit_ms: :unlimited}, _estimate), do: :ok
  defp check_time(budget, estimate) do
    remaining = budget.time_limit_ms - budget.time_spent_ms
    if estimate.time_ms <= remaining do
      :ok
    else
      {:error, :exceeds_time_budget}
    end
  end

  defp approaching_limits?(budget, estimate) do
    # Check if any dimension is > 80% used after this instruction
    check_approaching(budget.financial_limit, budget.financial_spent, estimate.financial_usd) or
    check_approaching(budget.time_limit_ms, budget.time_spent_ms, estimate.time_ms)
  end

  defp check_approaching(:unlimited, _spent, _cost), do: false
  defp check_approaching(limit, _spent, _cost) when is_number(limit) and limit <= 0, do: false
  defp check_approaching(limit, spent, cost) when is_number(limit) and limit > 0 do
    new_usage = (spent + cost) / limit
    new_usage > 0.8
  end

  defp calculate_remaining(:unlimited, _spent), do: 1.0
  defp calculate_remaining(limit, spent) when is_number(limit) and limit > 0 do
    max(0.0, 1.0 - spent / limit)
  end
  defp calculate_remaining(_limit, _spent), do: 1.0

  defp calculate_cost_ratio(:unlimited, _spent, _cost), do: 0.0
  defp calculate_cost_ratio(limit, spent, cost) when is_number(limit) and limit > 0 do
    remaining = limit - spent
    if remaining > 0 do
      min(cost / remaining, 1.0)
    else
      1.0
    end
  end
  defp calculate_cost_ratio(_limit, _spent, _cost), do: 0.0

  defp calculate_efficiency_score(%Estimate{} = estimate) do
    # Higher score = more efficient (lower cost, faster time)
    cost_factor = 1.0 / max(estimate.financial_usd + 0.001, 0.001)
    time_factor = 1.0 / max(estimate.time_ms, 1)

    cost_factor * 0.5 + time_factor * 0.5
  end

  defp calculate_overall_efficiency(budget, elapsed_ms) when elapsed_ms > 0 do
    # Instructions per second / cost per instruction
    ips = budget.instructions_executed / (elapsed_ms / 1000)
    cost_per_instr = if budget.instructions_executed > 0 do
      budget.financial_spent / budget.instructions_executed
    else
      0.0
    end

    # Efficiency = throughput / cost (higher is better)
    if cost_per_instr > 0 do
      Float.round(ips / cost_per_instr, 2)
    else
      Float.round(ips, 2)
    end
  end
  defp calculate_overall_efficiency(_budget, _elapsed_ms), do: 0.0
end
