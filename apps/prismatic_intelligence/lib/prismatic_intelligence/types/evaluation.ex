defmodule PrismaticIntelligence.Types.Evaluation do
  @moduledoc """
  An Evaluation measures the quality of a decision after its outcome is known.

  Evaluations compare what was decided against what actually happened,
  computing deviation metrics, pass/fail status, and confidence deltas.
  These feed into the feedback loop for system improvement.

  ## Fields

  - `id` - Unique evaluation identifier
  - `decision_id` - The decision being evaluated
  - `expected` - The expected outcome (from the decision)
  - `actual` - The actual outcome (observed)
  - `deviation` - Numeric deviation between expected and actual (0.0 - 1.0)
  - `pass` - Whether the decision was correct within tolerance
  - `confidence_delta` - How much the confidence should be adjusted
  - `failure_class` - Classification of the failure (if any)
  - `metrics` - Detailed evaluation metrics

  ## Examples

      iex> alias PrismaticIntelligence.Types.Evaluation
      iex> e = Evaluation.new("dec-123", %{risk: :high}, %{risk: :high}, 0.0)
      iex> e.pass
      true
      iex> e.deviation
      0.0

  """

  @enforce_keys [:id, :decision_id, :expected, :actual, :deviation, :pass, :created_at]
  defstruct [
    :id,
    :decision_id,
    :expected,
    :actual,
    :deviation,
    :pass,
    :created_at,
    confidence_delta: 0.0,
    failure_class: nil,
    metrics: %{},
    metadata: %{}
  ]

  @type failure_class ::
          :false_positive
          | :false_negative
          | :confidence_miscalibration
          | :insufficient_evidence
          | :strategy_mismatch
          | :temporal_drift
          | nil

  @type t :: %__MODULE__{
          id: String.t(),
          decision_id: String.t(),
          expected: term(),
          actual: term(),
          deviation: float(),
          pass: boolean(),
          confidence_delta: float(),
          failure_class: failure_class(),
          metrics: map(),
          metadata: map(),
          created_at: DateTime.t()
        }

  @default_tolerance 0.15

  @doc """
  Creates a new evaluation for a decision.

  Pass/fail is determined by whether deviation is within tolerance.

  ## Options

  - `:tolerance` - Maximum acceptable deviation (default: 0.15)
  - `:decision_confidence` - The original decision's confidence (for delta computation)

  ## Examples

      iex> alias PrismaticIntelligence.Types.Evaluation
      iex> e = Evaluation.new("dec-1", %{risk: :high}, %{risk: :medium}, 0.3)
      iex> e.pass
      false
      iex> e.deviation
      0.3

  """
  @spec new(String.t(), term(), term(), float(), keyword()) :: t()
  def new(decision_id, expected, actual, deviation, opts \\ [])
      when is_binary(decision_id) and is_float(deviation) and
             deviation >= 0.0 and deviation <= 1.0 do
    tolerance = Keyword.get(opts, :tolerance, @default_tolerance)
    decision_confidence = Keyword.get(opts, :decision_confidence, nil)
    pass = deviation <= tolerance

    confidence_delta = compute_confidence_delta(deviation, decision_confidence, pass)
    failure_class = if pass, do: nil, else: classify_failure(expected, actual, deviation)

    %__MODULE__{
      id: UUID.uuid4(),
      decision_id: decision_id,
      expected: expected,
      actual: actual,
      deviation: deviation,
      pass: pass,
      confidence_delta: confidence_delta,
      failure_class: failure_class,
      metrics: compute_metrics(expected, actual, deviation, pass),
      created_at: DateTime.utc_now()
    }
  end

  @doc """
  Classifies the type of failure for a failed evaluation.

  ## Examples

      iex> alias PrismaticIntelligence.Types.Evaluation
      iex> Evaluation.classify_failure(%{risk: :high}, %{risk: :low}, 0.8)
      :false_positive

  """
  @spec classify_failure(term(), term(), float()) :: failure_class()
  def classify_failure(expected, actual, deviation) do
    cond do
      deviation > 0.7 ->
        if severity_higher?(expected, actual), do: :false_positive, else: :false_negative

      deviation > 0.3 ->
        :confidence_miscalibration

      true ->
        :strategy_mismatch
    end
  end

  @spec compute_confidence_delta(float(), float() | nil, boolean()) :: float()
  defp compute_confidence_delta(_deviation, nil, _pass), do: 0.0

  defp compute_confidence_delta(deviation, decision_confidence, pass) do
    if pass do
      # Reward: small positive adjustment proportional to accuracy
      min(0.05, (1.0 - deviation) * 0.1)
    else
      # Penalty: negative adjustment proportional to deviation and overconfidence
      overconfidence = max(0.0, decision_confidence - (1.0 - deviation))
      -1.0 * min(0.15, deviation * 0.2 + overconfidence * 0.1)
    end
  end

  @spec severity_higher?(term(), term()) :: boolean()
  defp severity_higher?(expected, actual) do
    severity_rank = %{low: 1, medium: 2, high: 3, critical: 4}

    expected_rank = get_risk_rank(expected, severity_rank)
    actual_rank = get_risk_rank(actual, severity_rank)

    expected_rank > actual_rank
  end

  @spec get_risk_rank(term(), map()) :: non_neg_integer()
  defp get_risk_rank(value, ranks) when is_map(value) do
    risk = Map.get(value, :risk, Map.get(value, :level, :medium))
    Map.get(ranks, risk, 2)
  end

  defp get_risk_rank(value, ranks) when is_atom(value) do
    Map.get(ranks, value, 2)
  end

  defp get_risk_rank(_value, _ranks), do: 2

  @spec compute_metrics(term(), term(), float(), boolean()) :: map()
  defp compute_metrics(_expected, _actual, deviation, pass) do
    %{
      accuracy: 1.0 - deviation,
      pass: pass,
      evaluated_at: DateTime.utc_now()
    }
  end
end
