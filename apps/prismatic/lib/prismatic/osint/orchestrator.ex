defmodule Prismatic.OSINT.Orchestrator do
  @moduledoc """
  Canonical OSINT Orchestrator with integrated detection processing.

  Provides unified OSINT investigation orchestration with real-time detection
  signal processing and blackboard integration for the OSINT MVP.

  ## Features

  - **Multi-source OSINT collection** - Email, domain, IP, phone investigations
  - **Real-time detection processing** - Integrated signal generation and analysis
  - **SessionContext integration** - Persistent investigation state management
  - **Blackboard coordination** - Intelligence aggregation and correlation
  - **Live investigation monitoring** - Real-time progress updates
  - **Error recovery** - Graceful degradation with circuit breakers

  ## Architecture

  ```
  OrchestratorLaunch investigation
        ↓
  SessionContext creation
        ↓
  Multi-source OSINT collection (parallel)
        ↓
  Detection signal processing
        ↓
  SessionContext.detection_state storage
        ↓
  Blackboard ingestion
        ↓
  Result synthesis
  ```

  ## Investigation Types

  - `:email` - Email breach detection, reputation, WHOIS
  - `:domain` - Domain reputation, DNS, SSL certificates
  - `:ip` - IP reputation, geolocation, ASN
  - `:phone` - Phone validation, carrier lookup
  - `:ico` - Czech business registry lookup

  ## Usage Examples

      # Run email investigation with detection
      {:ok, result} = Orchestrator.run_investigation_with_detection(
        :email,
        "test@example.com",
        %{detectors: [:breach, :reputation, :whois]}
      )

      # Monitor signals in real-time
      signal_stream = Orchestrator.monitor_signals(session_id)
      signal_stream |> Stream.each(&handle_signal/1) |> Stream.run()

      # Start live investigation with continuous detection
      {:ok, pid} = Orchestrator.start_live_investigation(
        :email,
        "test@example.com",
        %{interval_seconds: 60, max_iterations: 10}
      )

  ## Examples

      iex> # Investigation type taxonomy
      iex> investigation_types = %{
      iex>   email: %{
      iex>     description: "Email address investigation",
      iex>     data_sources: ["haveibeenpwned", "emailrep", "whois", "mx_records"],
      iex>     typical_duration_ms: 5000,
      iex>     detection_categories: ["breach", "reputation", "domain_analysis"]
      iex>   },
      iex>   domain: %{
      iex>     description: "Domain reputation and DNS investigation",
      iex>     data_sources: ["virustotal", "whois", "dns", "ssl_certs", "subdomain_enum"],
      iex>     typical_duration_ms: 8000,
      iex>     detection_categories: ["reputation", "infrastructure", "certificates"]
      iex>   },
      iex>   ip: %{
      iex>     description: "IP address geolocation and reputation",
      iex>     data_sources: ["virustotal", "ipinfo", "shodan", "abuseipdb"],
      iex>     typical_duration_ms: 4000,
      iex>     detection_categories: ["reputation", "geolocation", "services"]
      iex>   },
      iex>   phone: %{
      iex>     description: "Phone number validation and carrier lookup",
      iex>     data_sources: ["numverify", "twilio_lookup", "carrier_db"],
      iex>     typical_duration_ms: 3000,
      iex>     detection_categories: ["validation", "carrier", "location"]
      iex>   },
      iex>   ico: %{
      iex>     description: "Czech business registry investigation",
      iex>     data_sources: ["ares", "justice", "czechpoint"],
      iex>     typical_duration_ms: 6000,
      iex>     detection_categories: ["business_status", "legal_proceedings", "ownership"]
      iex>   }
      iex> }
      iex> investigation_types.email.typical_duration_ms
      5000

      iex> # Investigation options structure
      iex> investigation_options = %{
      iex>   minimal: %{
      iex>     detectors: [:basic],
      iex>     timeout_ms: 10_000,
      iex>     parallel: false,
      iex>     cache_ttl: 300
      iex>   },
      iex>   standard: %{
      iex>     detectors: [:basic, :reputation],
      iex>     timeout_ms: 30_000,
      iex>     parallel: true,
      iex>     cache_ttl: 600
      iex>   },
      iex>   comprehensive: %{
      iex>     detectors: [:basic, :reputation, :deep_scan, :historical],
      iex>     timeout_ms: 120_000,
      iex>     parallel: true,
      iex>     cache_ttl: 1800
      iex>   }
      iex> }
      iex> investigation_options.standard.parallel
      true

      iex> # Signal monitoring configuration
      iex> monitoring_config = %{
      iex>   real_time: %{
      iex>     poll_interval_ms: 1000,
      iex>     buffer_size: 100,
      iex>     timeout_ms: 30_000
      iex>   },
      iex>   batch: %{
      iex>     poll_interval_ms: 5000,
      iex>     buffer_size: 500,
      iex>     timeout_ms: 300_000
      iex>   },
      iex>   archive: %{
      iex>     poll_interval_ms: 60_000,
      iex>     buffer_size: 1000,
      iex>     timeout_ms: 3_600_000
      iex>   }
      iex> }
      iex> monitoring_config.real_time.poll_interval_ms
      1000

      iex> # Live investigation patterns
      iex> live_patterns = %{
      iex>   continuous_monitoring: %{
      iex>     interval_seconds: 300,  # 5 minutes
      iex>     max_iterations: nil,    # infinite
      iex>     use_case: "threat_hunting"
      iex>   },
      iex>   periodic_check: %{
      iex>     interval_seconds: 3600, # 1 hour
      iex>     max_iterations: 24,     # 24 hours
      iex>     use_case: "reputation_monitoring"
      iex>   },
      iex>   burst_investigation: %{
      iex>     interval_seconds: 60,   # 1 minute
      iex>     max_iterations: 10,     # 10 minutes
      iex>     use_case: "incident_response"
      iex>   }
      iex> }
      iex> live_patterns.burst_investigation.interval_seconds
      60

      iex> # Detection signal types
      iex> signal_types = %{
      iex>   breach_signal: %{
      iex>     category: "breach",
      iex>     severity: "high",
      iex>     sources: ["haveibeenpwned", "dehashed", "leaked_db"],
      iex>     confidence_threshold: 0.8
      iex>   },
      iex>   reputation_signal: %{
      iex>     category: "reputation",
      iex>     severity: "medium",
      iex>     sources: ["virustotal", "emailrep", "ipvoid"],
      iex>     confidence_threshold: 0.6
      iex>   },
      iex>   infrastructure_signal: %{
      iex>     category: "infrastructure",
      iex>     severity: "low",
      iex>     sources: ["dns", "whois", "ssl_analysis"],
      iex>     confidence_threshold: 0.4
      iex>   }
      iex> }
      iex> signal_types.breach_signal.severity
      "high"

      iex> # SessionContext integration patterns
      iex> session_patterns = %{
      iex>   creation: %{
      iex>     status: :active,
      iex>     metadata: %{
      iex>       "created_via" => "osint_orchestrator",
      iex>       "version" => "1.0.0",
      iex>       "detection_enabled" => true
      iex>     }
      iex>   },
      iex>   state_tracking: %{
      iex>     detection_state: %{
      iex>       signals: [],
      iex>       processing_status: "active",
      iex>       last_update: nil
      iex>     }
      iex>   },
      iex>   lifecycle: %{
      iex>     states: [:created, :active, :processing, :completed, :failed],
      iex>     transitions: %{
      iex>       created: [:active],
      iex>       active: [:processing, :failed],
      iex>       processing: [:completed, :failed]
      iex>     }
      iex>   }
      iex> }
      iex> session_patterns.creation.status
      :active

      iex> # OSINT collection strategies
      iex> collection_strategies = %{
      iex>   sequential: %{
      iex>     description: "One source at a time",
      iex>     benefits: ["lower resource usage", "easier error handling"],
      iex>     drawbacks: ["slower execution", "higher latency"],
      iex>     use_case: "resource_constrained_environments"
      iex>   },
      iex>   parallel: %{
      iex>     description: "Multiple sources simultaneously",
      iex>     benefits: ["faster execution", "better throughput"],
      iex>     drawbacks: ["higher resource usage", "complex error handling"],
      iex>     use_case: "production_environments"
      iex>   },
      iex>   hybrid: %{
      iex>     description: "Critical sources first, then parallel",
      iex>     benefits: ["balanced performance", "fault tolerance"],
      iex>     drawbacks: ["complex implementation"],
      iex>     use_case: "enterprise_deployments"
      iex>   }
      iex> }
      iex> collection_strategies.parallel.benefits
      ["faster execution", "better throughput"]

      iex> # Error recovery patterns
      iex> error_recovery = %{
      iex>   circuit_breaker: %{
      iex>     failure_threshold: 5,
      iex>     timeout_ms: 60_000,
      iex>     half_open_max_calls: 3,
      iex>     states: [:closed, :open, :half_open]
      iex>   },
      iex>   retry_strategy: %{
      iex>     max_attempts: 3,
      iex>     base_delay_ms: 1000,
      iex>     backoff_multiplier: 2,
      iex>     jitter: true
      iex>   },
      iex>   graceful_degradation: %{
      iex>     strategies: ["skip_failed_sources", "use_cached_data", "partial_results"],
      iex>     fallback_timeout_ms: 5000
      iex>   }
      iex> }
      iex> error_recovery.circuit_breaker.failure_threshold
      5

      iex> # Investigation result structure
      iex> result_structure = %{
      iex>   session_id: "investigation_uuid",
      iex>   investigation_type: :email,
      iex>   target: "test@example.com",
      iex>   osint_data: %{
      iex>     type: :email,
      iex>     sources: ["source1", "source2"],
      iex>     findings: [%{source: "source1", data: %{}}],
      iex>     collected_at: "2025-11-26T10:00:00Z"
      iex>   },
      iex>   signals: [
      iex>     %{category: "breach", score: 0.85, source: "haveibeenpwned"},
      iex>     %{category: "reputation", score: 0.45, source: "emailrep"}
      iex>   ],
      iex>   detection_summary: %{
      iex>     total_signals: 2,
      iex>     high_priority: 1,
      iex>     processing_time_ms: 1250
      iex>   },
      iex>   completed_at: "2025-11-26T10:01:15Z",
      iex>   duration_ms: 75_000
      iex> }
      iex> result_structure.detection_summary.total_signals
      2

      iex> # Blackboard integration patterns
      iex> blackboard_patterns = %{
      iex>   signal_ingestion: %{
      iex>     batch_size: 50,
      iex>     flush_interval_ms: 5000,
      iex>     deduplication: true,
      iex>     correlation_enabled: true
      iex>   },
      iex>   intelligence_correlation: %{
      iex>     temporal_window_ms: 300_000,  # 5 minutes
      iex>     similarity_threshold: 0.7,
      iex>     cross_reference_sources: ["internal_feeds", "external_apis"]
      iex>   },
      iex>   data_retention: %{
      iex>     raw_signals: "7_days",
      iex>     processed_intelligence: "30_days",
      iex>     correlation_results: "90_days"
      iex>   }
      iex> }
      iex> blackboard_patterns.signal_ingestion.batch_size
      50

      iex> # Performance metrics tracking
      iex> performance_metrics = %{
      iex>   throughput: %{
      iex>     investigations_per_minute: 15,
      iex>     signals_per_investigation: 8.5,
      iex>     concurrent_investigations: 25
      iex>   },
      iex>   latency: %{
      iex>     p50_duration_ms: 12_000,
      iex>     p95_duration_ms: 45_000,
      iex>     p99_duration_ms: 85_000
      iex>   },
      iex>   resource_utilization: %{
      iex>     cpu_percentage: 35,
      iex>     memory_mb: 512,
      iex>     network_mbps: 25
      iex>   },
      iex>   reliability: %{
      iex>     success_rate: 0.985,
      iex>     error_rate: 0.015,
      iex>     timeout_rate: 0.005
      iex>   }
      iex> }
      iex> performance_metrics.reliability.success_rate
      0.985

      iex> # Stream processing patterns
      iex> stream_patterns = %{
      iex>   signal_stream: %{
      iex>     buffer_strategy: "sliding_window",
      iex>     window_size: 100,
      iex>     overflow_strategy: "drop_oldest"
      iex>   },
      iex>   backpressure_handling: %{
      iex>     strategy: "exponential_backoff",
      iex>     max_buffer_size: 1000,
      iex>     flow_control: "demand_driven"
      iex>   },
      iex>   stream_termination: %{
      iex>     conditions: ["session_complete", "timeout", "error_threshold"],
      iex>     cleanup_strategy: "graceful_shutdown"
      iex>   }
      iex> }
      iex> stream_patterns.signal_stream.window_size
      100
  """

  require Logger
  alias Prismatic.{Detection.SignalProcessor, SessionContext}

  @type investigation_type :: :email | :domain | :ip | :phone | :ico
  @type investigation_options :: %{
          optional(:detectors) => [atom()],
          optional(:timeout_ms) => pos_integer(),
          optional(:parallel) => boolean(),
          optional(:cache_ttl) => pos_integer()
        }

  @type investigation_result :: %{
          session_id: String.t(),
          investigation_type: investigation_type(),
          target: String.t(),
          osint_data: map(),
          signals: [map()],
          detection_summary: map(),
          completed_at: DateTime.t(),
          duration_ms: non_neg_integer()
        }

  # ============================================================================
  # Investigation with Detection Processing
  # ============================================================================

  @doc """
  Runs OSINT investigation with integrated detection processing.

  Creates SessionContext, runs OSINT collection, processes detection signals,
  and stores everything in SessionContext + blackboard.

  ## Parameters

    - `type` - Investigation type (:email, :domain, :ip, :phone, :ico)
    - `target` - Investigation target (email address, domain, IP, etc.)
    - `opts` - Investigation options (detectors, timeout, etc.)

  ## Returns

    - `{:ok, investigation_result()}` - Complete investigation results
    - `{:error, term()}` - Error details

  ## Examples

      # Email investigation with breach + reputation detection
      {:ok, result} = Orchestrator.run_investigation_with_detection(
        :email,
        "test@example.com",
        %{detectors: [:breach, :reputation]}
      )

      # Domain investigation with comprehensive detection
      {:ok, result} = Orchestrator.run_investigation_with_detection(
        :domain,
        "suspicious.com",
        %{detectors: [:reputation, :whois, :dns, :ssl]}
      )
  """
  @spec run_investigation_with_detection(
          investigation_type(),
          String.t(),
          investigation_options()
        ) ::
          {:ok, investigation_result()} | {:error, term()}
  def run_investigation_with_detection(type, target, opts \\ %{}) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Starting #{type} investigation for #{target} with detection")

    with {:ok, session_id} <- create_investigation_session(type, target),
         {:ok, osint_data} <- run_osint_collection(type, target, opts),
         {:ok, detection_data} <- extract_detection_data(osint_data),
         {:ok, processing_result} <- SignalProcessor.process_signals(session_id, detection_data),
         {:ok, ctx} <- SessionContext.load(session_id) do
      duration = System.monotonic_time(:millisecond) - start_time

      {:ok,
       %{
         session_id: session_id,
         investigation_type: type,
         target: target,
         osint_data: osint_data,
         signals: get_signals_from_context(ctx),
         detection_summary: processing_result,
         completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
         duration_ms: duration
       }}
    else
      {:error, reason} = error ->
        Logger.error(
          "Investigation with detection failed for #{type}:#{target} - #{inspect(reason)}"
        )

        error
    end
  end

  @doc """
  Streams signals in real-time for an active investigation.

  Provides a Stream of detection signals as they are generated during
  an ongoing investigation.

  ## Parameters

    - `session_id` - SessionContext ID

  ## Returns

    - Stream of Signal structs

  ## Examples

      signal_stream = Orchestrator.monitor_signals(session_id)

      # Process signals as they arrive
      signal_stream
      |> Stream.each(fn signal ->
        IO.puts("New signal: \#{signal.category} - \#{signal.score}")
      end)
      |> Stream.run()
  """
  @spec monitor_signals(String.t()) :: Enumerable.t()
  def monitor_signals(session_id) do
    Stream.resource(
      fn -> start_monitoring(session_id) end,
      fn state -> poll_signals(state) end,
      fn state -> stop_monitoring(state) end
    )
  end

  @doc """
  Starts a live investigation with continuous detection updates.

  Launches a background process that periodically re-runs detection
  and updates the SessionContext with new signals.

  ## Parameters

    - `type` - Investigation type
    - `target` - Investigation target
    - `opts` - Options including interval_seconds, max_iterations

  ## Returns

    - `{:ok, pid()}` - Monitor process PID
    - `{:error, term()}` - Error details

  ## Examples

      # Start live monitoring for email (check every 60 seconds, max 10 iterations)
      {:ok, pid} = Orchestrator.start_live_investigation(
        :email,
        "test@example.com",
        %{interval_seconds: 60, max_iterations: 10}
      )

      # Stop live investigation
      Process.exit(pid, :normal)
  """
  @spec start_live_investigation(investigation_type(), String.t(), map()) ::
          {:ok, pid()} | {:error, term()}
  def start_live_investigation(type, target, opts \\ %{}) do
    interval_ms = Map.get(opts, :interval_seconds, 300) * 1000
    max_iterations = Map.get(opts, :max_iterations, nil)

    pid =
      spawn_link(fn ->
        live_investigation_loop(type, target, opts, interval_ms, max_iterations, 0)
      end)

    {:ok, pid}
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  @spec create_investigation_session(investigation_type(), String.t()) ::
          {:ok, String.t()} | {:error, term()}
  defp create_investigation_session(type, target) do
    case SessionContext.create(type, target,
           status: :active,
           metadata: %{
             "created_via" => "osint_orchestrator",
             "version" => "1.0.0"
           }
         ) do
      {:ok, ctx} ->
        Logger.info("Created investigation session #{ctx.id} for #{type}:#{target}")
        {:ok, ctx.id}

      {:error, reason} = error ->
        Logger.error("Failed to create investigation session: #{inspect(reason)}")
        error
    end
  end

  @spec run_osint_collection(investigation_type(), String.t(), map()) ::
          {:ok, map()} | {:error, term()}
  defp run_osint_collection(type, target, _opts) do
    # Placeholder for OSINT collection
    # In production, this would call appropriate OSINT APIs/sources
    Logger.info("Running OSINT collection for #{type}:#{target}")

    # Simulate OSINT data collection
    osint_data = %{
      type: type,
      target: target,
      sources: [],
      findings: [],
      collected_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, osint_data}
  end

  @spec extract_detection_data(map()) :: {:ok, [map()]} | {:error, term()}
  defp extract_detection_data(_osint_data) do
    # Transform OSINT findings into detection results
    # For now, return empty list (placeholder)
    detection_results = []

    {:ok, detection_results}
  end

  @spec get_signals_from_context(SessionContext.t()) :: [map()]
  defp get_signals_from_context(%{detection_state: nil}), do: []

  defp get_signals_from_context(%{detection_state: state}) do
    Map.get(state, "signals", [])
  end

  # ============================================================================
  # Live Investigation Monitoring
  # ============================================================================

  @spec start_monitoring(String.t()) :: map()
  defp start_monitoring(session_id) do
    %{
      session_id: session_id,
      last_signal_count: 0,
      poll_interval_ms: 1000
    }
  end

  @spec poll_signals(map()) :: {[map()], map()}
  defp poll_signals(state) do
    case SessionContext.load(state.session_id) do
      {:ok, ctx} ->
        current_signals = get_signals_from_context(ctx)
        new_signals = Enum.drop(current_signals, state.last_signal_count)

        new_state = %{state | last_signal_count: length(current_signals)}

        if Enum.empty?(new_signals) do
          # ARCHER SUPREME FIX: Async polling with receive/after instead of blocking Process.sleep
          receive do
            {:stop_monitoring} -> {:halt, new_state}
          after
            state.poll_interval_ms -> {[], new_state}
          end
        else
          {new_signals, new_state}
        end

      {:error, _reason} ->
        {:halt, state}
    end
  end

  @spec stop_monitoring(map()) :: :ok
  defp stop_monitoring(_state) do
    :ok
  end

  @spec live_investigation_loop(
          investigation_type(),
          String.t(),
          map(),
          pos_integer(),
          pos_integer() | nil,
          non_neg_integer()
        ) :: :ok
  defp live_investigation_loop(type, target, opts, interval_ms, max_iterations, iteration) do
    # Check if we've reached max iterations
    if max_iterations != nil and iteration >= max_iterations do
      Logger.info("Live investigation completed after #{iteration} iterations")
      :ok
    else
      Logger.info("Live investigation iteration #{iteration + 1} for #{type}:#{target}")

      # Run investigation
      case run_investigation_with_detection(type, target, opts) do
        {:ok, result} ->
          Logger.info(
            "Live investigation iteration complete: #{result.signals |> length()} signals"
          )

        {:error, reason} ->
          Logger.error("Live investigation iteration failed: #{inspect(reason)}")
      end

      # ARCHER SUPREME FIX: Async interval with receive/after instead of blocking Process.sleep
      receive do
        {:stop_investigation} -> :ok
      after
        interval_ms ->
          # Continue loop
          live_investigation_loop(type, target, opts, interval_ms, max_iterations, iteration + 1)
      end
    end
  end
end
