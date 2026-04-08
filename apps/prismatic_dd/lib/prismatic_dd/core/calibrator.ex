defmodule PrismaticDd.Core.Calibrator do
  @moduledoc """
  Bucket-based calibration for the Decision Core.

  Maintains a simple correction model by tracking the average delta
  between predicted confidence and observed success scores, bucketed
  into 10 confidence bins.

  ## Calibration Model

  - Confidence scores are bucketed into 10 bins: [0.0-0.1), [0.1-0.2), ..., [0.9-1.0]
  - Each bucket tracks: count, sum_delta, mean_delta
  - Future confidence scores are adjusted by their bucket's mean_delta
  - Adjustment is bounded to [-0.15, +0.15] to prevent runaway correction

  ## Design

  - Pure functions operating on calibration event lists
  - No internal state, no GenServer
  - Deterministic: same events → same adjustment
  - Bounded correction: prevents over-fitting to outliers
  """

  @max_adjustment 0.15

  @doc """
  Computes the confidence bucket label for a given score.

  ## Examples

      iex> bucket(0.75)
      "0.7-0.8"

      iex> bucket(0.0)
      "0.0-0.1"

      iex> bucket(1.0)
      "0.9-1.0"

  """
  @spec bucket(float()) :: String.t()
  def bucket(confidence) when is_float(confidence) do
    clamped = max(0.0, min(1.0, confidence))
    lower = Float.floor(clamped * 10) / 10
    lower = if lower >= 1.0, do: 0.9, else: lower
    upper = lower + 0.1
    "#{Float.round(lower, 1)}-#{Float.round(upper, 1)}"
  end

  @doc """
  Computes a calibration event from a decision and its outcome.

  Returns a map of calibration event attributes ready for insertion.

  ## Parameters

  - `predicted_confidence` - The engine's confidence score at decision time
  - `observed_success` - The actual success score from the outcome
  - `engine_version` - Version of the engine that made the prediction

  ## Examples

      iex> compute_event(0.8, 0.6, "1.0.0")
      %{predicted_confidence: 0.8, observed_success: 0.6, calibration_delta: -0.2, absolute_error: 0.2, bucket: "0.8-0.9", model_version: "1.0.0"}

  """
  @spec compute_event(float(), float(), String.t()) :: map()
  def compute_event(predicted_confidence, observed_success, engine_version) do
    delta = observed_success - predicted_confidence

    %{
      predicted_confidence: predicted_confidence,
      observed_success: observed_success,
      calibration_delta: Float.round(delta, 4),
      absolute_error: Float.round(abs(delta), 4),
      bucket: bucket(predicted_confidence),
      model_version: engine_version
    }
  end

  @doc """
  Computes the calibration adjustment for a given confidence score
  based on historical calibration events.

  Returns a float in [-0.15, +0.15] representing how much to adjust
  the confidence score. Positive means the engine has been under-confident,
  negative means over-confident.

  ## Parameters

  - `confidence` - The confidence score to look up adjustment for
  - `events` - List of calibration event maps with :bucket and :calibration_delta

  ## Examples

      iex> adjustment(0.75, [%{bucket: "0.7-0.8", calibration_delta: -0.1}, %{bucket: "0.7-0.8", calibration_delta: -0.05}])
      -0.075

  """
  @spec adjustment(float(), [map()]) :: float()
  def adjustment(confidence, events) when is_list(events) do
    target_bucket = bucket(confidence)

    matching =
      events
      |> Enum.filter(fn e -> Map.get(e, :bucket) == target_bucket end)
      |> Enum.map(fn e -> Map.get(e, :calibration_delta, 0.0) end)

    case matching do
      [] ->
        0.0

      deltas ->
        mean = Enum.sum(deltas) / length(deltas)
        Float.round(clamp_adjustment(mean), 4)
    end
  end

  @doc """
  Computes a summary of calibration performance across all buckets.

  Returns a map with:
  - `:total_events` - Total number of calibration events
  - `:mean_absolute_error` - Average |delta| across all events
  - `:mean_delta` - Average signed delta (bias indicator)
  - `:buckets` - Per-bucket breakdown with count, mean_delta, mean_abs_error

  ## Examples

      iex> summary([%{bucket: "0.7-0.8", calibration_delta: -0.1, absolute_error: 0.1}])
      %{total_events: 1, mean_absolute_error: 0.1, ...}

  """
  @spec summary([map()]) :: map()
  def summary(events) when is_list(events) do
    if events == [] do
      %{total_events: 0, mean_absolute_error: 0.0, mean_delta: 0.0, buckets: %{}}
    else
      total = length(events)
      mean_abs = events |> Enum.map(&Map.get(&1, :absolute_error, 0.0)) |> mean()
      mean_delta = events |> Enum.map(&Map.get(&1, :calibration_delta, 0.0)) |> mean()

      buckets =
        events
        |> Enum.group_by(&Map.get(&1, :bucket))
        |> Enum.map(fn {bucket_label, bucket_events} ->
          deltas = Enum.map(bucket_events, &Map.get(&1, :calibration_delta, 0.0))
          abs_errors = Enum.map(bucket_events, &Map.get(&1, :absolute_error, 0.0))

          {bucket_label,
           %{
             count: length(bucket_events),
             mean_delta: Float.round(mean(deltas), 4),
             mean_abs_error: Float.round(mean(abs_errors), 4)
           }}
        end)
        |> Map.new()

      %{
        total_events: total,
        mean_absolute_error: Float.round(mean_abs, 4),
        mean_delta: Float.round(mean_delta, 4),
        buckets: buckets
      }
    end
  end

  @doc """
  Checks calibration health and returns warnings if drift detected.

  Returns `:healthy` if calibration is good, or `{:needs_attention, warnings}`
  if systematic bias or sparse buckets detected.

  ## Examples

      iex> health_check([])
      :healthy

      iex> events = [%{bucket: "0.7-0.8", calibration_delta: 0.3, absolute_error: 0.3}]
      iex> {:needs_attention, warnings} = health_check(events)
      iex> Enum.any?(warnings, &String.contains?(&1, "High prediction error"))
      true

  """
  @spec health_check([map()]) :: :healthy | {:needs_attention, [String.t()]}
  def health_check(events) when is_list(events) do
    if events == [] do
      :healthy
    else
      s = summary(events)
      warnings = []

      warnings =
        if s.mean_absolute_error > 0.25,
          do: ["High prediction error: #{Float.round(s.mean_absolute_error, 3)}" | warnings],
          else: warnings

      warnings =
        if abs(s.mean_delta) > 0.1,
          do: ["Systematic bias detected: #{Float.round(s.mean_delta, 3)}" | warnings],
          else: warnings

      sparse =
        s.buckets
        |> Enum.filter(fn {_k, v} -> v.count < 3 end)
        |> Enum.map(fn {k, _} -> k end)

      warnings =
        if sparse != [],
          do: ["Sparse buckets (< 3 events): #{Enum.join(sparse, ", ")}" | warnings],
          else: warnings

      if warnings == [], do: :healthy, else: {:needs_attention, warnings}
    end
  end

  @doc """
  Recommends scoring weight adjustments based on calibration history.

  Analyzes systematic bias direction and magnitude to suggest
  concrete parameter changes. Requires at least 10 events for a
  statistically meaningful recommendation.

  ## Examples

      iex> recommend_weight_adjustment([])
      :no_change

      iex> events = for _ <- 1..15, do: %{bucket: "0.5-0.6", calibration_delta: 0.2, absolute_error: 0.2}
      iex> {:recommend, rec} = recommend_weight_adjustment(events)
      iex> rec.direction
      :under_confident

  """
  @spec recommend_weight_adjustment([map()]) :: :no_change | {:recommend, map()}
  def recommend_weight_adjustment(events) when is_list(events) do
    if length(events) < 10 do
      :no_change
    else
      s = summary(events)
      mean_delta = s.mean_delta

      cond do
        mean_delta > 0.1 ->
          {:recommend,
           %{
             direction: :under_confident,
             suggested_base_support_delta: Float.round(min(mean_delta * 0.5, 0.1), 3),
             reason:
               "System is systematically under-confident by #{Float.round(mean_delta, 3)}"
           }}

        mean_delta < -0.1 ->
          {:recommend,
           %{
             direction: :over_confident,
             suggested_base_support_delta: Float.round(max(mean_delta * 0.5, -0.1), 3),
             reason:
               "System is systematically over-confident by #{Float.round(abs(mean_delta), 3)}"
           }}

        true ->
          :no_change
      end
    end
  end

  defp mean([]), do: 0.0
  defp mean(list), do: Enum.sum(list) / length(list)

  defp clamp_adjustment(val) do
    max(-@max_adjustment, min(@max_adjustment, val))
  end
end
