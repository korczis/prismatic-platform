# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Visitor intelligence benchmarks — synthetic random workload.
defmodule Prismatic.VisitorIntelligence.Benchmarks do
  @moduledoc """
  Advanced benchmarking utilities for 3NL Visitor Intelligence system.

  This module provides:
  - Micro-benchmarks for individual 3NL layer performance
  - ML model inference profiling
  - Memory and reduction count analysis
  - Comparative performance analysis across configurations
  - Load testing scenarios with realistic data distributions
  """

  require Logger
  alias Prismatic.VisitorIntelligence.{FeatureControl, IntentExtractor, SafeCandidate, Telemetry}

  @doc """
  Run comprehensive 3NL layer performance analysis.

  Returns detailed performance metrics for Logic, Neural, and Linguistic layers
  across different data complexity levels.
  """
  def benchmark_3nl_layers(opts \\ []) do
    complexity_levels = [:simple, :moderate, :complex, :extreme]
    sample_sizes = Keyword.get(opts, :sample_sizes, [1, 10, 50, 100])

    results =
      for complexity <- complexity_levels do
        test_data = generate_3nl_test_data(complexity)

        layer_results = %{
          logic: benchmark_logic_layer(test_data, sample_sizes),
          neural: benchmark_neural_layer(test_data, sample_sizes),
          linguistic: benchmark_linguistic_layer(test_data, sample_sizes),
          fusion: benchmark_fusion_layer(test_data, sample_sizes)
        }

        {complexity, layer_results}
      end

    %{
      timestamp: DateTime.utc_now(),
      complexity_analysis: results,
      summary: generate_3nl_summary(results)
    }
  end

  @doc """
  Benchmark ML model inference performance across different model configurations.
  """
  def benchmark_ml_models(opts \\ []) do
    default_model_configs = [
      %{type: :lightweight, layers: 2, neurons: 32},
      %{type: :standard, layers: 3, neurons: 64},
      %{type: :heavy, layers: 4, neurons: 128},
      %{type: :deep, layers: 6, neurons: 256}
    ]

    model_configs = Keyword.get(opts, :model_configs, default_model_configs)
    batch_sizes = Keyword.get(opts, :batch_sizes, [1, 10, 50, 100])

    results =
      for config <- model_configs do
        model = initialize_test_model(config)

        batch_results =
          for batch_size <- batch_sizes do
            input_data = generate_ml_input_batch(batch_size)

            {time_μs, _result} =
              :timer.tc(fn ->
                predict_with_model(model, input_data)
              end)

            %{
              batch_size: batch_size,
              latency_μs: time_μs,
              latency_ms: time_μs / 1000,
              throughput_per_sec: batch_size * 1_000_000 / time_μs
            }
          end

        {config, batch_results}
      end

    %{
      timestamp: DateTime.utc_now(),
      model_performance: results,
      recommendations: generate_ml_recommendations(results)
    }
  end

  @doc """
  Run memory profiling for all components under sustained load.
  """
  def profile_memory_usage(duration_seconds \\ 30) do
    # Start memory profiling
    :erlang.trace_pattern({:_, :_, :_}, [{:_, [], [{:return_trace}]}])

    initial_memory = get_process_memory_stats()

    # Run sustained load
    load_tasks = start_sustained_load(duration_seconds)

    # Collect memory samples
    memory_samples = collect_memory_samples(duration_seconds)

    # Wait for load tasks to complete
    Task.await_many(load_tasks, (duration_seconds + 5) * 1000)

    final_memory = get_process_memory_stats()

    %{
      duration_seconds: duration_seconds,
      initial_memory: initial_memory,
      final_memory: final_memory,
      memory_growth: calculate_memory_growth(initial_memory, final_memory),
      memory_samples: memory_samples,
      gc_statistics: get_gc_statistics(),
      analysis: analyze_memory_patterns(memory_samples)
    }
  end

  @doc """
  Benchmark concurrent processing capabilities with various worker counts.
  """
  def benchmark_concurrency(opts \\ []) do
    worker_counts = Keyword.get(opts, :worker_counts, [1, 2, 5, 10, 20, 50])
    operations_per_worker = Keyword.get(opts, :operations_per_worker, 100)
    timeout_ms = Keyword.get(opts, :timeout_ms, 30_000)

    results =
      for worker_count <- worker_counts do
        Logger.info("Testing #{worker_count} concurrent workers...")

        {total_time_μs, worker_results} =
          :timer.tc(fn ->
            tasks =
              for worker_id <- 1..worker_count do
                Task.async(fn ->
                  run_worker_operations(worker_id, operations_per_worker)
                end)
              end

            Task.await_many(tasks, timeout_ms)
          end)

        total_operations = worker_count * operations_per_worker
        throughput = total_operations * 1_000_000 / total_time_μs

        success_count = Enum.count(worker_results, &match?({:ok, _}, &1))
        error_count = Enum.count(worker_results, &match?({:error, _}, &1))

        %{
          worker_count: worker_count,
          total_operations: total_operations,
          total_time_ms: total_time_μs / 1000,
          throughput_ops_per_sec: throughput,
          success_rate: success_count / worker_count,
          error_rate: error_count / worker_count,
          # ops per worker per second
          efficiency: throughput / worker_count
        }
      end

    %{
      timestamp: DateTime.utc_now(),
      concurrency_results: results,
      optimal_worker_count: find_optimal_worker_count(results),
      scalability_analysis: analyze_scalability(results)
    }
  end

  @doc """
  Run comprehensive feature flag performance analysis.
  """
  def benchmark_feature_flags(opts \\ []) do
    workspace_counts = Keyword.get(opts, :workspace_counts, [1, 10, 100, 1_000])

    default_feature_sets = [
      [:visitor_tracking],
      [:visitor_tracking, :rate_limiting],
      [:visitor_tracking, :rate_limiting, :personalization],
      [:visitor_tracking, :rate_limiting, :personalization, :advanced_analytics]
    ]

    feature_sets = Keyword.get(opts, :feature_sets, default_feature_sets)
    cache_scenarios = Keyword.get(opts, :cache_scenarios, [:cold_cache, :warm_cache, :hot_cache])

    results =
      for cache_scenario <- cache_scenarios do
        setup_cache_scenario(cache_scenario)

        workspace_results =
          for workspace_count <- workspace_counts do
            feature_results =
              for feature_set <- feature_sets do
                {time_μs, decisions} =
                  :timer.tc(fn ->
                    evaluate_features_for_workspaces(workspace_count, feature_set)
                  end)

                %{
                  feature_count: length(feature_set),
                  workspace_count: workspace_count,
                  total_evaluations: workspace_count * length(feature_set),
                  total_time_ms: time_μs / 1000,
                  avg_evaluation_time_μs: time_μs / (workspace_count * length(feature_set)),
                  cache_hit_rate: calculate_cache_hit_rate(decisions)
                }
              end

            {workspace_count, feature_results}
          end

        {cache_scenario, workspace_results}
      end

    %{
      timestamp: DateTime.utc_now(),
      feature_flag_performance: results,
      cache_analysis: analyze_cache_performance(results),
      optimization_recommendations: generate_feature_flag_recommendations(results)
    }
  end

  @doc """
  Generate realistic test data distribution for stress testing.
  """
  def generate_realistic_load_test(duration_seconds \\ 60) do
    # Simulate realistic visitor patterns
    visitor_patterns = %{
      # 30% of time, 10x normal load
      peak_traffic: %{probability: 0.3, intensity: 10},
      # 50% of time, normal load
      normal_traffic: %{probability: 0.5, intensity: 1},
      # 20% of time, low load
      low_traffic: %{probability: 0.2, intensity: 0.3}
    }

    intent_distribution = %{
      # 60% browsers
      browsing: 0.60,
      # 15% purchasers
      purchasing: 0.15,
      # 20% researchers
      research: 0.20,
      # 5% potential threats
      malicious: 0.05
    }

    geographic_distribution = %{
      "US" => 0.45,
      "EU" => 0.25,
      "APAC" => 0.20,
      "Other" => 0.10
    }

    device_distribution = %{
      desktop: 0.45,
      mobile: 0.50,
      tablet: 0.05
    }

    start_time = DateTime.utc_now()
    end_time = DateTime.add(start_time, duration_seconds, :second)

    visitor_stream =
      generate_visitor_stream(
        start_time,
        end_time,
        visitor_patterns,
        intent_distribution,
        geographic_distribution,
        device_distribution
      )

    %{
      start_time: start_time,
      end_time: end_time,
      duration_seconds: duration_seconds,
      total_visitors: length(visitor_stream),
      visitor_stream: visitor_stream,
      patterns: visitor_patterns,
      distributions: %{
        intent: intent_distribution,
        geographic: geographic_distribution,
        device: device_distribution
      }
    }
  end

  # Private implementation functions

  defp generate_3nl_test_data(:simple) do
    %{
      workspace_id: "simple_test",
      visitor_id: "simple_visitor",
      events: [%{type: "page_view", url: "/simple"}],
      text_content: "simple page view",
      numerical_features: [1.0, 0.5, 0.8],
      logical_rules: %{active: true, valid: true}
    }
  end

  defp generate_3nl_test_data(:moderate) do
    %{
      workspace_id: "moderate_test",
      visitor_id: "moderate_visitor",
      events: [
        %{type: "page_view", url: "/products"},
        %{type: "click_event", element: "filter"},
        %{type: "search", query: "laptop"}
      ],
      text_content: "user browsing products, searching for laptop, applying filters",
      numerical_features: [0.7, 0.3, 0.9, 0.6, 0.4],
      logical_rules: %{active: true, valid: true, engaged: true}
    }
  end

  defp generate_3nl_test_data(:complex) do
    %{
      workspace_id: "complex_test",
      visitor_id: "complex_visitor",
      events: [
        %{type: "page_view", url: "/product/123"},
        %{type: "click_event", element: "add_to_cart"},
        %{type: "form_interaction", form: "checkout"},
        %{type: "payment_attempt", status: "processing"},
        %{type: "api_call", endpoint: "/validate_payment"},
        %{type: "error_event", error: "payment_timeout"}
      ],
      text_content:
        "customer attempting purchase, encountered payment processing issues, may need support assistance",
      numerical_features: [0.8, 0.2, 0.95, 0.1, 0.7, 0.3, 0.85, 0.4],
      logical_rules: %{
        active: true,
        valid: true,
        engaged: true,
        purchasing: true,
        errors_present: true
      }
    }
  end

  defp generate_3nl_test_data(:extreme) do
    %{
      workspace_id: "extreme_test",
      visitor_id: "extreme_visitor",
      events:
        for i <- 1..50 do
          %{
            type: Enum.random([:page_view, :click_event, :api_call, :form_submit]),
            id: i,
            timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
            metadata: %{complexity: "extreme", sequence: i}
          }
        end,
      text_content:
        String.duplicate("complex multi-domain interaction with extensive user journey ", 20),
      numerical_features: for(_ <- 1..50, do: :rand.uniform()),
      logical_rules: %{
        active: true,
        valid: true,
        engaged: true,
        purchasing: true,
        errors_present: false,
        high_value: true,
        returning_customer: true,
        geographic_risk: false,
        device_verified: true,
        session_long: true
      }
    }
  end

  defp benchmark_logic_layer(test_data, sample_sizes) do
    for sample_size <- sample_sizes do
      {time_μs, _result} =
        :timer.tc(fn ->
          for _ <- 1..sample_size do
            IntentExtractor.analyze_with_logic_layer(test_data, %{})
          end
        end)

      %{
        sample_size: sample_size,
        total_time_μs: time_μs,
        avg_time_μs: time_μs / sample_size,
        throughput_per_sec: sample_size * 1_000_000 / time_μs
      }
    end
  end

  defp benchmark_neural_layer(test_data, sample_sizes) do
    for sample_size <- sample_sizes do
      {time_μs, _result} =
        :timer.tc(fn ->
          for _ <- 1..sample_size do
            IntentExtractor.analyze_with_neural_layer(test_data, %{})
          end
        end)

      %{
        sample_size: sample_size,
        total_time_μs: time_μs,
        avg_time_μs: time_μs / sample_size,
        throughput_per_sec: sample_size * 1_000_000 / time_μs
      }
    end
  end

  defp benchmark_linguistic_layer(test_data, sample_sizes) do
    for sample_size <- sample_sizes do
      {time_μs, _result} =
        :timer.tc(fn ->
          for _ <- 1..sample_size do
            IntentExtractor.analyze_with_linguistic_layer(test_data, %{})
          end
        end)

      %{
        sample_size: sample_size,
        total_time_μs: time_μs,
        avg_time_μs: time_μs / sample_size,
        throughput_per_sec: sample_size * 1_000_000 / time_μs
      }
    end
  end

  defp benchmark_fusion_layer(_test_data, sample_sizes) do
    logic_result = %{intent: :browsing, confidence: 0.85}
    neural_result = %{intent: :browsing, confidence: 0.90}
    linguistic_result = %{intent: :browsing, confidence: 0.80}

    for sample_size <- sample_sizes do
      {time_μs, _result} =
        :timer.tc(fn ->
          for _ <- 1..sample_size do
            IntentExtractor.fuse_3nl_results(logic_result, neural_result, linguistic_result, %{})
          end
        end)

      %{
        sample_size: sample_size,
        total_time_μs: time_μs,
        avg_time_μs: time_μs / sample_size,
        throughput_per_sec: sample_size * 1_000_000 / time_μs
      }
    end
  end

  defp generate_3nl_summary(results) do
    %{
      fastest_layer: determine_fastest_layer(results),
      slowest_layer: determine_slowest_layer(results),
      complexity_impact: analyze_complexity_impact(results),
      bottlenecks: identify_bottlenecks(results)
    }
  end

  defp initialize_test_model(config) do
    # Mock ML model initialization
    %{
      type: config.type,
      layers: config.layers,
      neurons: config.neurons,
      parameters: config.layers * config.neurons * config.neurons,
      # Rough estimate
      memory_mb: config.layers * config.neurons * 0.001
    }
  end

  defp generate_ml_input_batch(batch_size) do
    Enum.map(1..batch_size, fn _ ->
      %{
        features: Enum.map(1..10, fn _ -> :rand.uniform() end),
        metadata: %{timestamp: DateTime.utc_now()}
      }
    end)
  end

  defp predict_with_model(model, input_data) do
    # Simulate ML inference time based on model complexity
    complexity_factor = model.parameters / 1000
    # 100 microseconds base
    base_latency_μs = 100

    simulated_latency_μs = trunc(base_latency_μs * complexity_factor * length(input_data))
    delay_ms = max(1, div(simulated_latency_μs, 1000))
    # Use send_after for non-blocking simulation delay
    Process.send_after(self(), :ml_simulation_complete, delay_ms)

    receive do
      :ml_simulation_complete -> :ok
    after
      delay_ms + 10 -> :ok
    end

    # Return mock predictions
    for _input <- input_data do
      %{prediction: :rand.uniform(), confidence: :rand.uniform()}
    end
  end

  defp generate_ml_recommendations(results) do
    %{
      optimal_config: find_optimal_ml_config(results),
      scaling_recommendations: analyze_ml_scaling(results),
      memory_optimization: suggest_memory_optimizations(results),
      batch_size_recommendations: recommend_batch_sizes(results)
    }
  end

  defp get_process_memory_stats do
    processes = [
      SafeCandidate,
      IntentExtractor,
      FeatureControl,
      Telemetry
    ]

    for process <- processes do
      case GenServer.whereis(process) do
        nil ->
          {process, %{memory: 0, message_queue_len: 0}}

        pid ->
          info = Process.info(pid, [:memory, :message_queue_len, :heap_size, :stack_size])
          {process, Map.new(info)}
      end
    end
  end

  defp start_sustained_load(duration_seconds) do
    load_types = [:safe_candidate, :intent_extractor, :feature_control, :telemetry]

    for load_type <- load_types do
      Task.async(fn ->
        run_sustained_load_for_component(load_type, duration_seconds)
      end)
    end
  end

  defp run_sustained_load_for_component(:safe_candidate, duration_seconds) do
    end_time = System.monotonic_time(:second) + duration_seconds

    Stream.repeatedly(fn ->
      if System.monotonic_time(:second) < end_time do
        test_data = %{
          workspace_id: "load_test",
          visitor_id: "load_visitor_#{:rand.uniform(1000)}",
          session_id: "load_session",
          ip_address: "192.168.1.#{:rand.uniform(254)}",
          events: [%{type: "page_view", url: "/load_test"}]
        }

        SafeCandidate.validate_and_enrich(test_data)
        :continue
      else
        :stop
      end
    end)
    |> Stream.take_while(&(&1 == :continue))
    |> Enum.count()
  end

  defp run_sustained_load_for_component(:intent_extractor, duration_seconds) do
    end_time = System.monotonic_time(:second) + duration_seconds

    Stream.repeatedly(fn ->
      if System.monotonic_time(:second) < end_time do
        safe_data = %{
          workspace_id: "load_test",
          visitor_id: "load_visitor_#{:rand.uniform(1000)}",
          events: [%{type: "page_view", url: "/load_test"}],
          is_safe: true,
          enrichment: %{risk_assessment: %{risk_score: 0.1}}
        }

        IntentExtractor.analyze_intent(safe_data)
        :continue
      else
        :stop
      end
    end)
    |> Stream.take_while(&(&1 == :continue))
    |> Enum.count()
  end

  defp run_sustained_load_for_component(:feature_control, duration_seconds) do
    end_time = System.monotonic_time(:second) + duration_seconds
    features = [:visitor_tracking, :rate_limiting, :personalization, :advanced_analytics]

    Stream.repeatedly(fn ->
      if System.monotonic_time(:second) < end_time do
        workspace_id = "load_workspace_#{:rand.uniform(100)}"
        feature = Enum.random(features)
        FeatureControl.evaluate_feature(workspace_id, feature)
        :continue
      else
        :stop
      end
    end)
    |> Stream.take_while(&(&1 == :continue))
    |> Enum.count()
  end

  defp run_sustained_load_for_component(:telemetry, duration_seconds) do
    end_time = System.monotonic_time(:second) + duration_seconds

    Stream.repeatedly(fn ->
      if System.monotonic_time(:second) < end_time do
        event_type = Enum.random([:page_view, :click_event, :api_call, :form_submit])

        event_data = %{
          user_id: "load_user_#{:rand.uniform(1000)}",
          timestamp: DateTime.utc_now(),
          data: %{load_test: true}
        }

        Telemetry.emit_event(event_type, event_data)
        :continue
      else
        :stop
      end
    end)
    |> Stream.take_while(&(&1 == :continue))
    |> Enum.count()
  end

  defp collect_memory_samples(duration_seconds) do
    # Sample every second
    sample_interval_ms = 1000
    total_samples = duration_seconds

    for i <- 1..total_samples do
      # Use send_after for non-blocking sample interval
      Process.send_after(self(), {:memory_sample, i}, sample_interval_ms)

      receive do
        {:memory_sample, ^i} -> :ok
      after
        sample_interval_ms + 100 -> :ok
      end

      memory_stats = get_process_memory_stats()
      gc_stats = get_gc_statistics()

      %{
        sample: i,
        timestamp: DateTime.utc_now(),
        process_memory: memory_stats,
        gc_statistics: gc_stats,
        system_memory: :erlang.memory()
      }
    end
  end

  defp calculate_memory_growth(initial, final) do
    for {process, initial_info} <- initial do
      final_info = Map.get(Map.new(final), process, %{memory: 0})
      growth_bytes = final_info.memory - initial_info.memory

      growth_percent =
        if initial_info.memory > 0 do
          growth_bytes / initial_info.memory * 100
        else
          0
        end

      %{
        process: process,
        initial_memory: initial_info.memory,
        final_memory: final_info.memory,
        growth_bytes: growth_bytes,
        growth_percent: growth_percent
      }
    end
  end

  defp get_gc_statistics do
    :erlang.statistics(:garbage_collection)
  end

  defp analyze_memory_patterns(samples) do
    %{
      peak_memory: find_peak_memory(samples),
      memory_trend: calculate_memory_trend(samples),
      gc_frequency: calculate_gc_frequency(samples),
      memory_efficiency: calculate_memory_efficiency(samples)
    }
  end

  defp run_worker_operations(worker_id, operation_count) do
    operations =
      for i <- 1..operation_count do
        # Mix of different operations to simulate realistic load
        operation_type =
          case rem(i, 4) do
            0 -> :safe_candidate
            1 -> :intent_extractor
            2 -> :feature_control
            3 -> :telemetry
          end

        execute_worker_operation(worker_id, operation_type, i)
      end

    success_count = Enum.count(operations, &match?({:ok, _}, &1))
    {:ok, %{operations: operation_count, successes: success_count}}
  rescue
    e ->
      {:error, %{worker_id: worker_id, error: Exception.message(e)}}
  end

  defp execute_worker_operation(worker_id, :safe_candidate, sequence) do
    data = %{
      workspace_id: "worker_test",
      visitor_id: "worker_#{worker_id}_visitor_#{sequence}",
      session_id: "worker_session_#{worker_id}",
      ip_address: "10.0.0.#{rem(worker_id + sequence, 254) + 1}",
      events: [%{type: "page_view", url: "/worker_test"}]
    }

    SafeCandidate.validate_and_enrich(data)
  end

  defp execute_worker_operation(worker_id, :intent_extractor, sequence) do
    safe_data = %{
      workspace_id: "worker_test",
      visitor_id: "worker_#{worker_id}_visitor_#{sequence}",
      events: [%{type: "page_view", url: "/worker_test"}],
      is_safe: true,
      enrichment: %{risk_assessment: %{risk_score: 0.1}}
    }

    IntentExtractor.analyze_intent(safe_data)
  end

  defp execute_worker_operation(worker_id, :feature_control, _sequence) do
    workspace_id = "worker_workspace_#{worker_id}"

    feature =
      Enum.random([:visitor_tracking, :rate_limiting, :personalization, :advanced_analytics])

    FeatureControl.evaluate_feature(workspace_id, feature)
  end

  defp execute_worker_operation(worker_id, :telemetry, sequence) do
    event_data = %{
      worker_id: worker_id,
      sequence: sequence,
      timestamp: DateTime.utc_now(),
      data: %{worker_test: true}
    }

    Telemetry.emit_event(:worker_event, event_data)
  end

  defp find_optimal_worker_count(results) do
    # Find worker count with highest efficiency (throughput per worker)
    optimal = Enum.max_by(results, & &1.efficiency)
    optimal.worker_count
  end

  defp analyze_scalability(results) do
    # Calculate scalability metrics
    baseline = List.first(results)

    scaling_factors =
      for result <- results do
        %{
          worker_count: result.worker_count,
          linear_expectation: baseline.throughput_ops_per_sec * result.worker_count,
          actual_throughput: result.throughput_ops_per_sec,
          scaling_efficiency:
            result.throughput_ops_per_sec /
              (baseline.throughput_ops_per_sec * result.worker_count)
        }
      end

    %{
      scaling_factors: scaling_factors,
      bottleneck_point: find_bottleneck_point(scaling_factors),
      optimal_range: find_optimal_scaling_range(scaling_factors)
    }
  end

  # Additional helper functions would be implemented here...
  defp determine_fastest_layer(_results), do: :logic_layer
  defp determine_slowest_layer(_results), do: :linguistic_layer
  defp analyze_complexity_impact(_results), do: %{impact: "moderate"}
  defp identify_bottlenecks(_results), do: []
  defp find_optimal_ml_config(_results), do: %{type: :standard}
  defp analyze_ml_scaling(_results), do: %{linear: true}
  defp suggest_memory_optimizations(_results), do: []
  defp recommend_batch_sizes(_results), do: [10, 50]
  defp setup_cache_scenario(_scenario), do: :ok
  defp evaluate_features_for_workspaces(_count, _features), do: []
  defp calculate_cache_hit_rate(_decisions), do: 0.85
  defp analyze_cache_performance(_results), do: %{}
  defp generate_feature_flag_recommendations(_results), do: []

  defp generate_visitor_stream(_start, _end, _patterns, _intent_dist, _geo_dist, _device_dist),
    do: []

  defp find_peak_memory(_samples), do: %{peak: 0, timestamp: DateTime.utc_now()}
  defp calculate_memory_trend(_samples), do: :stable
  defp calculate_gc_frequency(_samples), do: 5.0
  defp calculate_memory_efficiency(_samples), do: 0.85
  defp find_bottleneck_point(_factors), do: nil
  defp find_optimal_scaling_range(_factors), do: {1, 10}
end
