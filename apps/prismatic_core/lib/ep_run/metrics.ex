defmodule Metrics.V1 do
  @moduledoc """
  Version 1 of the Metrics data structure for epistemic run performance tracking.

  Provides structured metrics for measuring epistemic reasoning performance
  including timing, confidence tracking, and coverage analysis. All instances
  must be created through the smart constructor `new/1` to ensure data
  integrity and invariant validation.
  """

  import EpRun.Guards

  alias EpRun.Error

  @enforce_keys [:time_to_truth_ms, :confidence_drift, :coverage_pct]
  defstruct [:time_to_truth_ms, :confidence_drift, :coverage_pct]

  @type t :: %__MODULE__{
          time_to_truth_ms: non_neg_integer(),
          confidence_drift: float(),
          coverage_pct: float()
        }

  @doc """
  Smart constructor for Metrics.V1.

  Validates all fields and ensures invariants:
  - time_to_truth_ms must be a non-negative integer
  - confidence_drift must be a ratio between 0.0 and 1.0 inclusive
  - coverage_pct must be a ratio between 0.0 and 1.0 inclusive

  ## Examples

      iex> Metrics.V1.new(%{
      ...>   time_to_truth_ms: 2500,
      ...>   confidence_drift: 0.15,
      ...>   coverage_pct: 0.92
      ...> })
      {:ok, %Metrics.V1{
        time_to_truth_ms: 2500,
        confidence_drift: 0.15,
        coverage_pct: 0.92
      }}

      iex> Metrics.V1.new(%{time_to_truth_ms: -1, confidence_drift: 0.1, coverage_pct: 0.9})
      {:error, {:invalid, :time_to_truth_ms, :negative}}

      iex> Metrics.V1.new(%{time_to_truth_ms: 1000, confidence_drift: 1.5, coverage_pct: 0.9})
      {:error, {:invalid, :confidence_drift, :range}}

      iex> Metrics.V1.new(%{time_to_truth_ms: 1000, confidence_drift: 0.1, coverage_pct: 1.5})
      {:error, {:invalid, :coverage_pct, :range}}
  """
  @spec new(map()) :: {:ok, t()} | {:error, Error.ep_error()}
  def new(attrs) when is_map(attrs) do
    with {:ok, time_to_truth_ms} <- validate_time_to_truth_ms(attrs),
         {:ok, confidence_drift} <- validate_confidence_drift(attrs),
         {:ok, coverage_pct} <- validate_coverage_pct(attrs) do
      metrics = %__MODULE__{
        time_to_truth_ms: time_to_truth_ms,
        confidence_drift: confidence_drift,
        coverage_pct: coverage_pct
      }

      {:ok, metrics}
    end
  end

  @spec new(term()) :: t()
  def new(_attrs) do
    {:error, Error.invalid(:attrs, :not_map)}
  end

  @doc """
  Creates default metrics with zero values.

  ## Examples

      iex> Metrics.V1.zero()
      {:ok, %Metrics.V1{time_to_truth_ms: 0, confidence_drift: 0.0, coverage_pct: 0.0}}
  """
  @spec zero() :: {:ok, t()}
  def zero do
    new(%{
      time_to_truth_ms: 0,
      confidence_drift: 0.0,
      coverage_pct: 0.0
    })
  end

  @doc """
  Calculates time to truth from start and end events.

  ## Examples

      iex> {:ok, start_event} = EpEvent.V1.new(%{ts_mono: 1000, stage: :planned})
      iex> {:ok, end_event} = EpEvent.V1.new(%{ts_mono: 3500, stage: :finalized})
      iex> Metrics.V1.time_to_truth(start_event, end_event)
      2500

      iex> {:ok, start_event} = EpEvent.V1.new(%{ts_mono: 2000, stage: :planned})
      iex> {:ok, end_event} = EpEvent.V1.new(%{ts_mono: 1000, stage: :finalized})
      iex> Metrics.V1.time_to_truth(start_event, end_event)
      0
  """
  @spec time_to_truth(EpEvent.V1.t(), EpEvent.V1.t()) :: non_neg_integer()
  def time_to_truth(start_event, end_event) do
    duration = EpEvent.V1.duration_ms(start_event, end_event)
    max(duration, 0)
  end

  @doc """
  Calculates confidence drift from initial and final confidence values.

  The drift is rounded to avoid floating point precision issues.

  ## Examples

      iex> Metrics.V1.calculate_drift(0.8, 0.6) |> Float.round(10)
      0.2

      iex> Metrics.V1.calculate_drift(0.5, 0.7) |> Float.round(10)
      0.2

      iex> Metrics.V1.calculate_drift(0.6, 0.6)
      0.0
  """
  @spec calculate_drift(float(), float()) :: float()
  def calculate_drift(initial_confidence, final_confidence)
      when is_ratio(initial_confidence) and is_ratio(final_confidence) do
    abs(initial_confidence - final_confidence)
  end

  @doc """
  Calculates coverage percentage from scored and total nodes.

  ## Examples

      iex> Metrics.V1.calculate_coverage(18, 20)
      0.9

      iex> Metrics.V1.calculate_coverage(0, 10)
      0.0

      iex> Metrics.V1.calculate_coverage(10, 10)
      1.0

      iex> Metrics.V1.calculate_coverage(5, 0)
      0.0
  """
  @spec calculate_coverage(non_neg_integer(), non_neg_integer()) :: float()
  def calculate_coverage(_scored_count, 0), do: 0.0
  def calculate_coverage(0, _total_count), do: 0.0

  def calculate_coverage(scored_count, total_count)
      when is_integer(scored_count) and scored_count >= 0 and
           is_integer(total_count) and total_count >= 0 and
           scored_count <= total_count do
    scored_count / total_count
  end

  @doc """
  Creates metrics from epistemic run components.

  ## Examples

      iex> {:ok, start_event} = EpEvent.V1.new(%{ts_mono: 1000, stage: :planned})
      iex> {:ok, end_event} = EpEvent.V1.new(%{ts_mono: 4000, stage: :finalized})
      iex> timeline = [start_event, end_event]
      iex> {:ok, metrics} = Metrics.V1.from_run_data(timeline, 18, 20, 0.8, 0.7)
      iex> {metrics.time_to_truth_ms, Float.round(metrics.confidence_drift, 10), metrics.coverage_pct}
      {3000, 0.1, 0.9}

      iex> Metrics.V1.from_run_data([], 10, 20, 0.5, 0.6)
      {:error, {:invalid, :timeline, :insufficient_events}}
  """
  @spec from_run_data([EpEvent.V1.t()], non_neg_integer(), non_neg_integer(), float(), float()) ::
          {:ok, t()} | {:error, Error.ep_error()}
  def from_run_data(timeline, scored_count, total_count, initial_confidence, final_confidence)
      when is_list(timeline) and length(timeline) >= 2 do
    sorted_timeline = EpEvent.V1.sort_by_time(timeline)
    start_event = List.first(sorted_timeline)
    end_event = List.last(sorted_timeline)

    time_ms = time_to_truth(start_event, end_event)
    drift = calculate_drift(initial_confidence, final_confidence)
    coverage = calculate_coverage(scored_count, total_count)

    new(%{
      time_to_truth_ms: time_ms,
      confidence_drift: drift,
      coverage_pct: coverage
    })
  end

  def from_run_data(timeline, _scored_count, _total_count, _initial_confidence, _final_confidence)
      when is_list(timeline) do
    {:error, Error.invalid(:timeline, :insufficient_events)}
  end

  @spec from_run_data(term(), term(), term(), term(), term()) :: term()
  def from_run_data(_timeline, _scored_count, _total_count, _initial_confidence, _final_confidence) do
    {:error, Error.invalid(:timeline, :not_list)}
  end

  @doc """
  Validates that metrics meet quality thresholds.

  ## Examples

      iex> {:ok, metrics} = Metrics.V1.new(%{
      ...>   time_to_truth_ms: 2000,
      ...>   confidence_drift: 0.1,
      ...>   coverage_pct: 0.95
      ...> })
      iex> thresholds = %{max_time_ms: 5000, max_drift: 0.2, min_coverage: 0.9}
      iex> Metrics.V1.meets_thresholds?(metrics, thresholds)
      true

      iex> {:ok, metrics} = Metrics.V1.new(%{
      ...>   time_to_truth_ms: 6000,
      ...>   confidence_drift: 0.1,
      ...>   coverage_pct: 0.95
      ...> })
      iex> thresholds = %{max_time_ms: 5000, max_drift: 0.2, min_coverage: 0.9}
      iex> Metrics.V1.meets_thresholds?(metrics, thresholds)
      false
  """
  @spec meets_thresholds?(t(), map()) :: boolean()
  def meets_thresholds?(%__MODULE__{} = metrics, thresholds) when is_map(thresholds) do
    time_ok = metrics.time_to_truth_ms <= Map.get(thresholds, :max_time_ms, :infinity)
    drift_ok = metrics.confidence_drift <= Map.get(thresholds, :max_drift, 1.0)
    coverage_ok = metrics.coverage_pct >= Map.get(thresholds, :min_coverage, 0.0)

    time_ok and drift_ok and coverage_ok
  end

  def meets_thresholds?(_, _), do: false

  # Private validation functions

  @spec validate_time_to_truth_ms(map()) :: {:ok, non_neg_integer()} | {:error, Error.ep_error()}
  defp validate_time_to_truth_ms(%{time_to_truth_ms: time_ms}) when is_nonneg_ms(time_ms) do
    {:ok, time_ms}
  end

  defp validate_time_to_truth_ms(%{time_to_truth_ms: time_ms}) when is_integer(time_ms) do
    {:error, Error.invalid(:time_to_truth_ms, :negative)}
  end

  defp validate_time_to_truth_ms(%{time_to_truth_ms: _time_ms}) do
    {:error, Error.invalid(:time_to_truth_ms, :not_integer)}
  end

  defp validate_time_to_truth_ms(%{}) do
    {:error, Error.invalid(:time_to_truth_ms, :missing)}
  end

  @spec validate_confidence_drift(map()) :: {:ok, float()} | {:error, Error.ep_error()}
  defp validate_confidence_drift(%{confidence_drift: drift}) when is_ratio(drift) do
    {:ok, drift}
  end

  defp validate_confidence_drift(%{confidence_drift: drift}) when is_number(drift) do
    {:error, Error.invalid(:confidence_drift, :range)}
  end

  defp validate_confidence_drift(%{confidence_drift: _drift}) do
    {:error, Error.invalid(:confidence_drift, :not_number)}
  end

  defp validate_confidence_drift(%{}) do
    {:error, Error.invalid(:confidence_drift, :missing)}
  end

  @spec validate_coverage_pct(map()) :: {:ok, float()} | {:error, Error.ep_error()}
  defp validate_coverage_pct(%{coverage_pct: coverage}) when is_ratio(coverage) do
    {:ok, coverage}
  end

  defp validate_coverage_pct(%{coverage_pct: coverage}) when is_number(coverage) do
    {:error, Error.invalid(:coverage_pct, :range)}
  end

  defp validate_coverage_pct(%{coverage_pct: _coverage}) do
    {:error, Error.invalid(:coverage_pct, :not_number)}
  end

  defp validate_coverage_pct(%{}) do
    {:error, Error.invalid(:coverage_pct, :missing)}
  end
end
