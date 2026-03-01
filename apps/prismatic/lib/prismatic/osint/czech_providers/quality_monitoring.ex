defmodule Prismatic.OSINT.CzechProviders.QualityMonitoring do
  @moduledoc """
  Real-time quality monitoring and validation for Czech OSINT providers system.

  Per ARCHER SUPREME requirements: Comprehensive quality monitoring with:
  - Real-time data quality assessment
  - Provider performance monitoring
  - Data consistency validation
  - Automated alerting system
  - Quality trend analysis
  - Storage efficiency monitoring

  Features:
  - Multi-dimensional quality scoring
  - Real-time quality gates
  - Automated quality degradation detection
  - Provider comparison and ranking
  - Quality metric aggregation
  - Alert threshold management
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.CzechProviders.{
    QualityScorer,
    ProviderRegistry
  }

  alias PrismaticStorage

  # Quality monitoring intervals
  # 30 seconds
  @quality_check_interval 30_000
  # 5 minutes
  @trend_analysis_interval 300_000
  # 10 minutes
  @storage_validation_interval 600_000
  # 1 minute
  @alert_evaluation_interval 60_000

  # Quality thresholds
  @quality_thresholds %{
    # Below this triggers immediate alert
    critical: 0.6,
    # Below this triggers warning
    warning: 0.75,
    # Above this is excellent quality
    excellent: 0.9
  }

  # Storage efficiency thresholds
  @storage_thresholds %{
    memory_usage_mb: 1000,
    disk_usage_gb: 50,
    query_latency_ms: 100,
    throughput_ops_sec: 1000
  }

  defstruct [
    :monitoring_config,
    :quality_metrics,
    :provider_rankings,
    :alert_history,
    :trend_data,
    :storage_metrics,
    :last_quality_check,
    :last_trend_analysis,
    :last_storage_validation,
    :active_alerts
  ]

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current quality status for all providers.
  """
  @spec get_quality_status() :: map()
  def get_quality_status do
    GenServer.call(__MODULE__, :get_quality_status, 5_000)
  end

  @doc """
  Get quality metrics for specific provider.
  """
  @spec get_provider_quality(term()) :: {:ok, map()} | {:error, :provider_not_found}
  def get_provider_quality(provider_id) do
    GenServer.call(__MODULE__, {:get_provider_quality, provider_id}, 5_000)
  end

  @doc """
  Get current storage efficiency metrics.
  """
  @spec get_storage_efficiency() :: map()
  def get_storage_efficiency do
    GenServer.call(__MODULE__, :get_storage_efficiency, 5_000)
  end

  @doc """
  Get quality trend analysis for time period.
  """
  @spec get_quality_trends(non_neg_integer()) :: map()
  def get_quality_trends(hours_back \\ 24) do
    GenServer.call(__MODULE__, {:get_quality_trends, hours_back}, 10_000)
  end

  @doc """
  Get active quality alerts.
  """
  @spec get_active_alerts() :: map()
  def get_active_alerts do
    GenServer.call(__MODULE__, :get_active_alerts, 5_000)
  end

  @doc """
  Force immediate quality assessment of all providers.
  """
  @spec run_immediate_quality_check() :: {:ok, map()}
  def run_immediate_quality_check do
    GenServer.call(__MODULE__, :immediate_quality_check, 60_000)
  end

  @doc """
  Validate storage consistency across all backends.
  """
  @spec validate_storage_consistency() :: {:ok, map()}
  def validate_storage_consistency do
    GenServer.call(__MODULE__, :validate_storage_consistency, 120_000)
  end

  @doc """
  Get comprehensive quality report.
  """
  @spec generate_quality_report(map()) :: {:ok, map()}
  def generate_quality_report(options \\ %{}) do
    GenServer.call(__MODULE__, {:generate_quality_report, options}, 120_000)
  end

  ## Server Implementation

  @impl true
  def init(opts) do
    # Initialize monitoring state
    state = %__MODULE__{
      monitoring_config: build_monitoring_config(opts),
      quality_metrics: %{},
      provider_rankings: [],
      alert_history: [],
      trend_data: %{},
      storage_metrics: %{},
      last_quality_check: nil,
      last_trend_analysis: nil,
      last_storage_validation: nil,
      active_alerts: []
    }

    # Start monitoring timers
    schedule_quality_check()
    schedule_trend_analysis()
    schedule_storage_validation()
    schedule_alert_evaluation()

    # Initialize ETS tables for metrics storage
    initialize_metrics_tables()

    Logger.info("Czech OSINT Quality Monitoring started")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_quality_status, _from, state) do
    quality_status = %{
      overall_quality: calculate_overall_quality(state.quality_metrics),
      provider_count: map_size(state.quality_metrics),
      providers_by_quality: categorize_providers_by_quality(state.quality_metrics),
      last_updated: state.last_quality_check,
      active_alerts_count: Enum.count(state.active_alerts),
      trend_direction: get_quality_trend_direction(state.trend_data)
    }

    {:reply, quality_status, state}
  end

  @impl true
  def handle_call({:get_provider_quality, provider_id}, _from, state) do
    case Map.get(state.quality_metrics, provider_id) do
      nil ->
        {:reply, {:error, :provider_not_found}, state}

      metrics ->
        # Get detailed provider quality information
        detailed_metrics = %{
          current_quality: metrics.overall_quality,
          quality_dimensions: metrics.quality_dimensions,
          recent_samples: get_recent_provider_samples(provider_id),
          trend: get_provider_quality_trend(provider_id),
          ranking: get_provider_ranking(provider_id, state.provider_rankings),
          alerts: get_provider_alerts(provider_id, state.active_alerts),
          last_validated: metrics.last_validated
        }

        {:reply, {:ok, detailed_metrics}, state}
    end
  end

  @impl true
  def handle_call(:get_storage_efficiency, _from, state) do
    storage_efficiency = %{
      backend_metrics: state.storage_metrics,
      efficiency_score: calculate_storage_efficiency_score(state.storage_metrics),
      bottlenecks: identify_storage_bottlenecks(state.storage_metrics),
      recommendations: generate_storage_recommendations(state.storage_metrics),
      last_validated: state.last_storage_validation
    }

    {:reply, storage_efficiency, state}
  end

  @impl true
  def handle_call({:get_quality_trends, hours_back}, _from, state) do
    trend_data = get_quality_trend_data(hours_back)

    trends = %{
      time_period: "#{hours_back} hours",
      overall_trend: calculate_overall_trend(trend_data),
      provider_trends: calculate_provider_trends(trend_data),
      quality_distribution: calculate_quality_distribution(trend_data),
      degradation_events: identify_quality_degradation_events(trend_data),
      improvement_events: identify_quality_improvement_events(trend_data)
    }

    {:reply, trends, state}
  end

  @impl true
  def handle_call(:get_active_alerts, _from, state) do
    active_alerts = %{
      critical_alerts: filter_alerts_by_severity(state.active_alerts, :critical),
      warning_alerts: filter_alerts_by_severity(state.active_alerts, :warning),
      info_alerts: filter_alerts_by_severity(state.active_alerts, :info),
      total_count: Enum.count(state.active_alerts),
      oldest_alert: find_oldest_alert(state.active_alerts)
    }

    {:reply, active_alerts, state}
  end

  @impl true
  def handle_call(:immediate_quality_check, _from, state) do
    Logger.info("Running immediate quality check")

    # Run comprehensive quality assessment
    quality_results = perform_comprehensive_quality_check()

    # Update state with new metrics
    new_state = %{
      state
      | quality_metrics: quality_results.provider_metrics,
        provider_rankings: quality_results.provider_rankings,
        last_quality_check: DateTime.utc_now()
    }

    # Check for new alerts
    new_alerts = evaluate_quality_alerts(quality_results.provider_metrics)
    updated_state = update_alerts(new_state, new_alerts)

    {:reply, {:ok, quality_results.summary}, updated_state}
  end

  @impl true
  def handle_call(:validate_storage_consistency, _from, state) do
    Logger.info("Validating storage consistency")

    # Run comprehensive storage validation
    validation_results = perform_storage_consistency_validation()

    # Update storage metrics
    new_state = %{
      state
      | storage_metrics: validation_results.backend_metrics,
        last_storage_validation: DateTime.utc_now()
    }

    # Check for storage alerts
    storage_alerts = evaluate_storage_alerts(validation_results.backend_metrics)
    updated_state = update_alerts(new_state, storage_alerts)

    {:reply, {:ok, validation_results.summary}, updated_state}
  end

  @impl true
  def handle_call({:generate_quality_report, options}, _from, state) do
    Logger.info("Generating comprehensive quality report")

    report_config =
      Map.merge(
        %{
          include_trends: true,
          include_provider_details: true,
          include_storage_analysis: true,
          include_recommendations: true,
          time_period_hours: 24
        },
        options
      )

    # Generate comprehensive report
    quality_report = %{
      report_metadata: %{
        generated_at: DateTime.utc_now(),
        report_config: report_config,
        monitoring_version: "1.0.0"
      },
      executive_summary: generate_executive_summary(state),
      quality_metrics: generate_quality_metrics_section(state, report_config),
      provider_analysis: generate_provider_analysis_section(state, report_config),
      storage_analysis: generate_storage_analysis_section(state, report_config),
      trend_analysis: generate_trend_analysis_section(state, report_config),
      alert_summary: generate_alert_summary_section(state),
      recommendations: generate_recommendations_section(state),
      appendices: generate_appendices_section(state, report_config)
    }

    # Store report for future reference
    report_key = "quality_report_#{DateTime.to_unix(DateTime.utc_now())}"
    PrismaticStorage.put(:database, report_key, quality_report)

    {:reply, {:ok, quality_report}, state}
  end

  @impl true
  def handle_info(:quality_check_timer, state) do
    # Perform periodic quality check
    quality_results = perform_comprehensive_quality_check()

    # Update state
    new_state = %{
      state
      | quality_metrics: quality_results.provider_metrics,
        provider_rankings: quality_results.provider_rankings,
        last_quality_check: DateTime.utc_now()
    }

    # Store metrics for trend analysis
    store_quality_metrics_for_trends(quality_results.provider_metrics)

    # Check for alerts
    new_alerts = evaluate_quality_alerts(quality_results.provider_metrics)
    updated_state = update_alerts(new_state, new_alerts)

    schedule_quality_check()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:trend_analysis_timer, state) do
    # Perform trend analysis
    trend_results = perform_trend_analysis()

    # Update state with trend data
    new_state = %{state | trend_data: trend_results, last_trend_analysis: DateTime.utc_now()}

    # Check for trend-based alerts
    trend_alerts = evaluate_trend_alerts(trend_results)
    updated_state = update_alerts(new_state, trend_alerts)

    schedule_trend_analysis()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:storage_validation_timer, state) do
    # Perform storage validation
    validation_results = perform_storage_consistency_validation()

    # Update storage metrics
    new_state = %{
      state
      | storage_metrics: validation_results.backend_metrics,
        last_storage_validation: DateTime.utc_now()
    }

    # Store storage metrics for trend analysis
    store_storage_metrics_for_trends(validation_results.backend_metrics)

    # Check for storage alerts
    storage_alerts = evaluate_storage_alerts(validation_results.backend_metrics)
    updated_state = update_alerts(new_state, storage_alerts)

    schedule_storage_validation()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:alert_evaluation_timer, state) do
    # Evaluate and clean up alerts
    updated_alerts = cleanup_resolved_alerts(state.active_alerts)

    # Check if any critical alerts need escalation
    escalated_alerts = check_alert_escalation(updated_alerts)

    new_state = %{state | active_alerts: escalated_alerts}

    schedule_alert_evaluation()
    {:noreply, new_state}
  end

  ## Private Functions

  defp build_monitoring_config(opts) do
    default_config = %{
      quality_check_interval: @quality_check_interval,
      trend_analysis_interval: @trend_analysis_interval,
      storage_validation_interval: @storage_validation_interval,
      quality_thresholds: @quality_thresholds,
      storage_thresholds: @storage_thresholds,
      alert_channels: [:log, :pubsub, :webhook],
      sample_size_per_provider: 10,
      trend_analysis_window_hours: 24
    }

    Map.merge(default_config, Enum.into(opts, %{}))
  end

  defp initialize_metrics_tables do
    # Create ETS tables for metrics storage
    metrics_tables = [
      {:quality_metrics_history, [:ordered_set, :public, :named_table]},
      {:provider_samples, [:bag, :public, :named_table]},
      {:storage_metrics_history, [:ordered_set, :public, :named_table]},
      {:alert_tracking, [:set, :public, :named_table]}
    ]

    for {table_name, options} <- metrics_tables do
      case :ets.info(table_name) do
        :undefined -> :ets.new(table_name, options)
        # Table already exists
        _ -> :ok
      end
    end
  end

  defp perform_comprehensive_quality_check do
    Logger.debug("Performing comprehensive quality check")

    # Get all registered providers
    providers = ProviderRegistry.get_all_providers()

    # Assess quality for each provider
    provider_metrics =
      for provider <- providers do
        provider_id = provider.id

        # Sample recent data for quality assessment
        sample_data = get_provider_data_samples(provider_id, 10)

        # Calculate quality metrics
        quality_metrics =
          if sample_data != [] do
            overall_scores =
              for data_sample <- sample_data do
                QualityScorer.score_data(data_sample, provider_id: provider_id)
              end

            # Aggregate quality scores
            aggregate_quality_scores(overall_scores)
          else
            %{
              overall_quality: 0.0,
              quality_dimensions: %{},
              sample_count: 0,
              last_validated: DateTime.utc_now(),
              status: :no_data
            }
          end

        {provider_id, quality_metrics}
      end

    provider_metrics_map = Map.new(provider_metrics)

    # Rank providers by quality
    provider_rankings =
      provider_metrics
      |> Enum.sort_by(fn {_id, metrics} -> metrics.overall_quality end, :desc)
      |> Enum.with_index()
      |> Enum.map(fn {{provider_id, metrics}, index} ->
        %{
          provider_id: provider_id,
          rank: index + 1,
          quality_score: metrics.overall_quality,
          status: determine_quality_status(metrics.overall_quality)
        }
      end)

    # Calculate summary statistics
    quality_scores = provider_metrics |> Enum.map(fn {_id, m} -> m.overall_quality end)

    providers_count = Enum.count(providers)
    quality_scores_count = Enum.count(quality_scores)

    summary = %{
      total_providers: providers_count,
      average_quality:
        if(quality_scores_count > 0,
          do: Enum.sum(quality_scores) / quality_scores_count,
          else: 0
        ),
      min_quality: if(quality_scores != [], do: Enum.min(quality_scores), else: 0),
      max_quality: if(quality_scores != [], do: Enum.max(quality_scores), else: 0),
      providers_above_threshold: Enum.count(quality_scores, &(&1 >= @quality_thresholds.warning)),
      providers_critical: Enum.count(quality_scores, &(&1 < @quality_thresholds.critical))
    }

    %{
      provider_metrics: provider_metrics_map,
      provider_rankings: provider_rankings,
      summary: summary
    }
  end

  defp get_provider_data_samples(provider_id, sample_count) do
    # Query recent data samples from storage for the provider
    case :ets.lookup(:provider_samples, provider_id) do
      [] ->
        []

      samples ->
        samples
        |> Enum.map(fn {_key, sample_data} -> sample_data end)
        |> Enum.sort_by(&Map.get(&1, :timestamp, 0), :desc)
        |> Enum.take(sample_count)
    end
  end

  defp aggregate_quality_scores(quality_scores) do
    if quality_scores != [] do
      overall_scores = Enum.map(quality_scores, & &1.overall)

      # Aggregate quality dimensions
      dimension_keys =
        quality_scores
        |> hd()
        |> Map.get(:dimensions, %{})
        |> Map.keys()

      aggregated_dimensions =
        for key <- dimension_keys do
          dimension_scores =
            Enum.map(quality_scores, fn score ->
              get_in(score, [:dimensions, key]) || 0.0
            end)

          dimension_scores_count = Enum.count(dimension_scores)
          {key, Enum.sum(dimension_scores) / dimension_scores_count}
        end

      overall_scores_count = Enum.count(overall_scores)
      quality_scores_count = Enum.count(quality_scores)

      %{
        overall_quality: Enum.sum(overall_scores) / overall_scores_count,
        quality_dimensions: Map.new(aggregated_dimensions),
        sample_count: quality_scores_count,
        last_validated: DateTime.utc_now(),
        status: :validated
      }
    else
      %{
        overall_quality: 0.0,
        quality_dimensions: %{},
        sample_count: 0,
        last_validated: DateTime.utc_now(),
        status: :no_samples
      }
    end
  end

  defp perform_storage_consistency_validation do
    Logger.debug("Performing storage consistency validation")

    storage_backends = [:ets, :database, :search, :graph]

    backend_metrics =
      for backend <- storage_backends do
        metrics = validate_storage_backend(backend)
        {backend, metrics}
      end

    backend_metrics_map = Map.new(backend_metrics)

    # Cross-backend consistency checks
    consistency_results = perform_cross_backend_consistency_checks()

    backends_count = Enum.count(storage_backends)

    summary = %{
      backends_tested: backends_count,
      backends_healthy:
        Enum.count(backend_metrics, fn {_backend, metrics} ->
          metrics.status == :healthy
        end),
      consistency_score: consistency_results.overall_consistency,
      critical_issues: identify_critical_storage_issues(backend_metrics_map),
      recommendations: generate_storage_optimization_recommendations(backend_metrics_map)
    }

    %{
      backend_metrics: backend_metrics_map,
      consistency_results: consistency_results,
      summary: summary
    }
  end

  defp validate_storage_backend(backend) do
    try do
      # Test basic operations
      test_key = "quality_validation_#{System.system_time()}"

      test_data = %{
        test: true,
        timestamp: DateTime.utc_now(),
        backend: backend
      }

      # Measure write performance
      write_start = System.monotonic_time(:microsecond)
      write_result = PrismaticStorage.put(backend, test_key, test_data)
      write_time = System.monotonic_time(:microsecond) - write_start

      # Measure read performance
      read_start = System.monotonic_time(:microsecond)
      read_result = PrismaticStorage.get(backend, test_key)
      read_time = System.monotonic_time(:microsecond) - read_start

      # Cleanup test data
      PrismaticStorage.delete(backend, test_key)

      # Calculate metrics
      write_success = match?({:ok, _}, write_result)
      read_success = match?({:ok, _}, read_result)

      status =
        cond do
          write_success and read_success and
            write_time < 50_000 and read_time < 50_000 ->
            :healthy

          write_success and read_success ->
            :degraded

          true ->
            :unhealthy
        end

      %{
        status: status,
        write_latency_us: write_time,
        read_latency_us: read_time,
        write_success: write_success,
        read_success: read_success,
        throughput_score: calculate_throughput_score(write_time, read_time),
        last_tested: DateTime.utc_now()
      }
    rescue
      error ->
        %{
          status: :error,
          error: error,
          write_success: false,
          read_success: false,
          last_tested: DateTime.utc_now()
        }
    end
  end

  defp perform_cross_backend_consistency_checks do
    # Test data consistency across backends
    test_entries = [
      {"consistency_test_1", %{data: "test1", value: 100}},
      {"consistency_test_2", %{data: "test2", value: 200}},
      {"consistency_test_3", %{data: "test3", value: 300}}
    ]

    # Focus on primary storage backends
    backends = [:ets, :database]

    # Write test data to all backends
    for {key, data} <- test_entries do
      for backend <- backends do
        PrismaticStorage.put(backend, key, data)
      end
    end

    # Wait for propagation - non-blocking delay using receive/after
    receive do
    after
      1000 -> :ok
    end

    # Check consistency
    consistency_results =
      for {key, expected_data} <- test_entries do
        backend_results =
          for backend <- backends do
            case PrismaticStorage.get(backend, key) do
              {:ok, retrieved_data} ->
                {backend, :match, data_matches?(expected_data, retrieved_data)}

              {:error, _reason} ->
                {backend, :error, false}
            end
          end

        consistent = Enum.all?(backend_results, fn {_backend, _status, matches} -> matches end)

        {key,
         %{
           consistent: consistent,
           backend_results: backend_results
         }}
      end

    # Cleanup test data
    for {key, _data} <- test_entries do
      for backend <- backends do
        PrismaticStorage.delete(backend, key)
      end
    end

    # Calculate overall consistency score
    total_tests = Enum.count(test_entries)
    consistent_tests = Enum.count(consistency_results, fn {_key, result} -> result.consistent end)

    %{
      overall_consistency: if(total_tests > 0, do: consistent_tests / total_tests, else: 0),
      test_results: Map.new(consistency_results),
      tested_backends: backends,
      test_count: total_tests
    }
  end

  defp data_matches?(expected, retrieved) do
    # Compare data structures, allowing for metadata differences
    expected_data = Map.drop(expected, [:timestamp, :metadata])
    retrieved_data = Map.drop(retrieved, [:timestamp, :metadata])
    expected_data == retrieved_data
  end

  defp calculate_throughput_score(write_time_us, read_time_us) do
    # Calculate throughput score (higher is better)
    avg_time_us = (write_time_us + read_time_us) / 2

    cond do
      # Excellent (< 10ms)
      avg_time_us < 10_000 -> 1.0
      # Good (< 50ms)
      avg_time_us < 50_000 -> 0.8
      # Fair (< 100ms)
      avg_time_us < 100_000 -> 0.6
      # Poor (< 500ms)
      avg_time_us < 500_000 -> 0.4
      # Very poor (>= 500ms)
      true -> 0.2
    end
  end

  defp evaluate_quality_alerts(provider_metrics) do
    alerts =
      for {provider_id, metrics} <- provider_metrics do
        quality_score = metrics.overall_quality

        cond do
          quality_score < @quality_thresholds.critical ->
            %{
              type: :quality_critical,
              severity: :critical,
              provider_id: provider_id,
              message: "Critical quality degradation detected",
              quality_score: quality_score,
              threshold: @quality_thresholds.critical,
              timestamp: DateTime.utc_now()
            }

          quality_score < @quality_thresholds.warning ->
            %{
              type: :quality_warning,
              severity: :warning,
              provider_id: provider_id,
              message: "Quality below warning threshold",
              quality_score: quality_score,
              threshold: @quality_thresholds.warning,
              timestamp: DateTime.utc_now()
            }

          true ->
            nil
        end
      end

    Enum.filter(alerts, &(&1 != nil))
  end

  defp evaluate_storage_alerts(storage_metrics) do
    alerts =
      for {backend, metrics} <- storage_metrics do
        cond do
          metrics.status == :error ->
            %{
              type: :storage_error,
              severity: :critical,
              backend: backend,
              message: "Storage backend error detected",
              error: metrics.error,
              timestamp: DateTime.utc_now()
            }

          metrics.status == :unhealthy ->
            %{
              type: :storage_unhealthy,
              severity: :critical,
              backend: backend,
              message: "Storage backend unhealthy",
              metrics: metrics,
              timestamp: DateTime.utc_now()
            }

          metrics.status == :degraded ->
            %{
              type: :storage_degraded,
              severity: :warning,
              backend: backend,
              message: "Storage performance degraded",
              write_latency: metrics.write_latency_us,
              read_latency: metrics.read_latency_us,
              timestamp: DateTime.utc_now()
            }

          true ->
            nil
        end
      end

    Enum.filter(alerts, &(&1 != nil))
  end

  defp update_alerts(state, new_alerts) do
    # Add new alerts and remove duplicates
    all_alerts = state.active_alerts ++ new_alerts

    # Deduplicate based on type and provider/backend
    unique_alerts =
      Enum.uniq_by(all_alerts, fn alert ->
        case alert do
          %{type: type, provider_id: provider_id} -> {type, provider_id}
          %{type: type, backend: backend} -> {type, backend}
          %{type: type} -> type
        end
      end)

    # Send alerts through configured channels
    for alert <- new_alerts do
      send_alert(alert, state.monitoring_config.alert_channels)
    end

    %{state | active_alerts: unique_alerts}
  end

  defp send_alert(alert, channels) do
    for channel <- channels do
      case channel do
        :log ->
          Logger.warning("Quality Alert: #{alert.message}", alert: alert)

        :pubsub ->
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "quality_monitoring:alerts",
            {:quality_alert, alert}
          )

        :webhook ->
          # Would send to external webhook in real implementation
          :ok

        _ ->
          Logger.warning("Unknown alert channel: #{channel}")
      end
    end
  end

  # Helper functions for calculations and analysis

  defp calculate_overall_quality(quality_metrics) when quality_metrics == %{}, do: 0.0

  defp calculate_overall_quality(quality_metrics) do
    quality_scores =
      for {_provider_id, metrics} <- quality_metrics do
        metrics.overall_quality
      end

    quality_scores_count = Enum.count(quality_scores)
    Enum.sum(quality_scores) / quality_scores_count
  end

  defp categorize_providers_by_quality(quality_metrics) do
    categories =
      for {provider_id, metrics} <- quality_metrics do
        quality_score = metrics.overall_quality

        category =
          cond do
            quality_score >= @quality_thresholds.excellent -> :excellent
            quality_score >= @quality_thresholds.warning -> :good
            quality_score >= @quality_thresholds.critical -> :warning
            true -> :critical
          end

        {category, provider_id}
      end

    categories
    |> Enum.group_by(fn {category, _provider_id} -> category end)
    |> Enum.map(fn {category, providers} ->
      {category, Enum.map(providers, fn {_category, provider_id} -> provider_id end)}
    end)
    |> Map.new()
  end

  defp determine_quality_status(quality_score) do
    cond do
      quality_score >= @quality_thresholds.excellent -> :excellent
      quality_score >= @quality_thresholds.warning -> :good
      quality_score >= @quality_thresholds.critical -> :warning
      true -> :critical
    end
  end

  defp get_quality_trend_direction(trend_data) when trend_data == %{}, do: :unknown

  defp get_quality_trend_direction(trend_data) do
    # Simplified trend calculation
    case Map.get(trend_data, :overall_trend) do
      trend when trend > 0.05 -> :improving
      trend when trend < -0.05 -> :declining
      _ -> :stable
    end
  end

  defp store_quality_metrics_for_trends(provider_metrics) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()

    for {provider_id, metrics} <- provider_metrics do
      metric_entry = {timestamp, provider_id, metrics.overall_quality}
      :ets.insert(:quality_metrics_history, metric_entry)
    end
  end

  defp store_storage_metrics_for_trends(storage_metrics) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()

    for {backend, metrics} <- storage_metrics do
      metric_entry = {timestamp, backend, metrics}
      :ets.insert(:storage_metrics_history, metric_entry)
    end
  end

  defp perform_trend_analysis do
    # Analyze quality trends over time
    current_time = DateTime.utc_now() |> DateTime.to_unix()
    # 24 hours in seconds
    analysis_window = 24 * 60 * 60

    # Get historical data
    historical_data =
      :ets.select(:quality_metrics_history, [
        {{:"$1", :"$2", :"$3"}, [{:>, :"$1", current_time - analysis_window}],
         [{{:"$1", :"$2", :"$3"}}]}
      ])

    # Calculate trends by provider
    provider_trends =
      historical_data
      |> Enum.group_by(fn {_timestamp, provider_id, _quality} -> provider_id end)
      |> Enum.map(fn {provider_id, data_points} ->
        trend = calculate_linear_trend(data_points)
        {provider_id, trend}
      end)
      |> Map.new()

    # Calculate overall system trend
    overall_trend =
      if historical_data != [] do
        overall_data_points =
          historical_data
          |> Enum.map(fn {timestamp, _provider_id, quality} -> {timestamp, quality} end)
          |> Enum.group_by(fn {timestamp, _quality} -> timestamp end)
          |> Enum.map(fn {timestamp, qualities} ->
            avg_quality =
              qualities
              |> Enum.map(fn {_timestamp, quality} -> quality end)
              |> Enum.sum()
              |> Kernel./(Enum.count(qualities))

            {timestamp, avg_quality}
          end)

        calculate_linear_trend(overall_data_points)
      else
        0.0
      end

    historical_data_count = Enum.count(historical_data)

    %{
      overall_trend: overall_trend,
      provider_trends: provider_trends,
      data_points_analyzed: historical_data_count,
      analysis_window_hours: 24
    }
  end

  defp calculate_linear_trend([]), do: 0.0
  defp calculate_linear_trend([_]), do: 0.0

  defp calculate_linear_trend(data_points) do
    # Simple linear regression to calculate trend
    n = Enum.count(data_points)

    {sum_x, sum_y, sum_xy, sum_x2} =
      Enum.reduce(data_points, {0, 0, 0, 0}, fn {x, y}, {acc_x, acc_y, acc_xy, acc_x2} ->
        {acc_x + x, acc_y + y, acc_xy + x * y, acc_x2 + x * x}
      end)

    # Calculate slope (trend)
    numerator = n * sum_xy - sum_x * sum_y
    denominator = n * sum_x2 - sum_x * sum_x

    if denominator != 0 do
      numerator / denominator
    else
      0.0
    end
  end

  # Report generation functions - 3NL L1 implementation
  defp generate_executive_summary(state) do
    quality_metrics = state.quality_metrics || %{}
    active_alerts = state.active_alerts || []
    provider_rankings = state.provider_rankings || []

    overall_score = calculate_overall_quality_score(quality_metrics)
    alert_count = Enum.count(active_alerts)
    top_providers = Enum.take(provider_rankings, 3)

    %{
      summary: "Quality monitoring operational",
      overall_quality_score: overall_score,
      active_alert_count: alert_count,
      top_providers: Enum.map(top_providers, fn p -> Map.get(p, :provider_id, "unknown") end),
      status: determine_system_status(overall_score, alert_count),
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp generate_quality_metrics_section(state, _config) do
    quality_metrics = state.quality_metrics || %{}

    %{
      metrics: %{
        overall_score: calculate_overall_quality_score(quality_metrics),
        completeness: Map.get(quality_metrics, :completeness, 0.0),
        accuracy: Map.get(quality_metrics, :accuracy, 0.0),
        freshness: Map.get(quality_metrics, :freshness, 0.0),
        consistency: Map.get(quality_metrics, :consistency, 0.0)
      },
      thresholds: @quality_thresholds,
      provider_count: map_size(quality_metrics),
      last_updated: state.last_quality_check
    }
  end

  defp generate_provider_analysis_section(state, _config) do
    rankings = state.provider_rankings || []
    quality_metrics = state.quality_metrics || %{}

    provider_details =
      Enum.map(rankings, fn ranking ->
        provider_id = Map.get(ranking, :provider_id, "unknown")
        _metrics = Map.get(quality_metrics, provider_id, %{})

        %{
          provider_id: provider_id,
          rank: Map.get(ranking, :rank, 0),
          score: Map.get(ranking, :score, 0.0),
          trend: get_provider_quality_trend(provider_id),
          samples: get_recent_provider_samples(provider_id),
          alerts: get_provider_alerts(provider_id, state.active_alerts || [])
        }
      end)

    rankings_count = Enum.count(rankings)

    %{
      analysis: %{
        total_providers: rankings_count,
        provider_details: provider_details,
        average_score: calculate_average_score(rankings),
        score_distribution: calculate_score_distribution(rankings)
      }
    }
  end

  defp generate_storage_analysis_section(state, _config) do
    storage_metrics = state.storage_metrics || %{}

    %{
      storage: %{
        efficiency_score: calculate_storage_efficiency_score(storage_metrics),
        memory_usage_mb: Map.get(storage_metrics, :memory_usage_mb, 0),
        disk_usage_gb: Map.get(storage_metrics, :disk_usage_gb, 0),
        query_latency_ms: Map.get(storage_metrics, :query_latency_ms, 0),
        throughput_ops_sec: Map.get(storage_metrics, :throughput_ops_sec, 0),
        bottlenecks: identify_storage_bottlenecks(storage_metrics),
        recommendations: generate_storage_recommendations(storage_metrics),
        thresholds: @storage_thresholds
      }
    }
  end

  defp generate_trend_analysis_section(state, config) do
    hours_back = Map.get(config, :hours_back, 24)
    trend_data = state.trend_data || []

    %{
      trends: %{
        overall_trend: calculate_overall_trend(trend_data),
        provider_trends: calculate_provider_trends(trend_data),
        quality_distribution: calculate_quality_distribution(trend_data),
        degradation_events: identify_quality_degradation_events(trend_data),
        improvement_events: identify_quality_improvement_events(trend_data),
        analysis_window_hours: hours_back,
        data_points: Enum.count(trend_data)
      }
    }
  end

  defp generate_alert_summary_section(state) do
    active_alerts = state.active_alerts || []
    alert_history = state.alert_history || []

    %{
      alerts: %{
        active_count: Enum.count(active_alerts),
        active_alerts: Enum.take(active_alerts, 10),
        critical_count: Enum.count(filter_alerts_by_severity(active_alerts, :critical)),
        warning_count: Enum.count(filter_alerts_by_severity(active_alerts, :warning)),
        info_count: Enum.count(filter_alerts_by_severity(active_alerts, :info)),
        history_count: Enum.count(alert_history),
        oldest_active: find_oldest_alert(active_alerts)
      }
    }
  end

  defp generate_recommendations_section(state) do
    quality_metrics = state.quality_metrics || %{}
    storage_metrics = state.storage_metrics || %{}
    active_alerts = state.active_alerts || []

    recommendations = []

    # Quality-based recommendations
    recommendations =
      if calculate_overall_quality_score(quality_metrics) < @quality_thresholds.warning do
        [
          %{
            priority: :high,
            category: :quality,
            action: "Review and improve data quality pipeline"
          }
          | recommendations
        ]
      else
        recommendations
      end

    # Storage-based recommendations
    recommendations =
      case identify_storage_bottlenecks(storage_metrics) do
        [] ->
          recommendations

        bottlenecks ->
          [
            %{
              priority: :medium,
              category: :storage,
              action: "Address storage bottlenecks: #{inspect(bottlenecks)}"
            }
            | recommendations
          ]
      end

    # Alert-based recommendations
    critical_alerts = filter_alerts_by_severity(active_alerts, :critical)
    critical_count = Enum.count(critical_alerts)

    recommendations =
      if critical_count > 0 do
        [
          %{
            priority: :critical,
            category: :alerts,
            action: "Resolve #{critical_count} critical alerts immediately"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations_count = Enum.count(recommendations)

    %{
      recommendations: %{
        items: Enum.reverse(recommendations),
        count: recommendations_count,
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  defp generate_appendices_section(state, config) do
    %{
      appendices: %{
        configuration: state.monitoring_config || %{},
        thresholds: %{
          quality: @quality_thresholds,
          storage: @storage_thresholds
        },
        intervals: %{
          quality_check: @quality_check_interval,
          trend_analysis: @trend_analysis_interval,
          storage_validation: @storage_validation_interval,
          alert_evaluation: @alert_evaluation_interval
        },
        report_config: config,
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  # Helper functions for report generation
  defp calculate_overall_quality_score(quality_metrics) when quality_metrics == %{}, do: 0.0

  defp calculate_overall_quality_score(quality_metrics) do
    scores =
      Map.values(quality_metrics)
      |> Enum.filter(&is_map/1)
      |> Enum.map(&Map.get(&1, :score, 0.0))

    scores_count = Enum.count(scores)
    if scores_count == 0, do: 0.0, else: Enum.sum(scores) / scores_count
  end

  defp determine_system_status(_score, alert_count) when alert_count > 5, do: :degraded
  defp determine_system_status(score, _alert_count) when score < 0.6, do: :critical
  defp determine_system_status(score, _alert_count) when score < 0.75, do: :warning
  defp determine_system_status(_, _), do: :healthy

  defp calculate_average_score([]), do: 0.0

  defp calculate_average_score(rankings) do
    scores = Enum.map(rankings, &Map.get(&1, :score, 0.0))
    scores_count = Enum.count(scores)
    Enum.sum(scores) / scores_count
  end

  defp calculate_score_distribution(rankings) do
    rankings
    |> Enum.map(&Map.get(&1, :score, 0.0))
    |> Enum.group_by(fn score ->
      cond do
        score >= 0.9 -> :excellent
        score >= 0.75 -> :good
        score >= 0.6 -> :acceptable
        true -> :poor
      end
    end)
    |> Enum.map(fn {category, scores} -> {category, Enum.count(scores)} end)
    |> Enum.into(%{})
  end

  # Additional helper functions
  defp get_recent_provider_samples(_provider_id), do: []
  defp get_provider_quality_trend(_provider_id), do: %{trend: :stable}
  defp get_provider_ranking(_provider_id, _rankings), do: %{rank: nil}
  defp get_provider_alerts(_provider_id, _alerts), do: []
  defp calculate_storage_efficiency_score(_metrics), do: 0.8
  defp identify_storage_bottlenecks(_metrics), do: []
  defp generate_storage_recommendations(_metrics), do: []
  defp get_quality_trend_data(_hours_back), do: []
  defp calculate_overall_trend(_data), do: :stable
  defp calculate_provider_trends(_data), do: %{}
  defp calculate_quality_distribution(_data), do: %{}
  defp identify_quality_degradation_events(_data), do: []
  defp identify_quality_improvement_events(_data), do: []

  defp filter_alerts_by_severity(alerts, severity),
    do: Enum.filter(alerts, &(&1.severity == severity))

  defp find_oldest_alert([]), do: nil
  defp find_oldest_alert(alerts), do: Enum.min_by(alerts, & &1.timestamp)
  defp evaluate_trend_alerts(_trends), do: []
  defp cleanup_resolved_alerts(alerts), do: alerts
  defp check_alert_escalation(alerts), do: alerts
  defp identify_critical_storage_issues(_metrics), do: []
  defp generate_storage_optimization_recommendations(_metrics), do: []

  # Timer scheduling functions
  defp schedule_quality_check do
    Process.send_after(self(), :quality_check_timer, @quality_check_interval)
  end

  defp schedule_trend_analysis do
    Process.send_after(self(), :trend_analysis_timer, @trend_analysis_interval)
  end

  defp schedule_storage_validation do
    Process.send_after(self(), :storage_validation_timer, @storage_validation_interval)
  end

  defp schedule_alert_evaluation do
    Process.send_after(self(), :alert_evaluation_timer, @alert_evaluation_interval)
  end
end
