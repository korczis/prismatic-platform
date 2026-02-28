defprotocol PrismaticAiAlignmentCore.Protocols.MetricProtocol do
  @moduledoc """
  Metric computation protocol for alignment measurement.

  Provides a uniform interface for computing and aggregating alignment
  metrics across adapter implementations. Metrics are the quantitative
  foundation for alignment assessment, enabling comparison, trending,
  and threshold-based alerting.

  ## Metric Names

  Common metric names include:

  - `:alignment_score` - Overall alignment score (0.0-1.0)
  - `:drift_magnitude` - Magnitude of detected drift
  - `:safety_margin` - Distance from safety boundary
  - `:confidence` - Assessment confidence level
  - `:axiom_compliance` - NABLA axiom compliance rate

  ## Examples

      defimpl PrismaticAiAlignmentCore.Protocols.MetricProtocol, for: MyAdapter do
        def compute(adapter, metric_name, opts) do
          {:ok, calculate_metric(adapter, metric_name, opts)}
        end

        def aggregate(adapter, measurements) do
          avg = Enum.map(measurements, & &1.value) |> then(&(Enum.sum(&1) / length(&1)))
          {:ok, %{average: avg, count: length(measurements)}}
        end
      end

  """

  @doc """
  Computes a named metric value.

  Returns `{:ok, value}` where `value` is a numeric result.
  Returns `{:error, reason}` if the metric cannot be computed.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `metric_name` - Atom identifying the metric to compute
  - `opts` - Keyword list of computation options

  ## Options

  - `:time_range` - Time range for computation
  - `:sample_size` - Number of samples to use
  - `:precision` - Decimal precision of result

  """
  @spec compute(t(), atom(), keyword()) :: {:ok, number()} | {:error, term()}
  def compute(adapter, metric_name, opts)

  @doc """
  Aggregates multiple metric measurements into a summary.

  Returns `{:ok, summary}` where `summary` is a map containing
  aggregated statistics (e.g., `:average`, `:min`, `:max`, `:count`).
  Returns `{:error, reason}` if aggregation fails.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `measurements` - List of measurement maps to aggregate

  """
  @spec aggregate(t(), [map()]) :: {:ok, map()} | {:error, term()}
  def aggregate(adapter, measurements)
end
