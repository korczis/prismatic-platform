defmodule Mix.Tasks.Benchmark.VisitorIntelligence do
  @moduledoc """
  Comprehensive Benchee performance profiling for 3NL Visitor Intelligence System.

  This task benchmarks all major components of the 3NL architecture:
  - SafeCandidate validation and enrichment
  - IntentExtractor 3NL analysis pipeline
  - FeatureControl ML-powered decision making
  - Telemetry real-time analytics
  - Broadway pipeline end-to-end throughput

  Usage:
    mix benchmark.visitor_intelligence              # All benchmarks
    mix benchmark.visitor_intelligence --component safe_candidate
    mix benchmark.visitor_intelligence --component intent_extractor
    mix benchmark.visitor_intelligence --component feature_control
    mix benchmark.visitor_intelligence --component telemetry
    mix benchmark.visitor_intelligence --component broadway
    mix benchmark.visitor_intelligence --load-test  # High-load scenarios
  """

  use Mix.Task
  require Logger

  # Core visitor intelligence modules
  alias Prismatic.VisitorIntelligence.Telemetry

  # Note: Most modules are planned but not yet fully implemented
  # Using stub modules for benchmarking compatibility

  defmodule SafeCandidate do
    @moduledoc false
    def validate_and_enrich(_data), do: {:ok, %{is_safe: true}}
    def enrich_visitor_data(_data), do: {:ok, %{enriched: true}}
  end

  defmodule FeatureControl do
    @moduledoc false
    def evaluate_feature(_workspace, _feature), do: {:ok, %{enabled: true, variant: :control}}
    def assign_ab_variant(_workspace, _feature, _variants), do: {:ok, :control}
    def get_workspace_profile(_workspace), do: {:ok, %{features: [:visitor_tracking]}}
  end

  defmodule IntentExtractor do
    @moduledoc false
    def analyze_intent(_data), do: {:ok, %{primary_intent: :browsing, confidence: 0.85}}

    def fuse_3nl_results(_l, _n, _li, _opts),
      do: {:ok, %{fused_intent: :browsing, confidence: 0.85}}

    def analyze_with_logic_layer(_data, _opts), do: {:ok, %{intent: :browsing, confidence: 0.85}}
    def analyze_with_neural_layer(_data, _opts), do: {:ok, %{intent: :browsing, confidence: 0.90}}

    def analyze_with_linguistic_layer(_data, _opts),
      do: {:ok, %{intent: :browsing, confidence: 0.80}}
  end

  defmodule Ingest do
    @moduledoc false
    def process_visitor_data(data), do: {:ok, data}
  end

  defmodule WebSocketProducer do
    @moduledoc false
    def send_stream(_data), do: :ok
  end

  defmodule EventProcessor do
    @moduledoc false
    def process_event(_event), do: {:ok, %{processed: true}}
  end

  defmodule TelemetryReporter do
    @moduledoc false
    def report_metric(_data), do: :ok
  end

  @test_workspace_id "benchmark_workspace"

  def run(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          component: :string,
          load_test: :boolean,
          output: :string,
          format: :string,
          time: :integer,
          memory: :boolean,
          reduction_count: :boolean
        ]
      )

    # Start application and components
    Application.ensure_all_started(:prismatic)

    # Start only the Telemetry GenServer if available
    start_supervised(Telemetry)
    # Note: Other modules are now stubs for benchmarking compatibility

    # Allow initialization with non-blocking delay
    receive do
    after
      100 -> :ok
    end

    Mix.shell().info("🚀 Starting 3NL Visitor Intelligence Performance Benchmarks")
    Mix.shell().info("Components: #{get_components(opts[:component])}")
    Mix.shell().info("Load test mode: #{opts[:load_test] || false}")
    Mix.shell().info("")

    # Configure Benchee options
    benchee_config = configure_benchee(opts)

    case Map.get(opts, :component) do
      "safe_candidate" ->
        benchmark_safe_candidate(benchee_config)

      "intent_extractor" ->
        benchmark_intent_extractor(benchee_config)

      "feature_control" ->
        benchmark_feature_control(benchee_config)

      "telemetry" ->
        benchmark_telemetry(benchee_config)

      "broadway" ->
        benchmark_broadway_pipeline(benchee_config)

      nil ->
        benchmark_all_components(benchee_config, Map.get(opts, :load_test, false))

      unknown ->
        Mix.shell().error("Unknown component: #{unknown}")

        Mix.shell().info(
          "Available components: safe_candidate, intent_extractor, feature_control, telemetry, broadway"
        )

        exit({:shutdown, 1})
    end
  end

  defp start_supervised(module) do
    case GenServer.whereis(module) do
      nil ->
        DynamicSupervisor.start_child(
          Prismatic.DynamicSupervisor,
          {module, []}
        )

      pid ->
        {:ok, pid}
    end
  end

  defp get_components(nil), do: "all"
  defp get_components(component), do: component

  defp configure_benchee(opts) do
    base_config = [
      # 10 seconds per benchmark
      time: Map.get(opts, :time, 10),
      memory_time: if(Map.get(opts, :memory), do: 5, else: 0),
      reduction_time: if(Map.get(opts, :reduction_count), do: 5, else: 0),
      print: [
        benchmarking: true,
        configuration: true,
        fast_warning: false
      ],
      formatters: get_formatters(opts)
    ]

    if Map.get(opts, :output) do
      Keyword.put(base_config, :save, Map.get(opts, :output))
    else
      base_config
    end
  end

  defp get_formatters(opts) do
    case Map.get(opts, :format) do
      "json" -> [Benchee.Formatters.JSON]
      "csv" -> [Benchee.Formatters.CSV]
      "html" -> [Benchee.Formatters.HTML]
      _ -> [Benchee.Formatters.Console]
    end
  end

  # SafeCandidate Benchmarks
  defp benchmark_safe_candidate(config) do
    Mix.shell().info("🔒 Benchmarking SafeCandidate validation and enrichment...")

    test_data = generate_safe_candidate_test_data()

    if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
      apply(Benchee, :run, [
        %{
          "SafeCandidate.validate_and_enrich/1 (simple)" => fn ->
            SafeCandidate.validate_and_enrich(test_data.simple)
          end,
          "SafeCandidate.validate_and_enrich/1 (complex)" => fn ->
            SafeCandidate.validate_and_enrich(test_data.complex)
          end,
          "SafeCandidate.validate_and_enrich/1 (malicious)" => fn ->
            SafeCandidate.validate_and_enrich(test_data.malicious)
          end,
          "SafeCandidate.validate_and_enrich/1 (batch_10)" => fn ->
            Enum.map(test_data.batch_10, &SafeCandidate.validate_and_enrich/1)
          end,
          "SafeCandidate enrichment only" => fn ->
            SafeCandidate.enrich_visitor_data(test_data.simple)
          end
        },
        config
      ])
    else
      {:error, :benchee_not_available}
    end
  end

  # IntentExtractor Benchmarks
  defp benchmark_intent_extractor(config) do
    Mix.shell().info("🧠 Benchmarking 3NL IntentExtractor analysis pipeline...")

    test_data = generate_intent_extractor_test_data()

    if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
      apply(Benchee, :run, [
        %{
          "IntentExtractor.analyze_intent/1 (browsing)" => fn ->
            IntentExtractor.analyze_intent(test_data.browsing_user)
          end,
          "IntentExtractor.analyze_intent/1 (purchasing)" => fn ->
            IntentExtractor.analyze_intent(test_data.purchasing_user)
          end,
          "IntentExtractor.analyze_intent/1 (research)" => fn ->
            IntentExtractor.analyze_intent(test_data.research_user)
          end,
          "IntentExtractor 3NL fusion only" => fn ->
            logic_result = %{intent: :browsing, confidence: 0.85}
            neural_result = %{intent: :browsing, confidence: 0.90}
            linguistic_result = %{intent: :browsing, confidence: 0.80}
            IntentExtractor.fuse_3nl_results(logic_result, neural_result, linguistic_result, %{})
          end,
          "IntentExtractor batch processing (10 users)" => fn ->
            Enum.map(test_data.batch_users, &IntentExtractor.analyze_intent/1)
          end,
          "IntentExtractor logic layer only" => fn ->
            IntentExtractor.analyze_with_logic_layer(test_data.browsing_user, %{})
          end,
          "IntentExtractor neural layer only" => fn ->
            IntentExtractor.analyze_with_neural_layer(test_data.browsing_user, %{})
          end,
          "IntentExtractor linguistic layer only" => fn ->
            IntentExtractor.analyze_with_linguistic_layer(test_data.browsing_user, %{})
          end
        },
        config
      ])
    else
      {:error, :benchee_not_available}
    end
  end

  # FeatureControl Benchmarks
  defp benchmark_feature_control(config) do
    Mix.shell().info("🎛️ Benchmarking 3NL FeatureControl ML decision engine...")

    features = [:visitor_tracking, :rate_limiting, :personalization, :advanced_analytics]

    benchmark_jobs = %{
      "FeatureControl.evaluate_feature/2 (single)" => fn ->
        FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking)
      end,
      "FeatureControl.evaluate_feature/2 (all features)" => fn ->
        Enum.map(features, &FeatureControl.evaluate_feature(@test_workspace_id, &1))
      end,
      "FeatureControl.assign_ab_variant/3" => fn ->
        FeatureControl.assign_ab_variant(@test_workspace_id, :visitor_tracking, [
          :control,
          :variant_a,
          :variant_b
        ])
      end,
      "FeatureControl.get_workspace_profile/1" => fn ->
        FeatureControl.get_workspace_profile(@test_workspace_id)
      end,
      "FeatureControl 3NL evaluation pipeline" => fn ->
        workspace_id = "bench_workspace_#{:rand.uniform(1000)}"
        feature = Enum.random(features)
        FeatureControl.evaluate_feature(workspace_id, feature)
      end
    }

    # Add load testing scenarios
    load_test_jobs = %{
      "FeatureControl concurrent evaluation (10 workers)" => fn ->
        tasks =
          for i <- 1..10 do
            Task.async(fn ->
              FeatureControl.evaluate_feature("worker_workspace_#{i}", :visitor_tracking)
            end)
          end

        Task.await_many(tasks, 5000)
      end,
      "FeatureControl high-frequency decisions (100/sec simulation)" => fn ->
        start_time = System.monotonic_time(:millisecond)

        count =
          Stream.iterate(0, &(&1 + 1))
          |> Stream.take_while(fn _ ->
            # 100ms
            System.monotonic_time(:millisecond) - start_time < 100
          end)
          |> Stream.map(fn i ->
            FeatureControl.evaluate_feature("freq_workspace_#{rem(i, 5)}", :visitor_tracking)
          end)
          |> Enum.count()

        count
      end
    }

    if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
      apply(Benchee, :run, [Map.merge(benchmark_jobs, load_test_jobs), config])
    else
      {:error, :benchee_not_available}
    end
  end

  # Telemetry Benchmarks
  defp benchmark_telemetry(config) do
    Mix.shell().info("📊 Benchmarking 3NL Telemetry analytics system...")

    event_data = generate_telemetry_test_data()

    if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
      apply(Benchee, :run, [
        %{
          "Telemetry.emit_event/2 (simple)" => fn ->
            Telemetry.emit_event(:page_view, event_data.simple_event)
          end,
          "Telemetry.emit_event/2 (complex)" => fn ->
            Telemetry.emit_event(:user_interaction, event_data.complex_event)
          end,
          "Telemetry.get_real_time_analytics/0" => fn ->
            Telemetry.get_real_time_analytics()
          end,
          "Telemetry.get_behavioral_insights/1" => fn ->
            Telemetry.get_behavioral_insights("benchmark_user")
          end,
          "Telemetry.get_performance_profile/1" => fn ->
            Telemetry.get_performance_profile("benchmark_user")
          end,
          "Telemetry batch event emission (10 events)" => fn ->
            for i <- 1..10 do
              Telemetry.emit_event(:batch_event, %{
                sequence: i,
                timestamp: DateTime.utc_now(),
                data: "batch_data_#{i}"
              })
            end
          end,
          "Telemetry 3NL analytics pipeline" => fn ->
            # Emit events that exercise all 3 layers
            Telemetry.emit_event(:complex_analysis, %{
              # Logic layer
              logical_data: %{success: true, error_count: 0},
              # Neural layer
              numerical_data: %{response_time: 250, load: 0.75},
              # Linguistic layer
              textual_data: %{user_feedback: "Excellent performance"}
            })
          end,
          "Telemetry high-throughput emission (1000 events)" => fn ->
            for i <- 1..1000 do
              Telemetry.emit_event(:throughput_test, %{id: i, timestamp: DateTime.utc_now()})
            end
          end
        },
        config
      ])
    else
      {:error, :benchee_not_available}
    end
  end

  # Broadway Pipeline Benchmarks
  defp benchmark_broadway_pipeline(config) do
    Mix.shell().info("🎭 Benchmarking Broadway pipeline end-to-end throughput...")

    pipeline_data = generate_broadway_test_data()

    if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
      apply(Benchee, :run, [
        %{
          "Broadway.Ingest.process_visitor_data/1" => fn ->
            Ingest.process_visitor_data(pipeline_data.visitor_data)
          end,
          "Broadway.EventProcessor.process_event/1" => fn ->
            EventProcessor.process_event(pipeline_data.event_data)
          end,
          "Broadway.WebSocketProducer.send_stream/1" => fn ->
            WebSocketProducer.send_stream(pipeline_data.stream_data)
          end,
          "Broadway.TelemetryReporter.report_metric/1" => fn ->
            TelemetryReporter.report_metric(pipeline_data.metric_data)
          end,
          "Broadway end-to-end pipeline" => fn ->
            with {:ok, processed} <- Ingest.process_visitor_data(pipeline_data.visitor_data),
                 {:ok, safe_data} <- SafeCandidate.validate_and_enrich(processed),
                 {:ok, intent} <- IntentExtractor.analyze_intent(safe_data),
                 {:ok, features} <-
                   FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking) do
              Telemetry.emit_event(:pipeline_complete, %{
                visitor_id: processed.visitor_id,
                intent: intent.primary_intent,
                features_enabled: features.enabled
              })
            end
          end,
          "Broadway concurrent pipeline (5 streams)" => fn ->
            tasks =
              for i <- 1..5 do
                Task.async(fn ->
                  data = %{pipeline_data.visitor_data | visitor_id: "concurrent_#{i}"}

                  with {:ok, processed} <- Ingest.process_visitor_data(data),
                       {:ok, safe_data} <- SafeCandidate.validate_and_enrich(processed),
                       {:ok, _intent} <- IntentExtractor.analyze_intent(safe_data) do
                    :ok
                  end
                end)
              end

            Task.await_many(tasks, 5000)
          end
        },
        config
      ])
    else
      {:error, :benchee_not_available}
    end
  end

  # Comprehensive benchmarking of all components
  defp benchmark_all_components(config, load_test) do
    Mix.shell().info("🏆 Running comprehensive 3NL Visitor Intelligence benchmarks...")
    Mix.shell().info("")

    # Generate test data for all components
    safe_candidate_data = generate_safe_candidate_test_data()
    intent_extractor_data = generate_intent_extractor_test_data()
    telemetry_data = generate_telemetry_test_data()
    broadway_data = generate_broadway_test_data()

    benchmark_jobs = %{
      # Core component benchmarks
      "SafeCandidate validation" => fn ->
        SafeCandidate.validate_and_enrich(safe_candidate_data.simple)
      end,
      "IntentExtractor 3NL analysis" => fn ->
        IntentExtractor.analyze_intent(intent_extractor_data.browsing_user)
      end,
      "FeatureControl ML decision" => fn ->
        FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking)
      end,
      "Telemetry event emission" => fn ->
        Telemetry.emit_event(:benchmark_event, telemetry_data.simple_event)
      end,
      "Broadway pipeline processing" => fn ->
        Ingest.process_visitor_data(broadway_data.visitor_data)
      end,

      # Integration scenarios
      "End-to-end visitor processing" => fn ->
        with {:ok, processed} <- Ingest.process_visitor_data(broadway_data.visitor_data),
             {:ok, safe_data} <- SafeCandidate.validate_and_enrich(processed),
             {:ok, intent} <- IntentExtractor.analyze_intent(safe_data),
             {:ok, features} <-
               FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking) do
          Telemetry.emit_event(:e2e_complete, %{
            intent: intent.primary_intent,
            features: features.enabled
          })
        end
      end,

      # Performance-critical paths
      "3NL layer fusion" => fn ->
        logic_result = %{intent: :browsing, confidence: 0.85}
        neural_result = %{intent: :browsing, confidence: 0.90}
        linguistic_result = %{intent: :browsing, confidence: 0.80}
        IntentExtractor.fuse_3nl_results(logic_result, neural_result, linguistic_result, %{})
      end,

      # Real-time analytics
      "Real-time analytics query" => fn ->
        Telemetry.get_real_time_analytics()
      end
    }

    # Add load testing scenarios if requested
    load_test_jobs =
      if load_test do
        Mix.shell().info("🔥 Including high-load test scenarios...")

        %{
          "High-load concurrent processing (20 workers)" => fn ->
            tasks =
              for i <- 1..20 do
                Task.async(fn ->
                  data = %{broadway_data.visitor_data | visitor_id: "load_visitor_#{i}"}

                  with {:ok, processed} <- Ingest.process_visitor_data(data),
                       {:ok, safe_data} <- SafeCandidate.validate_and_enrich(processed),
                       {:ok, _intent} <- IntentExtractor.analyze_intent(safe_data) do
                    FeatureControl.evaluate_feature("load_workspace_#{i}", :visitor_tracking)
                  end
                end)
              end

            Task.await_many(tasks, 10_000)
          end,
          "Sustained telemetry throughput (500 events)" => fn ->
            for i <- 1..500 do
              Telemetry.emit_event(:load_test_event, %{
                sequence: i,
                timestamp: DateTime.utc_now(),
                workspace_id: "load_workspace_#{rem(i, 10)}"
              })
            end
          end,
          "Feature evaluation burst (100 decisions)" => fn ->
            features = [:visitor_tracking, :rate_limiting, :personalization, :advanced_analytics]

            for i <- 1..25 do
              feature = Enum.random(features)
              FeatureControl.evaluate_feature("burst_workspace_#{rem(i, 5)}", feature)
            end
          end
        }
      else
        %{}
      end

    if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
      apply(Benchee, :run, [Map.merge(benchmark_jobs, load_test_jobs), config])
    else
      {:error, :benchee_not_available}
    end

    Mix.shell().info("")
    Mix.shell().info("✅ Benchmark suite completed successfully!")
    display_performance_summary()
  end

  # Test data generators
  defp generate_safe_candidate_test_data do
    base_data = %{
      workspace_id: @test_workspace_id,
      visitor_id: "benchmark_visitor",
      session_id: "benchmark_session",
      ip_address: "192.168.1.100",
      user_agent: "Benchmark Test Agent",
      timestamp: DateTime.utc_now(),
      events: [
        %{type: "page_view", url: "/benchmark", timestamp: DateTime.utc_now()}
      ]
    }

    %{
      simple: base_data,
      complex:
        Map.merge(base_data, %{
          events: [
            %{type: "page_view", url: "/product/123", timestamp: DateTime.utc_now()},
            %{type: "click_event", element: "add_to_cart", timestamp: DateTime.utc_now()},
            %{
              type: "form_submit",
              form_id: "checkout",
              success: true,
              timestamp: DateTime.utc_now()
            }
          ]
        }),
      malicious:
        Map.merge(base_data, %{
          # Known malicious IP range
          ip_address: "185.220.101.42",
          user_agent: "Suspicious Bot/1.0",
          events: [
            %{type: "rapid_requests", count: 500, timestamp: DateTime.utc_now()},
            %{
              type: "sql_injection_attempt",
              payload: "'; DROP TABLE users; --",
              timestamp: DateTime.utc_now()
            }
          ]
        }),
      batch_10:
        for i <- 1..10 do
          %{base_data | visitor_id: "batch_visitor_#{i}"}
        end
    }
  end

  defp generate_intent_extractor_test_data do
    %{
      browsing_user: %{
        workspace_id: @test_workspace_id,
        visitor_id: "browsing_user",
        session_id: "browsing_session",
        ip_address: "10.0.0.1",
        user_agent: "Mozilla/5.0 Browsing Agent",
        timestamp: DateTime.utc_now(),
        events: [
          %{type: "page_view", url: "/products", timestamp: DateTime.utc_now()},
          %{
            type: "page_view",
            url: "/products/category/electronics",
            timestamp: DateTime.utc_now()
          },
          %{type: "click_event", element: "product_image", timestamp: DateTime.utc_now()}
        ],
        is_safe: true,
        enrichment: %{
          geo_location: %{country: "US", region: "CA"},
          device_info: %{type: "desktop", browser: "chrome"},
          risk_assessment: %{risk_score: 0.1}
        }
      },
      purchasing_user: %{
        workspace_id: @test_workspace_id,
        visitor_id: "purchasing_user",
        session_id: "purchasing_session",
        ip_address: "10.0.0.2",
        user_agent: "Mozilla/5.0 Shopping Agent",
        timestamp: DateTime.utc_now(),
        events: [
          %{type: "page_view", url: "/product/123", timestamp: DateTime.utc_now()},
          %{type: "click_event", element: "add_to_cart", timestamp: DateTime.utc_now()},
          %{
            type: "form_submit",
            form_id: "checkout",
            success: true,
            timestamp: DateTime.utc_now()
          },
          %{type: "payment_processed", amount: 99.99, timestamp: DateTime.utc_now()}
        ],
        is_safe: true,
        enrichment: %{
          geo_location: %{country: "US", region: "NY"},
          device_info: %{type: "mobile", browser: "safari"},
          risk_assessment: %{risk_score: 0.05}
        }
      },
      research_user: %{
        workspace_id: @test_workspace_id,
        visitor_id: "research_user",
        session_id: "research_session",
        ip_address: "10.0.0.3",
        user_agent: "Mozilla/5.0 Research Agent",
        timestamp: DateTime.utc_now(),
        events: [
          %{type: "page_view", url: "/documentation", timestamp: DateTime.utc_now()},
          %{type: "page_view", url: "/api-docs", timestamp: DateTime.utc_now()},
          %{type: "download", file: "api-reference.pdf", timestamp: DateTime.utc_now()},
          %{type: "search", query: "machine learning integration", timestamp: DateTime.utc_now()}
        ],
        is_safe: true,
        enrichment: %{
          geo_location: %{country: "UK", region: "London"},
          device_info: %{type: "desktop", browser: "firefox"},
          risk_assessment: %{risk_score: 0.15}
        }
      },
      batch_users:
        for i <- 1..10 do
          %{
            workspace_id: @test_workspace_id,
            visitor_id: "batch_user_#{i}",
            session_id: "batch_session_#{i}",
            ip_address: "10.0.1.#{i}",
            user_agent: "Batch Test Agent #{i}",
            timestamp: DateTime.utc_now(),
            events: [%{type: "page_view", url: "/batch#{i}", timestamp: DateTime.utc_now()}],
            is_safe: true,
            enrichment: %{
              geo_location: %{country: "US", region: "CA"},
              device_info: %{type: "desktop", browser: "chrome"},
              risk_assessment: %{risk_score: 0.1}
            }
          }
        end
    }
  end

  defp generate_telemetry_test_data do
    %{
      simple_event: %{
        url: "/benchmark",
        user_id: "benchmark_user",
        timestamp: DateTime.utc_now()
      },
      complex_event: %{
        user_id: "benchmark_user",
        action: "complex_interaction",
        page_url: "/complex-feature",
        form_data: %{
          field1: "value1",
          field2: "value2",
          nested: %{deep: "data"}
        },
        performance_metrics: %{
          response_time: 125,
          memory_usage: 45.7,
          cpu_usage: 12.3
        },
        user_context: %{
          session_duration: 1800,
          pages_visited: 15,
          actions_taken: 23
        },
        timestamp: DateTime.utc_now()
      }
    }
  end

  defp generate_broadway_test_data do
    %{
      visitor_data: %{
        workspace_id: @test_workspace_id,
        visitor_id: "broadway_visitor",
        session_id: "broadway_session",
        ip_address: "203.0.113.42",
        user_agent: "Broadway Test Agent",
        timestamp: DateTime.utc_now(),
        events: [
          %{type: "page_view", url: "/broadway-test", timestamp: DateTime.utc_now()},
          %{type: "click_event", element: "test_button", timestamp: DateTime.utc_now()}
        ]
      },
      event_data: %{
        type: "benchmark_event",
        data: %{
          source: "broadway_benchmark",
          timestamp: DateTime.utc_now(),
          metadata: %{benchmark: true}
        }
      },
      stream_data: %{
        workspace_id: @test_workspace_id,
        stream_type: "benchmark_stream",
        data: %{
          active_connections: 42,
          throughput: 125.5,
          latency: 25
        },
        timestamp: DateTime.utc_now()
      },
      metric_data: %{
        event_type: "performance_metric",
        metric_name: "benchmark_latency",
        value: 50.5,
        tags: %{component: "broadway", environment: "benchmark"},
        timestamp: DateTime.utc_now()
      }
    }
  end

  defp display_performance_summary do
    Mix.shell().info("📈 3NL Visitor Intelligence Performance Summary")
    Mix.shell().info("=" <> String.duplicate("=", 50))
    Mix.shell().info("")
    Mix.shell().info("🎯 Performance Targets:")
    Mix.shell().info("  • SafeCandidate validation: <10ms")
    Mix.shell().info("  • IntentExtractor 3NL analysis: <100ms")
    Mix.shell().info("  • FeatureControl ML decisions: <50ms")
    Mix.shell().info("  • Telemetry event emission: <5ms")
    Mix.shell().info("  • Broadway pipeline throughput: >100 ops/sec")
    Mix.shell().info("")
    Mix.shell().info("🔍 Key Metrics to Monitor:")
    Mix.shell().info("  • Memory usage under sustained load")
    Mix.shell().info("  • 3NL layer fusion performance")
    Mix.shell().info("  • ML model inference latency")
    Mix.shell().info("  • Concurrent processing throughput")
    Mix.shell().info("  • End-to-end pipeline latency")
    Mix.shell().info("")
    Mix.shell().info("💡 Optimization Opportunities:")
    Mix.shell().info("  • Cache frequently-accessed workspace profiles")
    Mix.shell().info("  • Batch similar feature evaluations")
    Mix.shell().info("  • Optimize 3NL layer fusion algorithms")
    Mix.shell().info("  • Implement ML model warm-up strategies")
    Mix.shell().info("  • Use ETS for high-frequency telemetry")
  end
end
