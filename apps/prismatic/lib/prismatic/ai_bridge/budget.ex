defmodule Prismatic.AIBridge.Budget do
  @moduledoc """
  Mission resource budget with hard, non-negative accounting.

  Tracks turns, tokens, cost, and attempts against configured maxima plus an
  optional wall-clock deadline. All charges are validated: a charge that would
  exceed a limit is rejected and the counters never go negative or past the cap
  (invariant enforced and property-tested).

  A `nil` maximum means "unlimited" for that dimension.
  """

  @type limit :: non_neg_integer() | float() | nil

  @type t :: %__MODULE__{
          max_turns: limit(),
          max_tokens: limit(),
          max_cost: limit(),
          max_attempts: limit(),
          deadline_at: DateTime.t() | nil,
          turns: non_neg_integer(),
          tokens: non_neg_integer(),
          cost: float(),
          attempts: non_neg_integer()
        }

  defstruct max_turns: 8,
            max_tokens: 100_000,
            max_cost: 20.0,
            max_attempts: 5,
            deadline_at: nil,
            turns: 0,
            tokens: 0,
            cost: 0.0,
            attempts: 0

  @dimensions [
    {:turns, :max_turns},
    {:tokens, :max_tokens},
    {:cost, :max_cost},
    {:attempts, :max_attempts}
  ]

  @doc """
  Build a budget from a keyword/map of limits.

  ## Examples

      iex> b = Prismatic.AIBridge.Budget.new(max_turns: 3)
      iex> b.max_turns
      3
      iex> b.turns
      0
  """
  @spec new(keyword() | map()) :: t()
  def new(attrs) do
    attrs = Map.new(attrs)

    %__MODULE__{
      max_turns: Map.get(attrs, :max_turns, 8),
      max_tokens: Map.get(attrs, :max_tokens, 100_000),
      max_cost: Map.get(attrs, :max_cost, 20.0),
      max_attempts: Map.get(attrs, :max_attempts, 5),
      deadline_at: Map.get(attrs, :deadline_at)
    }
  end

  @doc """
  Charge `amount` against `dimension` (`:turns | :tokens | :cost | :attempts`).

  Returns `{:ok, budget}` when the charge fits within the limit, or
  `{:error, {:budget_exceeded, dimension}}` otherwise. The returned budget is
  guaranteed to satisfy `0 <= counter <= max`.

  ## Examples

      iex> b = Prismatic.AIBridge.Budget.new(max_turns: 1)
      iex> {:ok, b} = Prismatic.AIBridge.Budget.charge(b, :turns, 1)
      iex> Prismatic.AIBridge.Budget.charge(b, :turns, 1)
      {:error, {:budget_exceeded, :turns}}
  """
  @spec charge(t(), :turns | :tokens | :cost | :attempts, number()) ::
          {:ok, t()} | {:error, {:budget_exceeded, atom()}}
  def charge(%__MODULE__{} = budget, dimension, amount)
      when dimension in [:turns, :tokens, :cost, :attempts] and is_number(amount) and amount >= 0 do
    max_key = max_key(dimension)
    current = Map.fetch!(budget, dimension)
    max = Map.fetch!(budget, max_key)
    next = current + amount

    cond do
      is_nil(max) -> {:ok, Map.put(budget, dimension, next)}
      next <= max -> {:ok, Map.put(budget, dimension, next)}
      true -> {:error, {:budget_exceeded, dimension}}
    end
  end

  @doc """
  Return `true` when any budgeted dimension has reached its limit or the
  deadline (if set) has passed relative to `now`.
  """
  @spec exhausted?(t(), DateTime.t() | nil) :: boolean()
  def exhausted?(%__MODULE__{} = budget, now \\ nil) do
    dimension_exhausted =
      Enum.any?(@dimensions, fn {counter, max_key} ->
        max = Map.fetch!(budget, max_key)
        not is_nil(max) and Map.fetch!(budget, counter) >= max
      end)

    dimension_exhausted or deadline_passed?(budget.deadline_at, now)
  end

  @doc "Return a map of remaining headroom per dimension (`nil` = unlimited)."
  @spec remaining(t()) :: %{turns: limit(), tokens: limit(), cost: limit(), attempts: limit()}
  def remaining(%__MODULE__{} = budget) do
    Map.new(@dimensions, fn {counter, max_key} ->
      max = Map.fetch!(budget, max_key)
      value = if is_nil(max), do: nil, else: max(max - Map.fetch!(budget, counter), 0)
      {counter, value}
    end)
  end

  defp max_key(:turns), do: :max_turns
  defp max_key(:tokens), do: :max_tokens
  defp max_key(:cost), do: :max_cost
  defp max_key(:attempts), do: :max_attempts

  defp deadline_passed?(nil, _now), do: false
  defp deadline_passed?(_deadline, nil), do: false

  defp deadline_passed?(%DateTime{} = deadline, %DateTime{} = now) do
    DateTime.compare(now, deadline) == :gt
  end
end
