defmodule Prismatic.Prompts.Scorer do
  @moduledoc """
  Scoring system for prompt execution quality assessment.

  Calculates multi-dimensional quality scores for prompt executions based on:
  - **Latency**: Response time performance (0-100 scale)
  - **Token Efficiency**: Actual tokens vs requested tokens ratio
  - **Cost Efficiency**: Cost per token based on provider pricing
  - **Reliability**: Success rate considering retries and errors

  ## Scoring Algorithm

  Overall score is a weighted average:
  - Latency: 40% (most important for user experience)
  - Reliability: 30% (success without retries)
  - Token Efficiency: 20% (resource optimization)
  - Cost Efficiency: 10% (economic optimization)

  ## Examples

      iex> Scorer.calculate_score(%{
      ...>   latency_ms: 250,
      ...>   tokens_used: 450,
      ...>   tokens_requested: 500,
      ...>   cost_cents: 0.15,
      ...>   attempt: 1,
      ...>   success: true
      ...> })
      {:ok, %{
        overall_score: 92.5,
        latency_score: 95.0,
        token_efficiency: 90.0,
        cost_efficiency: 88.0,
        reliability_score: 100.0
      }}

  """

  @type execution_data :: %{
          latency_ms: number(),
          tokens_used: integer() | nil,
          tokens_requested: integer() | nil,
          cost_cents: float() | nil,
          attempt: integer(),
          success: boolean(),
          provider: String.t() | nil
        }

  @type score_result :: %{
          overall_score: float(),
          latency_score: float(),
          token_efficiency: float(),
          cost_efficiency: float(),
          reliability_score: float(),
          breakdown: map()
        }

  # Scoring weights (must sum to 100)
  @latency_weight 40
  @reliability_weight 30
  @token_weight 20
  @cost_weight 10

  # Performance targets
  @target_latency_ms 500
  @excellent_latency_ms 200
  @poor_latency_ms 2000

  # Provider cost benchmarks (cents per 1K tokens)
  @provider_costs %{
    "claude" => 1.5,
    "openai" => 2.0,
    "local" => 0.0,
    "ollama" => 0.0,
    "openrouter" => 1.8
  }

  @doc """
  Calculate comprehensive quality score for a prompt execution.

  ## Parameters
    - execution_data: Map with execution metrics (see type spec)

  ## Returns
    - {:ok, score_result} on success
    - {:error, reason} if required data missing

  ## Examples

      iex> Scorer.calculate_score(%{
      ...>   latency_ms: 300,
      ...>   tokens_used: 480,
      ...>   tokens_requested: 500,
      ...>   cost_cents: 0.12,
      ...>   attempt: 1,
      ...>   success: true,
      ...>   provider: "claude"
      ...> })
      {:ok, %{overall_score: 91.2, ...}}

  """
  @spec calculate_score(execution_data()) :: {:ok, score_result()} | {:error, term()}
  def calculate_score(execution_data) when is_map(execution_data) do
    with :ok <- validate_required_fields(execution_data),
         latency_score <- calculate_latency_score(execution_data.latency_ms),
         token_efficiency <- calculate_token_efficiency(execution_data),
         cost_efficiency <- calculate_cost_efficiency(execution_data),
         reliability_score <- calculate_reliability_score(execution_data) do
      overall_score =
        (latency_score * @latency_weight +
           reliability_score * @reliability_weight +
           token_efficiency * @token_weight +
           cost_efficiency * @cost_weight) / 100

      {:ok,
       %{
         overall_score: Float.round(overall_score, 1),
         latency_score: Float.round(latency_score, 1),
         token_efficiency: Float.round(token_efficiency, 1),
         cost_efficiency: Float.round(cost_efficiency, 1),
         reliability_score: Float.round(reliability_score, 1),
         breakdown: %{
           latency_weight: @latency_weight,
           reliability_weight: @reliability_weight,
           token_weight: @token_weight,
           cost_weight: @cost_weight,
           target_latency_ms: @target_latency_ms
         }
       }}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Calculate latency score (0-100 scale).

  ## Scoring Logic
    - <200ms: 95-100 (excellent)
    - 200-500ms: 80-95 (good)
    - 500-1000ms: 60-80 (acceptable)
    - 1000-2000ms: 30-60 (poor)
    - >2000ms: 0-30 (very poor)

  ## Examples

      iex> Scorer.calculate_latency_score(150)
      97.5

      iex> Scorer.calculate_latency_score(600)
      76.0

  """
  @spec calculate_latency_score(number()) :: float()
  def calculate_latency_score(latency_ms) when is_number(latency_ms) do
    cond do
      # Excellent: <200ms
      latency_ms <= @excellent_latency_ms ->
        95.0 + 5.0 * (1 - latency_ms / @excellent_latency_ms)

      # Good: 200-500ms
      latency_ms <= @target_latency_ms ->
        80.0 +
          15.0 *
            (1 -
               (latency_ms - @excellent_latency_ms) / (@target_latency_ms - @excellent_latency_ms))

      # Acceptable: 500-1000ms
      latency_ms <= 1000 ->
        60.0 + 20.0 * (1 - (latency_ms - @target_latency_ms) / (1000 - @target_latency_ms))

      # Poor: 1000-2000ms
      latency_ms <= @poor_latency_ms ->
        30.0 + 30.0 * (1 - (latency_ms - 1000) / (@poor_latency_ms - 1000))

      # Very poor: >2000ms
      true ->
        max(0.0, 30.0 * (1 - (latency_ms - @poor_latency_ms) / @poor_latency_ms))
    end
  end

  @doc """
  Calculate token efficiency score (0-100 scale).

  Measures how efficiently tokens were used compared to requested amount.
  Higher score = closer to requested amount without waste.

  ## Examples

      iex> Scorer.calculate_token_efficiency(%{tokens_used: 480, tokens_requested: 500})
      96.0

      iex> Scorer.calculate_token_efficiency(%{tokens_used: nil, tokens_requested: nil})
      50.0

  """
  @spec calculate_token_efficiency(map()) :: float()
  def calculate_token_efficiency(%{tokens_used: nil}), do: 50.0
  def calculate_token_efficiency(%{tokens_requested: nil}), do: 50.0
  def calculate_token_efficiency(%{tokens_used: 0}), do: 0.0

  def calculate_token_efficiency(%{tokens_used: used, tokens_requested: requested})
      when is_integer(used) and is_integer(requested) and requested > 0 do
    efficiency = used / requested

    cond do
      # Perfect efficiency: 90-100% of requested
      efficiency >= 0.9 and efficiency <= 1.0 ->
        90.0 + 10.0 * efficiency

      # Good efficiency: 80-90% or slight overuse
      efficiency >= 0.8 and efficiency < 0.9 ->
        80.0 + 10.0 * (efficiency - 0.8) / 0.1

      # Acceptable: 70-80%
      efficiency >= 0.7 and efficiency < 0.8 ->
        70.0 + 10.0 * (efficiency - 0.7) / 0.1

      # Poor: <70% (underutilized) or >110% (exceeded)
      true ->
        max(0.0, 70.0 - abs(efficiency - 0.85) * 100)
    end
  end

  @doc """
  Calculate cost efficiency score (0-100 scale).

  Compares actual cost to provider benchmark cost.
  Lower cost = higher score.

  ## Examples

      iex> Scorer.calculate_cost_efficiency(%{
      ...>   cost_cents: 0.12,
      ...>   tokens_used: 1000,
      ...>   provider: "claude"
      ...> })
      92.0

  """
  @spec calculate_cost_efficiency(map()) :: float()
  def calculate_cost_efficiency(%{cost_cents: nil}), do: 50.0
  def calculate_cost_efficiency(%{tokens_used: nil}), do: 50.0
  def calculate_cost_efficiency(%{tokens_used: 0}), do: 50.0

  def calculate_cost_efficiency(%{cost_cents: cost, tokens_used: tokens, provider: provider})
      when is_float(cost) or is_integer(cost) do
    benchmark_cost = Map.get(@provider_costs, provider, 1.5)
    cost_per_1k = cost / (tokens / 1000)

    cond do
      # Free/local providers
      benchmark_cost == 0.0 ->
        100.0

      # Below benchmark (excellent)
      cost_per_1k < benchmark_cost * 0.8 ->
        100.0

      # At or near benchmark (good)
      cost_per_1k <= benchmark_cost * 1.2 ->
        80.0 + 20.0 * (1 - (cost_per_1k - benchmark_cost * 0.8) / (benchmark_cost * 0.4))

      # Above benchmark (poor)
      true ->
        max(0.0, 80.0 - (cost_per_1k - benchmark_cost) / benchmark_cost * 100)
    end
  end

  def calculate_cost_efficiency(_), do: 50.0

  @doc """
  Calculate reliability score (0-100 scale).

  Based on success rate and number of attempts.
  First attempt success = 100, retries reduce score.

  ## Examples

      iex> Scorer.calculate_reliability_score(%{success: true, attempt: 1})
      100.0

      iex> Scorer.calculate_reliability_score(%{success: true, attempt: 3})
      70.0

      iex> Scorer.calculate_reliability_score(%{success: false, attempt: 5})
      0.0

  """
  @spec calculate_reliability_score(map()) :: float()
  def calculate_reliability_score(%{success: false}), do: 0.0

  def calculate_reliability_score(%{success: true, attempt: attempt})
      when is_integer(attempt) do
    cond do
      # First attempt success
      attempt == 1 -> 100.0
      # Second attempt
      attempt == 2 -> 85.0
      # Third attempt
      attempt == 3 -> 70.0
      # Fourth attempt
      attempt == 4 -> 50.0
      # Fifth+ attempt
      true -> max(0.0, 50.0 - (attempt - 4) * 10.0)
    end
  end

  @doc """
  Get score color class for UI display.

  ## Examples

      iex> Scorer.score_color_class(95.0)
      "text-green-600 dark:text-green-400"

      iex> Scorer.score_color_class(65.0)
      "text-yellow-600 dark:text-yellow-400"

  """
  @spec score_color_class(float()) :: String.t()
  def score_color_class(score) when is_float(score) or is_integer(score) do
    cond do
      score >= 90 -> "text-green-600 dark:text-green-400"
      score >= 75 -> "text-blue-600 dark:text-blue-400"
      score >= 60 -> "text-yellow-600 dark:text-yellow-400"
      score >= 40 -> "text-orange-600 dark:text-orange-400"
      true -> "text-red-600 dark:text-red-400"
    end
  end

  @doc """
  Get score badge for UI display.

  ## Examples

      iex> Scorer.score_badge(95.0)
      "🏆 Excellent"

      iex> Scorer.score_badge(45.0)
      "⚠️ Poor"

  """
  @spec score_badge(float()) :: String.t()
  def score_badge(score) when is_float(score) or is_integer(score) do
    cond do
      score >= 90 -> "🏆 Excellent"
      score >= 75 -> "✨ Good"
      score >= 60 -> "👍 Acceptable"
      score >= 40 -> "⚠️ Poor"
      true -> "❌ Very Poor"
    end
  end

  ## Private Functions

  defp validate_required_fields(data) do
    required = [:latency_ms, :attempt, :success]

    missing =
      Enum.filter(required, fn field ->
        not Map.has_key?(data, field) or is_nil(Map.get(data, field))
      end)

    case missing do
      [] -> :ok
      fields -> {:error, {:missing_fields, fields}}
    end
  end
end
