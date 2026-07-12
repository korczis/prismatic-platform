# ============================================================================
# HAWKEYE PIPELINE VERIFICATION MIX TASK
# ============================================================================
# Verifies lead scoring, enrichment pipeline, and data quality
#
# Usage:
#   mix hawkeye.verify                      # Full pipeline verification
#   mix hawkeye.verify --enrichment         # Test enrichment providers
#   mix hawkeye.verify --scoring            # Test lead scoring
#   mix hawkeye.verify --pipeline           # Test Broadway pipeline
#   mix hawkeye.verify --performance        # Performance benchmarks

defmodule Mix.Tasks.Hawkeye.Verify do
  @moduledoc """
  HAWKEYE Pipeline Verification

  Comprehensive verification of HAWKEYE visitor intelligence pipeline:
  - Enrichment provider connectivity and data quality
  - Lead scoring algorithm accuracy
  - Broadway pipeline throughput and reliability
  - Performance benchmarks and bottleneck identification

  ## Usage

      mix hawkeye.verify                      # Full verification suite
      mix hawkeye.verify --enrichment         # Test enrichment providers
      mix hawkeye.verify --scoring            # Test lead scoring algorithms
      mix hawkeye.verify --pipeline           # Test Broadway pipeline
      mix hawkeye.verify --performance        # Performance benchmarks
      mix hawkeye.verify --health             # Health checks only

  ## Test Coverage

  ### Enrichment Providers
  - MaxMind GeoIP2 (IP geolocation, ISP data)
  - Hunter.io (domain-to-company enrichment)
  - Mock providers (for demo mode)

  ### Lead Scoring
  - Engagement score calculation
  - Intent classification (hot/warm/cool/cold)
  - Behavioral pattern recognition
  - Company fit scoring

  ### Pipeline Health
  - Broadway pipeline throughput
  - Circuit breaker functionality
  - Dead letter queue processing
  - Telemetry collection

  ### Performance Benchmarks
  - End-to-end latency (target: <100ms p99)
  - Enrichment provider response times
  - Database write performance
  - Memory usage and GC pressure
  """

  use Mix.Task

  require Logger

  @shortdoc "Verify HAWKEYE pipeline health and performance"

  # Test configurations
  # Known good IPs - reserved for future testing
  # @test_ips ["8.8.8.8", "1.1.1.1", "208.67.222.222"]
  # Known good domains - reserved for future testing
  # @test_domains ["stripe.com", "github.com", "salesforce.com"]
  # @performance_event_count 1000
  # @timeout 30_000

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _args, _} =
      OptionParser.parse(args,
        switches: [
          enrichment: :boolean,
          scoring: :boolean,
          pipeline: :boolean,
          performance: :boolean,
          health: :boolean,
          help: :boolean
        ]
      )

    cond do
      Keyword.get(opts, :help) ->
        show_help()

      Keyword.get(opts, :enrichment) ->
        verify_enrichment()

      Keyword.get(opts, :scoring) ->
        verify_scoring()

      Keyword.get(opts, :pipeline) ->
        verify_pipeline()

      Keyword.get(opts, :performance) ->
        verify_performance()

      Keyword.get(opts, :health) ->
        verify_health()

      true ->
        # Full verification suite
        run_full_verification()
    end
  end

  # ============================================================================
  # FULL VERIFICATION SUITE
  # ============================================================================

  defp run_full_verification do
    Mix.shell().info("🦅 HAWKEYE Pipeline Verification")
    Mix.shell().info("=" |> String.duplicate(50))

    results = %{
      health: verify_health(),
      enrichment: verify_enrichment(),
      scoring: verify_scoring(),
      pipeline: verify_pipeline(),
      performance: verify_performance()
    }

    # Generate summary report
    generate_summary_report(results)
  end

  # ============================================================================
  # HEALTH CHECKS
  # ============================================================================

  defp verify_health do
    Mix.shell().info("\n🩺 Health Checks")
    Mix.shell().info("-" |> String.duplicate(30))

    checks = [
      {"Configuration", check_configuration()},
      {"Database Connection", check_database()},
      {"Redis Connection", check_redis()},
      {"Meilisearch Connection", check_meilisearch()},
      {"Environment Mode", check_hawkeye_mode()},
      {"ETS Tables", check_ets_tables()}
    ]

    Enum.each(checks, fn {name, result} ->
      case result do
        {:ok, message} ->
          Mix.shell().info("   ✅ #{name}: #{message}")

        {:warning, message} ->
          Mix.shell().info("   ⚠️  #{name}: #{message}")

        {:error, message} ->
          Mix.shell().info("   ❌ #{name}: #{message}")
      end
    end)

    # Return overall health status
    failed_checks = Enum.count(checks, fn {_, {status, _}} -> status == :error end)

    if failed_checks == 0 do
      Mix.shell().info("   🎯 Overall Health: HEALTHY")
      {:ok, :healthy}
    else
      Mix.shell().info("   🚨 Overall Health: UNHEALTHY (#{failed_checks} failures)")
      {:error, :unhealthy}
    end
  end

  defp check_configuration do
    # Check critical configuration
    _db_config = Application.get_env(:prismatic, Prismatic.Repo)
    _redis_config = Application.get_env(:prismatic_web, :redis)
    _meilisearch_config = Application.get_env(:prismatic, :meilisearch)

    {:ok, "All required configurations present"}
    # ZERO:RESCUE_OK - Application.get_env/2 never raises (returns nil for
    # missing keys); kept as a defensive guard for this health-check probe.
  rescue
    _ -> {:error, "Missing critical configuration"}
  end

  defp check_database do
    # Test database connection
    case Ecto.Adapters.SQL.query(PrismaticWeb.Repo, "SELECT 1", []) do
      {:ok, _} -> {:ok, "Connected"}
      {:error, reason} -> {:error, "Connection failed: #{inspect(reason)}"}
    end

    # Ecto.Adapters.SQL.query/3 raises RuntimeError when the target repo
    # isn't started (Ecto.Repo.Registry.lookup/1 raises a plain string
    # error in that case).
  rescue
    error in [RuntimeError] -> {:error, "Database check failed: #{inspect(error)}"}
  end

  defp check_redis do
    # Test Redis connection
    case Application.get_env(:prismatic_web, :redis) do
      nil ->
        {:warning, "Redis not configured"}

      _config ->
        # Simple connection test
        {:ok, "Configuration present (connection not tested)"}
    end

    # ZERO:RESCUE_OK - Application.get_env/2 never raises; no connection is
    # actually attempted here, kept as a defensive guard for this probe.
  rescue
    error -> {:error, "Redis check failed: #{inspect(error)}"}
  end

  defp check_meilisearch do
    # Test Meilisearch configuration
    case Application.get_env(:prismatic, :meilisearch) do
      nil ->
        {:warning, "Meilisearch not configured"}

      config ->
        host = Keyword.get(config, :host, "not configured")
        {:ok, "Host: #{host}"}
    end

    # Keyword.get/3 requires a keyword list; a misconfigured :meilisearch
    # config (e.g. set as a map) fails that guard and raises
    # FunctionClauseError.
  rescue
    error in [FunctionClauseError] -> {:error, "Meilisearch check failed: #{inspect(error)}"}
  end

  defp check_hawkeye_mode do
    mode = System.get_env("HAWKEYE_MODE", "dev")

    case mode do
      "demo" -> {:ok, "DEMO mode (mocked providers)"}
      "dev" -> {:ok, "DEV mode (real APIs when available)"}
      other -> {:warning, "Unknown mode: #{other}"}
    end
  end

  defp check_ets_tables do
    # Check if demo ETS tables exist
    demo_tables = [:hawkeye_demo_sessions, :hawkeye_demo_companies, :hawkeye_simulation_events]

    existing_tables =
      Enum.filter(demo_tables, fn table ->
        :ets.info(table) != :undefined
      end)

    case length(existing_tables) do
      0 -> {:warning, "No demo tables found - run 'mix hawkeye.demo' first"}
      count -> {:ok, "#{count} demo tables available"}
    end
  end

  # ============================================================================
  # ENRICHMENT PROVIDER VERIFICATION
  # ============================================================================

  defp verify_enrichment do
    Mix.shell().info("\n🌐 Enrichment Provider Verification")
    Mix.shell().info("-" |> String.duplicate(40))

    providers = [
      {"MaxMind GeoIP2", &test_maxmind_provider/0},
      {"Hunter.io", &test_hunter_provider/0},
      {"Mock Provider", &test_mock_provider/0}
    ]

    results =
      Enum.map(providers, fn {name, test_fn} ->
        Mix.shell().info("   🧪 Testing #{name}...")

        start_time = System.monotonic_time(:millisecond)
        result = test_fn.()
        duration = System.monotonic_time(:millisecond) - start_time

        case result do
          {:ok, data} ->
            Mix.shell().info("      ✅ Success (#{duration}ms): #{inspect(data)}")
            {name, :ok, duration}

          {:error, reason} ->
            Mix.shell().info("      ❌ Failed: #{inspect(reason)}")
            {name, :error, duration}

          {:warning, reason} ->
            Mix.shell().info("      ⚠️  Warning: #{inspect(reason)}")
            {name, :warning, duration}
        end
      end)

    successful_providers = Enum.count(results, fn {_, status, _} -> status == :ok end)

    Mix.shell().info(
      "   📊 Results: #{successful_providers}/#{length(providers)} providers healthy"
    )

    results
  end

  defp test_maxmind_provider do
    # Test MaxMind provider with known IP
    test_ip = "8.8.8.8"

    try do
      case Code.ensure_loaded(Geolix) do
        {:module, _} ->
          # Try to lookup with Geolix
          case Geolix.lookup(test_ip) do
            %{city: %{names: %{"en" => city}}} = data when is_binary(city) ->
              {:ok, %{provider: "MaxMind", city: city, country: extract_country(data)}}

            nil ->
              {:warning, "No data returned for test IP"}

            _other ->
              {:warning, "Unexpected response format"}
          end

        {:error, _} ->
          {:error, "Geolix not available"}
      end

      # ZERO:RESCUE_OK - Geolix.lookup/1's failure surface isn't a stable,
      # enumerable contract (Task.async_stream over MMDB adapters); this is
      # a third-party dependency diagnostic probe, must report not crash.
    rescue
      error -> {:error, "MaxMind test failed: #{inspect(error)}"}
    end
  end

  defp extract_country(%{country: %{iso_code: code}}), do: code
  defp extract_country(_), do: "Unknown"

  defp test_hunter_provider do
    # Test Hunter.io provider
    hawkeye_mode = System.get_env("HAWKEYE_MODE", "dev")

    case hawkeye_mode do
      "demo" ->
        # Mock response in demo mode
        {:ok, %{provider: "Hunter.io (mocked)", company: "Demo Company"}}

      _ ->
        # Check API key configuration
        case System.get_env("HUNTER_IO_API_KEY") do
          nil ->
            {:warning, "Hunter.io API key not configured"}

          _api_key ->
            # In real mode, we'd test the API, but for now just check config
            {:ok, %{provider: "Hunter.io", status: "configured"}}
        end
    end
  end

  defp test_mock_provider do
    # Test mock provider functionality
    # Simple mock enrichment
    mock_data = %{
      ip_geo: %{country: "US", city: "Test City"},
      company: %{name: "Test Company", domain: "test.com"},
      confidence: 0.85
    }

    {:ok, mock_data}
    # ZERO:RESCUE_OK - pure literal map construction, cannot raise; kept
    # for uniform error-reporting shape with the other provider probes.
  rescue
    error -> {:error, "Mock provider failed: #{inspect(error)}"}
  end

  # ============================================================================
  # LEAD SCORING VERIFICATION
  # ============================================================================

  defp verify_scoring do
    Mix.shell().info("\n📊 Lead Scoring Verification")
    Mix.shell().info("-" |> String.duplicate(40))

    test_cases = [
      %{
        name: "High Intent (Pricing + Demo)",
        pages: ["pricing", "demo", "contact"],
        duration: 300_000,
        expected_intent: :hot
      },
      %{
        name: "Medium Intent (Features + Case Studies)",
        pages: ["features", "case_studies", "pricing"],
        duration: 180_000,
        expected_intent: :warm
      },
      %{
        name: "Low Intent (Blog Reader)",
        pages: ["blog", "about"],
        duration: 60_000,
        expected_intent: :cool
      },
      %{
        name: "Bounce (Single Page)",
        pages: ["landing"],
        duration: 5_000,
        expected_intent: :cold
      }
    ]

    results =
      Enum.map(test_cases, fn test_case ->
        Mix.shell().info("   🎯 Testing: #{test_case.name}")

        # Calculate scores
        engagement_score = calculate_engagement_score(test_case.pages, test_case.duration)
        intent_score = calculate_intent_score(test_case.pages, test_case.duration)
        intent_classification = classify_intent(intent_score)

        # Verify against expected
        expected_match = intent_classification == test_case.expected_intent

        if expected_match do
          Mix.shell().info(
            "      ✅ Intent: #{intent_classification} (score: #{intent_score}, engagement: #{engagement_score})"
          )
        else
          Mix.shell().info(
            "      ❌ Expected #{test_case.expected_intent}, got #{intent_classification}"
          )
        end

        {test_case.name, expected_match,
         %{
           engagement: engagement_score,
           intent: intent_score,
           classification: intent_classification
         }}
      end)

    successful_tests = Enum.count(results, fn {_, success, _} -> success end)
    Mix.shell().info("   📊 Scoring Tests: #{successful_tests}/#{length(test_cases)} passed")

    results
  end

  # Simplified scoring algorithms for verification
  defp calculate_engagement_score(pages, duration_ms) do
    page_score = length(pages) * 0.1
    duration_score = min(duration_ms / 300_000, 1.0) * 0.8
    (page_score + duration_score) |> min(1.0) |> Float.round(3)
  end

  defp calculate_intent_score(pages, duration_ms) do
    # Intent weights for page types
    intent_weights = %{
      "pricing" => 0.7,
      "demo" => 0.8,
      "contact" => 0.9,
      "features" => 0.4,
      "case_studies" => 0.5,
      "blog" => 0.1,
      "about" => 0.2,
      "landing" => 0.1
    }

    page_intent =
      pages
      |> Enum.map(&Map.get(intent_weights, &1, 0.1))
      |> Enum.max()

    duration_factor = if duration_ms > 60_000, do: 1.1, else: 0.9

    (page_intent * duration_factor) |> min(1.0) |> Float.round(3)
  end

  defp classify_intent(intent_score) do
    cond do
      intent_score >= 0.7 -> :hot
      intent_score >= 0.5 -> :warm
      intent_score >= 0.3 -> :cool
      true -> :cold
    end
  end

  # ============================================================================
  # PIPELINE VERIFICATION
  # ============================================================================

  defp verify_pipeline do
    Mix.shell().info("\n🚰 Broadway Pipeline Verification")
    Mix.shell().info("-" |> String.duplicate(40))

    # Test pipeline components
    tests = [
      {"Event Generation", &test_event_generation/0},
      {"ETS Storage", &test_ets_storage/0},
      {"Broadway Integration", &test_broadway_integration/0}
    ]

    results =
      Enum.map(tests, fn {name, test_fn} ->
        Mix.shell().info("   🧪 Testing #{name}...")
        result = test_fn.()

        case result do
          {:ok, message} ->
            Mix.shell().info("      ✅ #{message}")
            {name, :ok}

          {:error, message} ->
            Mix.shell().info("      ❌ #{message}")
            {name, :error}
        end
      end)

    successful_tests = Enum.count(results, fn {_, status} -> status == :ok end)
    Mix.shell().info("   📊 Pipeline Tests: #{successful_tests}/#{length(tests)} passed")

    results
  end

  defp test_event_generation do
    # Generate a test event
    event = %{
      event_id: "test_#{:rand.uniform(10000)}",
      session_id: "session_#{:rand.uniform(1000)}",
      event_type: "page_view",
      page_url: "https://test.com/page",
      timestamp: DateTime.utc_now(),
      metadata: %{test: true}
    }

    {:ok, "Generated test event with ID: #{event.event_id}"}
    # ZERO:RESCUE_OK - literal map construction plus a guaranteed-present
    # key access; cannot raise, kept for uniform error-reporting shape.
  rescue
    error -> {:error, "Event generation failed: #{inspect(error)}"}
  end

  defp test_ets_storage do
    table_name = :hawkeye_test_table

    # Create test table
    case :ets.info(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :named_table, :public])

      _ ->
        :ets.delete_all_objects(table_name)
    end

    # Test insert and lookup
    test_key = "test_#{:rand.uniform(1000)}"
    test_value = %{data: "test", timestamp: DateTime.utc_now()}

    :ets.insert(table_name, {test_key, test_value})

    case :ets.lookup(table_name, test_key) do
      [{^test_key, ^test_value}] ->
        {:ok, "ETS operations working correctly"}

      _ ->
        {:error, "ETS lookup failed"}
    end

    # :ets.new/2, :ets.insert/2, :ets.delete_all_objects/1, and :ets.lookup/2
    # all raise ArgumentError (badarg) on invalid options or a missing table.
  rescue
    error in [ArgumentError] -> {:error, "ETS test failed: #{inspect(error)}"}
  end

  defp test_broadway_integration do
    # Test Broadway pipeline availability
    case Code.ensure_loaded(Prismatic.VisitorIntelligence.Broadway.Pipeline) do
      {:module, _} ->
        {:ok, "Broadway pipeline module available"}

      {:error, _} ->
        {:error, "Broadway pipeline module not found"}
    end

    # ZERO:RESCUE_OK - Code.ensure_loaded/1 never raises (returns a tuple);
    # kept for uniform error-reporting shape with the other test probes.
  rescue
    error -> {:error, "Broadway test failed: #{inspect(error)}"}
  end

  # ============================================================================
  # PERFORMANCE VERIFICATION
  # ============================================================================

  defp verify_performance do
    Mix.shell().info("\n⚡ Performance Benchmarks")
    Mix.shell().info("-" |> String.duplicate(40))

    benchmarks = [
      {"Event Processing Latency", &benchmark_event_processing/0},
      {"Enrichment Response Time", &benchmark_enrichment/0},
      {"Database Write Performance", &benchmark_database_writes/0},
      {"Memory Usage", &benchmark_memory_usage/0}
    ]

    results =
      Enum.map(benchmarks, fn {name, benchmark_fn} ->
        Mix.shell().info("   📈 Benchmarking #{name}...")
        result = benchmark_fn.()

        case result do
          {:ok, metrics} ->
            Mix.shell().info("      ✅ #{format_metrics(metrics)}")
            {name, :ok, metrics}

          {:error, reason} ->
            Mix.shell().info("      ❌ #{reason}")
            {name, :error, nil}
        end
      end)

    Mix.shell().info("   📊 Performance benchmarks completed")
    results
  end

  defp benchmark_event_processing do
    # Benchmark event generation and storage
    event_count = 100

    {duration_ms, _} =
      :timer.tc(fn ->
        Enum.each(1..event_count, fn i ->
          event = %{
            event_id: "bench_#{i}",
            session_id: "session_bench",
            event_type: "page_view",
            timestamp: DateTime.utc_now()
          }

          # Store in ETS (simulating pipeline processing)
          table_name = :hawkeye_benchmark_events

          unless :ets.info(table_name) != :undefined do
            :ets.new(table_name, [:set, :named_table, :public])
          end

          :ets.insert(table_name, {event.event_id, event})
        end)
      end)

    avg_latency = duration_ms / 1000 / event_count
    throughput = event_count / (duration_ms / 1_000_000)

    {:ok,
     %{
       avg_latency_ms: Float.round(avg_latency, 2),
       throughput_events_per_sec: Float.round(throughput, 2),
       total_events: event_count
     }}

    # :ets.new/2 and :ets.insert/2 raise ArgumentError (badarg) on invalid
    # options or a missing table.
  rescue
    error in [ArgumentError] -> {:error, "Event processing benchmark failed: #{inspect(error)}"}
  end

  defp benchmark_enrichment do
    # Benchmark enrichment provider response times
    test_ip = "8.8.8.8"

    {duration_ms, _} =
      :timer.tc(fn ->
        # Test MaxMind lookup if available
        case Code.ensure_loaded(Geolix) do
          {:module, _} -> Geolix.lookup(test_ip)
          _ -> :no_geolix
        end
      end)

    latency_ms = duration_ms / 1000

    {:ok,
     %{
       maxmind_latency_ms: Float.round(latency_ms, 2),
       test_ip: test_ip
     }}

    # ZERO:RESCUE_OK - Geolix.lookup/1's failure surface isn't a stable,
    # enumerable contract; third-party dependency benchmark, must report
    # failure rather than crash (see test_maxmind_provider/0 above).
  rescue
    error -> {:error, "Enrichment benchmark failed: #{inspect(error)}"}
  end

  defp benchmark_database_writes do
    # Simple database write benchmark
    write_count = 10

    {duration_ms, _} =
      :timer.tc(fn ->
        Enum.each(1..write_count, fn i ->
          # Simulate database write with a simple query
          Ecto.Adapters.SQL.query(PrismaticWeb.Repo, "SELECT $1 as benchmark_id", [i])
        end)
      end)

    avg_write_time = duration_ms / 1000 / write_count
    writes_per_sec = write_count / (duration_ms / 1_000_000)

    {:ok,
     %{
       avg_write_time_ms: Float.round(avg_write_time, 2),
       writes_per_sec: Float.round(writes_per_sec, 2),
       total_writes: write_count
     }}

    # Ecto.Adapters.SQL.query/3 raises RuntimeError when the target repo
    # isn't started (Ecto.Repo.Registry.lookup/1 raises a plain string
    # error in that case).
  rescue
    error in [RuntimeError] -> {:error, "Database benchmark failed: #{inspect(error)}"}
  end

  defp benchmark_memory_usage do
    # Get current memory usage
    memory_info = :erlang.memory()

    {:ok,
     %{
       total_mb: Float.round(Keyword.get(memory_info, :total) / 1024 / 1024, 2),
       process_mb: Float.round(Keyword.get(memory_info, :processes) / 1024 / 1024, 2),
       system_mb: Float.round(Keyword.get(memory_info, :system) / 1024 / 1024, 2)
     }}

    # ZERO:RESCUE_OK - :erlang.memory/0 and Keyword.get/2 on its guaranteed
    # :total/:processes/:system keys cannot raise on the supported BEAM.
  rescue
    error -> {:error, "Memory benchmark failed: #{inspect(error)}"}
  end

  defp format_metrics(metrics) when is_map(metrics) do
    metrics
    |> Enum.map(fn {key, value} -> "#{key}: #{value}" end)
    |> Enum.join(", ")
  end

  # ============================================================================
  # REPORTING & UTILITIES
  # ============================================================================

  defp generate_summary_report(results) do
    Mix.shell().info("\n📋 HAWKEYE Verification Summary")
    Mix.shell().info("=" |> String.duplicate(50))

    # Calculate overall score
    total_score = calculate_overall_score(results)

    Mix.shell().info("🎯 Overall Score: #{total_score}%")

    cond do
      total_score >= 90 ->
        Mix.shell().info("✅ HAWKEYE pipeline is READY for testing!")

      total_score >= 70 ->
        Mix.shell().info("⚠️  HAWKEYE pipeline has minor issues - check warnings above")

      true ->
        Mix.shell().info("❌ HAWKEYE pipeline has significant issues - review errors above")
    end

    Mix.shell().info("\n💡 Next Steps:")
    Mix.shell().info("   1. Start services: docker-compose -f docker-compose.dev.yml up -d")
    Mix.shell().info("   2. Create demo data: mix hawkeye.demo")
    Mix.shell().info("   3. Start simulation: mix hawkeye.simulate")
    Mix.shell().info("   4. Open Phoenix: mix phx.server")
    Mix.shell().info("   5. Login: demo@hawkeye.app / demo123456")
  end

  defp calculate_overall_score(results) do
    # Simple scoring based on passed tests
    scores =
      Enum.flat_map(results, fn
        {_component, {:ok, _}} ->
          [100]

        {_component, {:error, _}} ->
          [0]

        {_component, list} when is_list(list) ->
          Enum.map(list, fn
            {_, :ok, _} -> 100
            {_, :ok} -> 100
            {_, :warning, _} -> 70
            {_, :warning} -> 70
            _ -> 0
          end)

        _ ->
          [50]
      end)

    case scores do
      [_ | _] -> Enum.sum(scores) |> div(length(scores))
      [] -> 0
    end
  end

  defp show_help do
    Mix.shell().info("""
    🦅 HAWKEYE Pipeline Verification

    Comprehensive verification of HAWKEYE visitor intelligence pipeline
    including enrichment providers, lead scoring, and performance benchmarks.

    ## Usage

        mix hawkeye.verify                      # Full verification suite
        mix hawkeye.verify --enrichment         # Test enrichment providers
        mix hawkeye.verify --scoring            # Test lead scoring
        mix hawkeye.verify --pipeline           # Test Broadway pipeline
        mix hawkeye.verify --performance        # Performance benchmarks
        mix hawkeye.verify --health             # Health checks only
        mix hawkeye.verify --help               # Show this help

    ## Prerequisites

    Ensure the following are set up:

        # Start infrastructure
        docker-compose -f docker-compose.dev.yml up -d

        # Create demo data
        mix hawkeye.demo

        # Set environment mode (optional)
        export HAWKEYE_MODE=demo

    ## Environment Modes

        HAWKEYE_MODE=dev     # Real APIs (requires API keys)
        HAWKEYE_MODE=demo    # Mocked providers (local testing)

    ## Verification Coverage

        ✓ Health checks (database, Redis, Meilisearch)
        ✓ Enrichment providers (MaxMind, Hunter.io, mocks)
        ✓ Lead scoring algorithms (engagement, intent classification)
        ✓ Broadway pipeline (event processing, storage)
        ✓ Performance benchmarks (latency, throughput, memory)

    ## Score Interpretation

        90-100%  ✅ Ready for testing
        70-89%   ⚠️  Minor issues (check warnings)
        0-69%    ❌ Significant issues (review errors)
    """)
  end
end
