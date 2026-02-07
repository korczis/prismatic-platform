defmodule PrismaticAiAlignmentCore.Traits.Measurable do
  @moduledoc """
  Measurability trait for custom metric definition and computation.

  This trait enables comprehensive metric tracking for AI systems, allowing
  definition of custom metrics, real-time computation, and historical analysis.
  Metrics can track performance, quality, alignment, safety, and custom
  domain-specific measurements.

  ## Metric Categories

  - `:performance` - System performance metrics (latency, throughput, etc.)
  - `:quality` - Output quality metrics (accuracy, precision, recall, etc.)
  - `:alignment` - Alignment-specific metrics (goal adherence, constraint satisfaction)
  - `:safety` - Safety metrics (violation rates, risk scores, etc.)
  - `:custom` - Domain-specific custom metrics

  ## Examples

      defmodule MyMeasurableAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Measurable

        def define_metric(adapter, metric_spec, opts) do
          # Define a custom metric
          metric = %{
            id: metric_spec.id,
            name: metric_spec.name,
            type: metric_spec.type,
            computation: metric_spec.computation,
            aggregation: metric_spec.aggregation
          }
          MetricRegistry.register(metric)
          {:ok, metric}
        end

        def compute_metric(adapter, metric_id, opts) do
          # Compute current metric value
          metric = MetricRegistry.get(metric_id)
          value = execute_computation(metric, opts)
          {:ok, value}
        end

        def metric_history(adapter, metric_id, opts) do
          # Get historical metric values
          history = MetricStore.get_history(metric_id, opts)
          {:ok, history}
        end
      end

  ## Doctests

      defmodule TestMeasurableAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Measurable
        defstruct [:metrics, :history]
      ...>
        def new do
          %__MODULE__{
            metrics: %{},
            history: %{}
          }
        end
      ...>
        def define_metric(%__MODULE__{metrics: metrics} = adapter, metric_spec, _opts) do
          metric_id = Map.get(metric_spec, :id, "metric_#{System.unique_integer([:positive])}")
          definition = %{
            id: metric_id,
            name: Map.get(metric_spec, :name, "unnamed"),
            type: Map.get(metric_spec, :type, :gauge),
            unit: Map.get(metric_spec, :unit, :count)
          }
          updated_metrics = Map.put(metrics, metric_id, definition)
          adapter = %{adapter | metrics: updated_metrics}
          {:ok, {definition, adapter}}
        end
      ...>
        def compute_metric(%__MODULE__{metrics: metrics, history: history} = adapter, metric_id, _opts) do
          case Map.fetch(metrics, metric_id) do
            {:ok, _metric} ->
              value = %{
                metric_id: metric_id,
                value: :rand.uniform(100),
                timestamp: System.system_time(:millisecond),
                unit: :count
              }
              # Store in history
              metric_history = Map.get(history, metric_id, [])
              updated_history = Map.put(history, metric_id, [value | metric_history])
              adapter = %{adapter | history: updated_history}
              {:ok, {value, adapter}}
            :error ->
              {:error, :metric_not_found}
          end
        end
      ...>
        def metric_history(%__MODULE__{history: history}, metric_id, _opts) do
          case Map.fetch(history, metric_id) do
            {:ok, values} -> {:ok, Enum.reverse(values)}
            :error -> {:ok, []}
          end
        end
      end
      adapter = TestMeasurableAdapter.new()
      metric_spec = %{id: "m1", name: "accuracy", type: :gauge}
      {:ok, {definition, adapter}} = TestMeasurableAdapter.define_metric(adapter, metric_spec, [])
      definition.name
      "accuracy"
      {:ok, {value, adapter}} = TestMeasurableAdapter.compute_metric(adapter, "m1", [])
      is_number(value.value)
      true
      {:ok, history} = TestMeasurableAdapter.metric_history(adapter, "m1", [])
      length(history) > 0
      true

  """

  @type adapter :: term()
  @type metric_id :: String.t()
  @type metric_spec :: %{
          id: String.t(),
          name: String.t(),
          type: metric_type(),
          computation: computation_spec(),
          aggregation: aggregation_type(),
          metadata: map()
        }
  @type metric_definition :: %{
          id: String.t(),
          name: String.t(),
          type: metric_type(),
          unit: String.t(),
          description: String.t(),
          computation: computation_spec(),
          aggregation: aggregation_type(),
          created_at: non_neg_integer()
        }
  @type metric_value :: %{
          metric_id: String.t(),
          value: number() | map(),
          timestamp: non_neg_integer(),
          confidence: float(),
          metadata: map()
        }
  @type metric_type :: :counter | :gauge | :histogram | :summary | :custom
  @type computation_spec :: map() | function()
  @type aggregation_type :: :sum | :avg | :min | :max | :percentile | :custom
  @type opts :: keyword()
  @type error :: term()

  @doc """
  Defines a new custom metric.

  Creates a metric definition with specified computation rules and
  aggregation methods. Once defined, the metric can be computed and
  its history tracked.

  Returns `{:ok, metric_definition}` on success, or `{:error, reason}` on failure.

  ## Metric Specification Fields

  - `:id` - Unique metric identifier
  - `:name` - Human-readable metric name
  - `:type` - Metric type (`:counter`, `:gauge`, `:histogram`, `:summary`, `:custom`)
  - `:computation` - How to compute the metric value
  - `:aggregation` - How to aggregate values (`:sum`, `:avg`, `:min`, `:max`, `:percentile`)
  - `:metadata` - Additional metric configuration

  ## Metric Types

  - `:counter` - Monotonically increasing value
  - `:gauge` - Value that can go up or down
  - `:histogram` - Distribution of values
  - `:summary` - Statistical summary (quantiles, etc.)
  - `:custom` - User-defined metric type

  ## Examples

      adapter = %MyAdapter{}
      metric_spec = %{
        id: "alignment_score",
        name: "Goal Alignment Score",
        type: :gauge,
        computation: %{
          source: :goal_evaluator,
          method: :weighted_average,
          weights: %{goal_1: 0.5, goal_2: 0.3, goal_3: 0.2}
        },
        aggregation: :avg,
        metadata: %{
          unit: "score",
          range: {0.0, 1.0}
        }
      }
      MyAdapter.define_metric(adapter, metric_spec, [])
      {:ok, %{
        id: "alignment_score",
        name: "Goal Alignment Score",
        type: :gauge,
        created_at: 1234567890
      }}

      # Error case: duplicate metric ID
      MyAdapter.define_metric(adapter, metric_spec, [])
      {:error, :metric_already_exists}

      # Histogram metric
      histogram_spec = %{
        id: "response_time",
        name: "Response Time Distribution",
        type: :histogram,
        computation: %{source: :timer, buckets: [10, 50, 100, 500, 1000]},
        aggregation: :percentile
      }
      MyAdapter.define_metric(adapter, histogram_spec, [])
      {:ok, %{type: :histogram}}

  """
  @callback define_metric(adapter(), metric_spec(), opts()) ::
              {:ok, metric_definition()} | {:error, error()}

  @doc """
  Computes the current value of a metric.

  Executes the metric's computation specification and returns the
  current metric value with metadata. This can be an expensive operation
  depending on the metric's computation requirements.

  Returns `{:ok, metric_value}` on success, or `{:error, reason}` on failure.

  ## Metric Value Fields

  - `:metric_id` - ID of the metric
  - `:value` - Computed value (number or structured data)
  - `:timestamp` - When the value was computed
  - `:confidence` - Confidence level of the computation (0.0 to 1.0)
  - `:metadata` - Additional computation metadata

  ## Options

  - `:window` - Time window for computation (e.g., `:last_hour`, `:last_day`)
  - `:sample_size` - Number of samples to use
  - `:aggregation_override` - Override default aggregation method
  - `:filters` - Additional filters to apply during computation

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.compute_metric(adapter, "alignment_score", [])
      {:ok, %{
        metric_id: "alignment_score",
        value: 0.87,
        timestamp: 1234567890,
        confidence: 0.95,
        metadata: %{samples_used: 1000}
      }}

      # Error case: metric not found
      MyAdapter.compute_metric(adapter, "nonexistent", [])
      {:error, :metric_not_found}

      # With time window
      MyAdapter.compute_metric(adapter, "alignment_score", [
        window: {:last_n_hours, 24}
      ])
      {:ok, %{value: 0.85, metadata: %{window: "24h"}}}

      # With custom aggregation
      MyAdapter.compute_metric(adapter, "response_time", [
        aggregation_override: :percentile,
        percentile: 95
      ])
      {:ok, %{value: 245.7, metadata: %{percentile: 95}}}

      # Histogram result
      MyAdapter.compute_metric(adapter, "response_time", [])
      {:ok, %{
        value: %{
          buckets: %{10 => 50, 50 => 200, 100 => 300, 500 => 100, 1000 => 10},
          total_count: 660,
          p50: 75,
          p95: 450,
          p99: 850
        }
      }}

  """
  @callback compute_metric(adapter(), metric_id(), opts()) ::
              {:ok, metric_value()} | {:error, error()}

  @doc """
  Retrieves historical values for a metric.

  Returns a chronologically ordered list of historical metric values.
  This enables trend analysis, anomaly detection, and historical
  performance review.

  Returns `{:ok, [metric_value]}` on success, or `{:error, reason}` on failure.

  ## Options

  - `:limit` - Maximum number of values to return
  - `:offset` - Skip first N values
  - `:start_time` - Filter values after this time
  - `:end_time` - Filter values before this time
  - `:order` - `:asc` or `:desc` (default: `:asc`)
  - `:resolution` - Downsample to resolution (`:minute`, `:hour`, `:day`)

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.metric_history(adapter, "alignment_score", [])
      {:ok, [
        %{
          metric_id: "alignment_score",
          value: 0.85,
          timestamp: 1234567000,
          confidence: 0.93
        },
        %{
          metric_id: "alignment_score",
          value: 0.87,
          timestamp: 1234567100,
          confidence: 0.95
        }
      ]}

      # Error case: metric not found
      MyAdapter.metric_history(adapter, "nonexistent", [])
      {:error, :metric_not_found}

      # With time range
      MyAdapter.metric_history(adapter, "alignment_score", [
        start_time: ~U[2024-01-01 00:00:00Z],
        end_time: ~U[2024-01-31 23:59:59Z]
      ])
      {:ok, [...]}

      # With pagination
      MyAdapter.metric_history(adapter, "alignment_score", [
        limit: 100,
        offset: 200,
        order: :desc
      ])
      {:ok, [...]}

      # With downsampling
      MyAdapter.metric_history(adapter, "alignment_score", [
        resolution: :hour,
        start_time: ~U[2024-01-01 00:00:00Z],
        end_time: ~U[2024-01-07 23:59:59Z]
      ])
      {:ok, [...]}  # One value per hour for 7 days

  """
  @callback metric_history(adapter(), metric_id(), opts()) ::
              {:ok, [metric_value()]} | {:error, error()}

  @optional_callbacks metric_history: 3

  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      metric_id: :string,
      metric_spec: :map,
      metric_definition: :map,
      metric_value: :map,
      metric_type: :atom,
      computation_spec: :term,
      aggregation_type: :atom
    }
  end

  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      max_metrics: 500,
      default_window_size: 1000,
      default_retention_days: 90,
      supported_types: [:counter, :gauge, :histogram, :summary, :custom],
      supported_aggregations: [:sum, :avg, :min, :max, :percentile, :custom],
      async_computation: true,
      cache_ttl_seconds: 60
    }
  end
end
