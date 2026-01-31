defmodule PrismaticDevtools.DxIntelligenceDashboard do
  @moduledoc """
  Real-time Developer Experience Intelligence Dashboard for the Prismatic Platform.

  Monitors and analyzes developer productivity metrics including:
  - Compilation performance and trends
  - Test execution speeds and flakiness
  - Quality gate performance analysis
  - Git operation latency tracking
  - Development workflow bottlenecks
  - Tool performance optimization opportunities

  Provides actionable intelligence for platform optimization and developer
  experience improvements.

  ## Features

  - Real-time performance monitoring
  - Historical trend analysis
  - Bottleneck identification
  - Performance regression detection
  - Optimization recommendations
  - Developer productivity scoring

  ## Usage

      # Start the dashboard GenServer
      {:ok, _pid} = DxIntelligenceDashboard.start_link([])

      # Record metrics
      DxIntelligenceDashboard.record_compilation_time("prismatic_api", 2500)
      DxIntelligenceDashboard.record_test_run("prismatic_web", 15.2, 42, 0)

      # Get insights
      {:ok, insights} = DxIntelligenceDashboard.get_performance_insights()

  ## Web Interface

  Available at `/dev/dx` when prismatic_web is running.

  """

  use GenServer

  require Logger

  alias __MODULE__.{
    MetricsCollector,
    TrendAnalyzer,
    BottleneckDetector,
    RecommendationEngine
  }

  @type metric_type :: :compilation | :test_run | :quality_gates | :git_operation
  @type metric_data :: %{
    timestamp: DateTime.t(),
    duration_ms: non_neg_integer(),
    app_name: String.t(),
    additional_data: map()
  }

  @type performance_insight :: %{
    category: atom(),
    severity: :info | :warning | :critical,
    message: String.t(),
    recommendation: String.t(),
    metric_data: map()
  }

  # State structure
  defstruct [
    :metrics_ets,
    :trend_analyzer_pid,
    :last_analysis,
    :performance_baselines,
    :alert_thresholds,
    :optimization_opportunities
  ]

  ## Public API

  @doc """
  Starts the DX Intelligence Dashboard GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a compilation time metric.
  """
  @spec record_compilation_time(String.t(), non_neg_integer(), map()) :: :ok
  def record_compilation_time(app_name, duration_ms, additional_data \\ %{}) do
    metric = %{
      type: :compilation,
      app_name: app_name,
      duration_ms: duration_ms,
      timestamp: DateTime.utc_now(),
      additional_data: additional_data
    }

    GenServer.cast(__MODULE__, {:record_metric, metric})
  end

  @doc """
  Records a test run metric.
  """
  @spec record_test_run(String.t(), float(), non_neg_integer(), non_neg_integer(), map()) :: :ok
  def record_test_run(app_name, duration_seconds, total_tests, failed_tests, additional_data \\ %{}) do
    metric = %{
      type: :test_run,
      app_name: app_name,
      duration_ms: round(duration_seconds * 1000),
      total_tests: total_tests,
      failed_tests: failed_tests,
      timestamp: DateTime.utc_now(),
      additional_data: additional_data
    }

    GenServer.cast(__MODULE__, {:record_metric, metric})
  end

  @doc """
  Records quality gates performance.
  """
  @spec record_quality_gates(String.t(), non_neg_integer(), [String.t()], map()) :: :ok
  def record_quality_gates(app_name, duration_ms, failed_gates, additional_data \\ %{}) do
    metric = %{
      type: :quality_gates,
      app_name: app_name,
      duration_ms: duration_ms,
      failed_gates: failed_gates,
      timestamp: DateTime.utc_now(),
      additional_data: additional_data
    }

    GenServer.cast(__MODULE__, {:record_metric, metric})
  end

  @doc """
  Records git operation performance.
  """
  @spec record_git_operation(atom(), non_neg_integer(), map()) :: :ok
  def record_git_operation(operation, duration_ms, additional_data \\ %{}) do
    metric = %{
      type: :git_operation,
      operation: operation,
      duration_ms: duration_ms,
      timestamp: DateTime.utc_now(),
      additional_data: additional_data
    }

    GenServer.cast(__MODULE__, {:record_metric, metric})
  end

  @doc """
  Gets current performance insights and recommendations.
  """
  @spec get_performance_insights() :: {:ok, [performance_insight()]} | {:error, String.t()}
  def get_performance_insights do
    GenServer.call(__MODULE__, :get_performance_insights)
  end

  @doc """
  Gets real-time performance dashboard data.
  """
  @spec get_dashboard_data() :: {:ok, map()} | {:error, String.t()}
  def get_dashboard_data do
    GenServer.call(__MODULE__, :get_dashboard_data)
  end

  @doc """
  Triggers immediate performance analysis.
  """
  @spec analyze_performance() :: {:ok, map()} | {:error, String.t()}
  def analyze_performance do
    GenServer.call(__MODULE__, :analyze_performance, 10_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(_opts) do
    # Create ETS table for metrics storage
    metrics_ets = :ets.new(:dx_metrics, [
      :bag,
      :public,
      :named_table,
      {:read_concurrency, true},
      {:write_concurrency, true}
    ])

    # Start trend analyzer
    {:ok, trend_analyzer_pid} = TrendAnalyzer.start_link([])

    # Load performance baselines
    performance_baselines = load_performance_baselines()

    # Set alert thresholds
    alert_thresholds = %{
      compilation_slow_ms: 5_000,
      test_slow_seconds: 30.0,
      quality_gates_slow_ms: 10_000,
      git_operation_slow_ms: 2_000,
      test_failure_rate_critical: 0.1
    }

    state = %__MODULE__{
      metrics_ets: metrics_ets,
      trend_analyzer_pid: trend_analyzer_pid,
      last_analysis: nil,
      performance_baselines: performance_baselines,
      alert_thresholds: alert_thresholds,
      optimization_opportunities: []
    }

    # Schedule periodic analysis
    schedule_periodic_analysis()

    Logger.info("🎯 DX Intelligence Dashboard started")
    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:record_metric, metric}, state) do
    # Store metric in ETS
    :ets.insert(state.metrics_ets, {metric.type, metric})

    # Send to trend analyzer
    TrendAnalyzer.add_metric(state.trend_analyzer_pid, metric)

    # Check for immediate alerts
    check_immediate_alerts(metric, state)

    {:noreply, state}
  end

  @impl GenServer
  def handle_call(:get_performance_insights, _from, state) do
    insights = generate_performance_insights(state)
    {:reply, {:ok, insights}, state}
  end

  @impl GenServer
  def handle_call(:get_dashboard_data, _from, state) do
    dashboard_data = compile_dashboard_data(state)
    {:reply, {:ok, dashboard_data}, state}
  end

  @impl GenServer
  def handle_call(:analyze_performance, _from, state) do
    analysis_result = perform_comprehensive_analysis(state)
    updated_state = %{state | last_analysis: analysis_result}
    {:reply, {:ok, analysis_result}, updated_state}
  end

  @impl GenServer
  def handle_info(:periodic_analysis, state) do
    # Perform periodic analysis
    analysis_result = perform_comprehensive_analysis(state)
    updated_state = %{state | last_analysis: analysis_result}

    # Schedule next analysis
    schedule_periodic_analysis()

    {:noreply, updated_state}
  end

  ## Private Helper Functions

  @spec load_performance_baselines() :: map()
  defp load_performance_baselines do
    # Load historical baselines or set defaults
    %{
      compilation: %{
        prismatic_api: 1500,    # ms
        prismatic_web: 2000,
        prismatic_core: 800,
        default: 1000
      },
      test_run: %{
        prismatic_api: 5.0,     # seconds
        prismatic_web: 15.0,
        prismatic_core: 3.0,
        default: 5.0
      },
      quality_gates: %{
        default: 3000          # ms
      }
    }
  end

  @spec schedule_periodic_analysis() :: reference()
  defp schedule_periodic_analysis do
    # Analyze every 5 minutes
    Process.send_after(self(), :periodic_analysis, 5 * 60 * 1000)
  end

  @spec check_immediate_alerts(metric_data(), %__MODULE__{}) :: :ok
  defp check_immediate_alerts(metric, state) do
    case metric.type do
      :compilation ->
        if metric.duration_ms > state.alert_thresholds.compilation_slow_ms do
          Logger.warn("🐌 Slow compilation detected: #{metric.app_name} took #{metric.duration_ms}ms")
        end

      :test_run ->
        duration_seconds = metric.duration_ms / 1000
        if duration_seconds > state.alert_thresholds.test_slow_seconds do
          Logger.warn("🐌 Slow test run detected: #{metric.app_name} took #{duration_seconds}s")
        end

        failure_rate = metric.failed_tests / max(metric.total_tests, 1)
        if failure_rate > state.alert_thresholds.test_failure_rate_critical do
          Logger.error("💥 High test failure rate: #{metric.app_name} failed #{metric.failed_tests}/#{metric.total_tests}")
        end

      :quality_gates ->
        if metric.duration_ms > state.alert_thresholds.quality_gates_slow_ms do
          Logger.warn("🐌 Slow quality gates: #{metric.app_name} took #{metric.duration_ms}ms")
        end

      :git_operation ->
        if metric.duration_ms > state.alert_thresholds.git_operation_slow_ms do
          Logger.warn("🐌 Slow git #{metric.operation}: took #{metric.duration_ms}ms")
        end
    end

    :ok
  end

  @spec generate_performance_insights(%__MODULE__{}) :: [performance_insight()]
  defp generate_performance_insights(state) do
    insights = []

    # Compilation insights
    insights = insights ++ analyze_compilation_performance(state)

    # Test execution insights
    insights = insights ++ analyze_test_performance(state)

    # Quality gates insights
    insights = insights ++ analyze_quality_gates_performance(state)

    # Git operation insights
    insights = insights ++ analyze_git_performance(state)

    # Overall productivity insights
    insights = insights ++ analyze_productivity_trends(state)

    insights
  end

  @spec analyze_compilation_performance(%__MODULE__{}) :: [performance_insight()]
  defp analyze_compilation_performance(state) do
    compilation_metrics = :ets.lookup(state.metrics_ets, :compilation)

    if length(compilation_metrics) < 5 do
      []
    else
      # Analyze last 24 hours
      recent_metrics = filter_recent_metrics(compilation_metrics, 24)

      avg_duration = calculate_average_duration(recent_metrics)
      baseline = Map.get(state.performance_baselines.compilation, :default, 1000)

      cond do
        avg_duration > baseline * 2 ->
          [%{
            category: :compilation,
            severity: :critical,
            message: "Compilation performance significantly degraded",
            recommendation: "Check for recent large changes, enable compilation caching, or consider incremental compilation optimizations",
            metric_data: %{avg_duration: avg_duration, baseline: baseline}
          }]

        avg_duration > baseline * 1.5 ->
          [%{
            category: :compilation,
            severity: :warning,
            message: "Compilation performance below baseline",
            recommendation: "Monitor compilation trends, consider dependency optimization",
            metric_data: %{avg_duration: avg_duration, baseline: baseline}
          }]

        true ->
          []
      end
    end
  end

  @spec analyze_test_performance(%__MODULE__{}) :: [performance_insight()]
  defp analyze_test_performance(state) do
    test_metrics = :ets.lookup(state.metrics_ets, :test_run)

    if length(test_metrics) < 3 do
      []
    else
      recent_metrics = filter_recent_metrics(test_metrics, 24)

      avg_duration = calculate_average_duration(recent_metrics) / 1000 # Convert to seconds
      failure_rates = Enum.map(recent_metrics, fn {_, metric} ->
        metric.failed_tests / max(metric.total_tests, 1)
      end)

      avg_failure_rate = Enum.sum(failure_rates) / length(failure_rates)

      insights = []

      # Duration insights
      baseline = Map.get(state.performance_baselines.test_run, :default, 5.0)
      if avg_duration > baseline * 2 do
        insights = insights ++ [%{
          category: :test_performance,
          severity: :warning,
          message: "Test execution time increased significantly",
          recommendation: "Identify slow tests, optimize test setup/teardown, consider parallel execution",
          metric_data: %{avg_duration: avg_duration, baseline: baseline}
        }]
      end

      # Failure rate insights
      if avg_failure_rate > 0.05 do
        insights = insights ++ [%{
          category: :test_reliability,
          severity: :critical,
          message: "High test failure rate detected",
          recommendation: "Investigate flaky tests, improve test stability, fix failing tests",
          metric_data: %{avg_failure_rate: avg_failure_rate}
        }]
      end

      insights
    end
  end

  @spec analyze_quality_gates_performance(%__MODULE__{}) :: [performance_insight()]
  defp analyze_quality_gates_performance(state) do
    quality_metrics = :ets.lookup(state.metrics_ets, :quality_gates)

    if length(quality_metrics) < 3 do
      []
    else
      recent_metrics = filter_recent_metrics(quality_metrics, 24)
      avg_duration = calculate_average_duration(recent_metrics)

      # Analyze failed gates
      all_failed_gates = recent_metrics
      |> Enum.flat_map(fn {_, metric} -> metric.failed_gates end)
      |> Enum.frequencies()

      insights = []

      # Performance insights
      if avg_duration > 5000 do
        insights = insights ++ [%{
          category: :quality_gates,
          severity: :warning,
          message: "Quality gates running slowly",
          recommendation: "Optimize quality gate checks, consider caching, run in parallel",
          metric_data: %{avg_duration: avg_duration}
        }]
      end

      # Frequent failure insights
      frequent_failures = Enum.filter(all_failed_gates, fn {_gate, count} -> count > 2 end)
      if length(frequent_failures) > 0 do
        insights = insights ++ [%{
          category: :quality_gates,
          severity: :warning,
          message: "Recurring quality gate failures",
          recommendation: "Address frequent failures: #{inspect(frequent_failures)}",
          metric_data: %{frequent_failures: frequent_failures}
        }]
      end

      insights
    end
  end

  @spec analyze_git_performance(%__MODULE__{}) :: [performance_insight()]
  defp analyze_git_performance(state) do
    git_metrics = :ets.lookup(state.metrics_ets, :git_operation)

    if length(git_metrics) < 5 do
      []
    else
      recent_metrics = filter_recent_metrics(git_metrics, 24)

      # Group by operation type
      operations = recent_metrics
      |> Enum.group_by(fn {_, metric} -> metric.operation end)

      insights = []

      Enum.each(operations, fn {operation, metrics} ->
        avg_duration = calculate_average_duration(metrics)

        if avg_duration > state.alert_thresholds.git_operation_slow_ms do
          insights = insights ++ [%{
            category: :git_performance,
            severity: :info,
            message: "Git #{operation} operations are slow",
            recommendation: "Check git configuration, consider git LFS for large files",
            metric_data: %{operation: operation, avg_duration: avg_duration}
          }]
        end
      end)

      insights
    end
  end

  @spec analyze_productivity_trends(%__MODULE__{}) :: [performance_insight()]
  defp analyze_productivity_trends(state) do
    # Get trend analysis from TrendAnalyzer
    case TrendAnalyzer.get_productivity_trends(state.trend_analyzer_pid) do
      {:ok, trends} ->
        Enum.flat_map(trends, fn trend ->
          case trend do
            %{type: :declining_productivity, severity: severity} ->
              [%{
                category: :productivity,
                severity: severity,
                message: trend.message,
                recommendation: trend.recommendation,
                metric_data: trend.data
              }]
            _ -> []
          end
        end)

      {:error, _} ->
        []
    end
  end

  @spec compile_dashboard_data(%__MODULE__{}) :: map()
  defp compile_dashboard_data(state) do
    %{
      summary: %{
        total_metrics: :ets.info(state.metrics_ets, :size),
        last_analysis: state.last_analysis,
        alert_count: count_active_alerts(state)
      },
      recent_performance: %{
        compilation: get_recent_performance_stats(:compilation, state),
        test_runs: get_recent_performance_stats(:test_run, state),
        quality_gates: get_recent_performance_stats(:quality_gates, state),
        git_operations: get_recent_performance_stats(:git_operation, state)
      },
      insights: generate_performance_insights(state),
      optimization_opportunities: state.optimization_opportunities
    }
  end

  @spec perform_comprehensive_analysis(%__MODULE__{}) :: map()
  defp perform_comprehensive_analysis(state) do
    Logger.info("🔍 Performing comprehensive DX performance analysis")

    %{
      timestamp: DateTime.utc_now(),
      insights: generate_performance_insights(state),
      bottlenecks: BottleneckDetector.identify_bottlenecks(state.metrics_ets),
      recommendations: RecommendationEngine.generate_recommendations(state.metrics_ets),
      performance_score: calculate_overall_performance_score(state)
    }
  end

  # Helper functions for data processing

  @spec filter_recent_metrics([tuple()], non_neg_integer()) :: [tuple()]
  defp filter_recent_metrics(metrics, hours_back) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -hours_back, :hour)

    Enum.filter(metrics, fn {_, metric} ->
      DateTime.compare(metric.timestamp, cutoff_time) != :lt
    end)
  end

  @spec calculate_average_duration([tuple()]) :: float()
  defp calculate_average_duration(metrics) when length(metrics) > 0 do
    total_duration = Enum.reduce(metrics, 0, fn {_, metric}, acc ->
      acc + metric.duration_ms
    end)

    total_duration / length(metrics)
  end

  defp calculate_average_duration(_), do: 0.0

  @spec get_recent_performance_stats(metric_type(), %__MODULE__{}) :: map()
  defp get_recent_performance_stats(metric_type, state) do
    metrics = :ets.lookup(state.metrics_ets, metric_type)
    recent_metrics = filter_recent_metrics(metrics, 24)

    %{
      count: length(recent_metrics),
      avg_duration: calculate_average_duration(recent_metrics),
      trend: calculate_trend(recent_metrics)
    }
  end

  @spec calculate_trend([tuple()]) :: :improving | :stable | :degrading
  defp calculate_trend(metrics) when length(metrics) < 5, do: :stable

  defp calculate_trend(metrics) do
    # Simple trend calculation: compare first half to second half
    sorted_metrics = Enum.sort_by(metrics, fn {_, metric} -> metric.timestamp end, DateTime)
    mid_point = div(length(sorted_metrics), 2)

    {first_half, second_half} = Enum.split(sorted_metrics, mid_point)

    first_half_avg = calculate_average_duration(first_half)
    second_half_avg = calculate_average_duration(second_half)

    cond do
      second_half_avg < first_half_avg * 0.9 -> :improving
      second_half_avg > first_half_avg * 1.1 -> :degrading
      true -> :stable
    end
  end

  @spec count_active_alerts(%__MODULE__{}) :: non_neg_integer()
  defp count_active_alerts(state) do
    insights = generate_performance_insights(state)
    Enum.count(insights, fn insight -> insight.severity in [:warning, :critical] end)
  end

  @spec calculate_overall_performance_score(%__MODULE__{}) :: non_neg_integer()
  defp calculate_overall_performance_score(state) do
    insights = generate_performance_insights(state)

    # Start with perfect score
    base_score = 100

    # Deduct points for issues
    deductions = Enum.reduce(insights, 0, fn insight, acc ->
      case insight.severity do
        :critical -> acc + 20
        :warning -> acc + 10
        :info -> acc + 5
      end
    end)

    max(0, base_score - deductions)
  end
end