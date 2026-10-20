defmodule PrismaticCrisisIntelligence.IntelligenceStream do
  @moduledoc """
  Real-time intelligence stream coordinator over the OSINT tools the ToolRegistry lists
  for continuous threat landscape monitoring and crisis prediction.

  Provides real-time intelligence correlation, pattern detection, and
  crisis threshold monitoring with automatic alert generation.

  ## Features

  - Real-time coordination of the self-registering OSINT tools
  - Continuous threat landscape monitoring
  - Pattern detection using sliding window analysis
  - Crisis threshold monitoring with automated alerts
  - Czech Republic specific intelligence prioritization
  - Power-law network analysis integration

  ## Usage

      # Start intelligence stream
      {:ok, pid} = IntelligenceStream.start_link(stream_id: "crisis-monitor-1")

      # Subscribe to intelligence events
      IntelligenceStream.subscribe("crisis-monitor-1")

      # Trigger manual intelligence scan
      IntelligenceStream.trigger_scan(target, scope: :comprehensive)

  ## Dormant OSINT tool registry

  The OSINT sources come from `PrismaticOsintCore.ToolRegistry`, which runs only when
  `prismatic_osint_core` auto-starts it. They are read through
  `PrismaticOsintCore.ToolRegistry.Guard`. When the registry is not running or exits
  mid-call, the stream still starts, in a degraded state: `get_status/0` reports
  `source_catalogue: {:unavailable, reason}` and no active sources, `trigger_scan/2`
  refuses with `{:error, {:source_catalogue_unavailable, reason}}`, source refreshes
  are skipped, and every refresh tick retries the catalogue until it can be read
  (GitLab #2114). `active_sources: 0` comes with `source_catalogue: {:unavailable, _}`,
  so a caller can tell an unread catalogue from an empty one.

  A registry that answers with no tools has usually not discovered them yet (it
  retries discovery a few seconds after boot). The stream then reports
  `source_catalogue: :empty`, `trigger_scan/2` refuses with
  `{:error, :source_catalogue_empty}` instead of answering `{:ok, scan_id}` for a scan
  with no sources, and every refresh tick reads the catalogue again until it lists a
  tool. Before, such an answer was taken as `:available` and never read again
  (GitLab #2133).
  """

  use GenServer

  alias PrismaticCrisisIntelligence.CrisisPredictor
  alias PrismaticOsintCore.ToolRegistry.Guard, as: ToolRegistryGuard

  require Logger

  # 30 seconds
  @stream_refresh_interval 30_000
  # 5 seconds for critical sources
  @high_priority_refresh 5_000
  # 5 minutes
  @pattern_detection_window 300
  # Maximum pattern buffer size (currently for future use)
  # @max_buffer_size 1000

  # Czech-specific high-priority intelligence sources
  @czech_priority_sources [
    "czech-ares",
    "czech-justice",
    "czech-isir",
    "czech-commercial-register",
    "czech-court-cases",
    "czech-cnb",
    "czech-energy-regulator"
  ]

  # Global threat intelligence sources
  @global_threat_sources [
    "virustotal",
    "shodan",
    "censys",
    "abuse-ipdb",
    "threat-intelligence-x",
    "malware-bazaar",
    "greynoise"
  ]

  defstruct [
    :stream_id,
    :active_sources,
    :source_catalogue,
    :feed_patterns,
    :last_correlation,
    :threat_indicators,
    :pattern_buffer,
    :crisis_thresholds,
    :subscription_registry,
    :source_health,
    :scan_queue
  ]

  @typedoc """
  Whether the OSINT source list could be read from the ToolRegistry: `:available`
  (at least one source), `:empty` (the registry answered with no tools, so far), or
  `{:unavailable, reason}` (it could not be read).
  """
  @type source_catalogue :: :available | :empty | {:unavailable, ToolRegistryGuard.reason()}

  @type t :: %__MODULE__{
          stream_id: String.t(),
          active_sources: [String.t()],
          source_catalogue: source_catalogue(),
          feed_patterns: map(),
          last_correlation: DateTime.t(),
          threat_indicators: map(),
          pattern_buffer: :queue.queue(),
          crisis_thresholds: map(),
          subscription_registry: map(),
          source_health: map(),
          scan_queue: :queue.queue()
        }

  ## Public API

  @doc """
  Start the intelligence stream with optional configuration.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    stream_id = Keyword.get(opts, :stream_id, generate_stream_id())
    GenServer.start_link(__MODULE__, [stream_id: stream_id], name: __MODULE__)
  end

  @doc """
  Subscribe to intelligence stream events.
  """
  @spec subscribe(String.t()) :: :ok
  def subscribe(stream_id) do
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "crisis:intelligence:#{stream_id}")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "crisis:intelligence:feeds")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "crisis:intelligence:patterns")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "crisis:intelligence:alerts")
  end

  @doc """
  Trigger manual intelligence scan for specific target.

  Returns `{:error, {:source_catalogue_unavailable, reason}}` while the OSINT tool
  registry cannot be read, and `{:error, :source_catalogue_empty}` while it lists no
  tools.
  """
  @spec trigger_scan(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def trigger_scan(target, opts \\ []) do
    GenServer.call(__MODULE__, {:trigger_scan, target, opts}, 15_000)
  end

  @doc """
  Get current intelligence stream status.

  `:source_catalogue` is `:available`, `:empty` while the OSINT tool registry lists no
  tools, or `{:unavailable, reason}` while it cannot be read; with either of the last
  two `:active_sources` is 0 because no source was read, not because none exists.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  end

  @doc """
  Get current threat indicators.
  """
  @spec get_threat_indicators() :: {:ok, map()}
  def get_threat_indicators do
    GenServer.call(__MODULE__, :get_threat_indicators, 15_000)
  end

  ## GenServer Implementation

  @impl true
  def init(stream_id: stream_id) do
    # Load and prioritise the available OSINT sources. A dormant registry starts the
    # stream degraded instead of crashing init/1 (GitLab #2114).
    {source_catalogue, active_sources} = load_active_sources()

    state = %__MODULE__{
      stream_id: stream_id,
      active_sources: active_sources,
      source_catalogue: source_catalogue,
      feed_patterns: %{},
      last_correlation: DateTime.utc_now(),
      threat_indicators: %{},
      pattern_buffer: :queue.new(),
      crisis_thresholds: load_crisis_thresholds(),
      subscription_registry: %{},
      source_health: %{},
      scan_queue: :queue.new()
    }

    # Start monitoring
    schedule_source_refresh()
    subscribe_to_osint_feeds()
    initialize_source_health_monitoring(active_sources)
    log_stream_start(stream_id, source_catalogue, active_sources)

    {:ok, state}
  end

  @impl true
  def handle_call(
        {:trigger_scan, _target, _opts},
        _from,
        %__MODULE__{source_catalogue: {:unavailable, reason}} = state
      ) do
    # Degraded: no source list was read, so a scan would run against guessed sources.
    {:reply, {:error, {:source_catalogue_unavailable, reason}}, state}
  end

  def handle_call(
        {:trigger_scan, _target, _opts},
        _from,
        %__MODULE__{source_catalogue: :empty} = state
      ) do
    # The registry lists no tools yet: a scan would answer {:ok, scan_id} and find nothing.
    {:reply, {:error, :source_catalogue_empty}, state}
  end

  def handle_call({:trigger_scan, target, opts}, _from, state) do
    scan_id = generate_scan_id()
    scope = Keyword.get(opts, :scope, :standard)

    # Select sources based on scan scope
    scan_sources =
      case scope do
        :comprehensive -> state.active_sources
        :czech_focused -> @czech_priority_sources
        :threat_focused -> @global_threat_sources
        :standard -> Enum.take(state.active_sources, 10)
      end

    # Queue scan execution
    scan_request = %{
      scan_id: scan_id,
      target: target,
      sources: scan_sources,
      scope: scope,
      requested_at: DateTime.utc_now()
    }

    updated_queue = :queue.in(scan_request, state.scan_queue)

    # Process scan asynchronously
    Task.start(fn ->
      execute_intelligence_scan(scan_request)
    end)

    Logger.info("Triggered intelligence scan: #{scan_id} for target: #{target}")

    {:reply, {:ok, scan_id}, %{state | scan_queue: updated_queue}}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      stream_id: state.stream_id,
      active_sources: length(state.active_sources),
      source_catalogue: state.source_catalogue,
      pattern_buffer_size: :queue.len(state.pattern_buffer),
      last_correlation: state.last_correlation,
      threat_level: calculate_current_threat_level(state.threat_indicators),
      source_health: summarize_source_health(state.source_health),
      pending_scans: :queue.len(state.scan_queue)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:get_threat_indicators, _from, state) do
    {:reply, {:ok, state.threat_indicators}, state}
  end

  @impl true
  def handle_info(:refresh_sources, %__MODULE__{source_catalogue: catalogue} = state)
      when catalogue != :available do
    # Degraded or still empty: read the source catalogue again; sources are refreshed
    # from the next tick.
    schedule_source_refresh()
    {:noreply, reload_source_catalogue(state)}
  end

  def handle_info(:refresh_sources, state) do
    # Refresh high-priority sources more frequently
    high_priority_due = check_high_priority_refresh_due(state.last_correlation)

    if high_priority_due do
      execute_high_priority_refresh(state)
    else
      execute_standard_refresh(state)
    end

    # Schedule next refresh
    schedule_source_refresh()

    {:noreply, state}
  end

  @impl true
  def handle_info({:osint_result, source, result}, state) do
    # Extract threat indicators from OSINT result
    threat_indicators = extract_threat_indicators(source, result)

    # Update pattern buffer
    pattern_entry = {DateTime.utc_now(), source, threat_indicators}
    updated_buffer = :queue.in(pattern_entry, state.pattern_buffer)

    # Trim buffer to detection window
    trimmed_buffer = trim_buffer(updated_buffer, @pattern_detection_window)

    # Update source health
    updated_health =
      Map.put(state.source_health, source, %{
        last_success: DateTime.utc_now(),
        status: :healthy,
        result_quality: assess_result_quality(result)
      })

    # Correlate patterns for crisis prediction
    correlation_result = correlate_crisis_patterns(trimmed_buffer, state.crisis_thresholds)

    # Handle correlation result
    updated_state = handle_correlation_result(correlation_result, state)

    updated_state = %{
      updated_state
      | pattern_buffer: trimmed_buffer,
        threat_indicators: merge_threat_indicators(state.threat_indicators, threat_indicators),
        source_health: updated_health,
        last_correlation: DateTime.utc_now()
    }

    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:osint_error, source, error}, state) do
    # Update source health with error
    updated_health =
      Map.put(state.source_health, source, %{
        last_error: DateTime.utc_now(),
        status: :error,
        error_message: inspect(error)
      })

    Logger.warning("OSINT source error: #{source} - #{inspect(error)}")

    {:noreply, %{state | source_health: updated_health}}
  end

  ## Private Functions

  defp generate_stream_id do
    "intel_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp generate_scan_id do
    "scan_#{:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)}"
  end

  # Reads the OSINT sources from the ToolRegistry and prioritises them, or reports
  # why the catalogue could not be read. An unavailable or empty catalogue has no
  # sources; an empty one is not :available, so it is read again (GitLab #2133).
  @spec load_active_sources() :: {source_catalogue(), [String.t()]}
  defp load_active_sources do
    case ToolRegistryGuard.list_tools() do
      {:ok, tools} ->
        case tools |> extract_source_slugs() |> prioritize_intelligence_sources() do
          [] -> {:empty, []}
          sources -> {:available, sources}
        end

      {:error, reason} ->
        {{:unavailable, reason}, []}
    end
  end

  @spec reload_source_catalogue(t()) :: t()
  defp reload_source_catalogue(state) do
    case load_active_sources() do
      {:available, active_sources} ->
        initialize_source_health_monitoring(active_sources)

        Logger.info(
          "Intelligence stream #{state.stream_id}: OSINT source catalogue available, " <>
            "#{length(active_sources)} sources"
        )

        %{state | source_catalogue: :available, active_sources: active_sources}

      {not_available, []} ->
        %{state | source_catalogue: not_available, active_sources: []}
    end
  end

  defp log_stream_start(stream_id, :available, active_sources) do
    Logger.info(
      "Intelligence stream started: #{stream_id} with #{length(active_sources)} sources"
    )
  end

  defp log_stream_start(stream_id, :empty, _active_sources) do
    Logger.warning(
      "Intelligence stream started without sources: #{stream_id}: the OSINT tool registry " <>
        "lists no tools yet; retrying every #{div(@stream_refresh_interval, 1000)} s"
    )
  end

  defp log_stream_start(stream_id, {:unavailable, reason}, _active_sources) do
    Logger.warning(
      "Intelligence stream started degraded: #{stream_id}: OSINT source catalogue " <>
        "unavailable (#{inspect(reason)}); retrying every #{div(@stream_refresh_interval, 1000)} s"
    )
  end

  defp extract_source_slugs(sources) do
    Enum.map(sources, fn {_module, config} -> config.slug end)
  end

  defp prioritize_intelligence_sources(all_sources) do
    # Prioritize Czech and threat intelligence sources
    priority_sources = @czech_priority_sources ++ @global_threat_sources

    available_priority = Enum.filter(priority_sources, &(&1 in all_sources))
    other_sources = Enum.reject(all_sources, &(&1 in priority_sources))

    # Return prioritized list with max 50 sources for performance
    (available_priority ++ other_sources)
    |> Enum.take(50)
  end

  defp load_crisis_thresholds do
    %{
      cascade_threshold: 0.75,
      threat_threshold: 0.8,
      financial_threshold: 0.7,
      infrastructure_threshold: 0.85,
      cyber_threshold: 0.9,
      public_health_threshold: 0.85
    }
  end

  defp schedule_source_refresh do
    Process.send_after(self(), :refresh_sources, @stream_refresh_interval)
  end

  defp subscribe_to_osint_feeds do
    # Subscribe to OSINT tool execution results
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:execution:global")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:results:all")
  end

  defp initialize_source_health_monitoring(sources) do
    Enum.each(sources, fn source ->
      # Subscribe to source-specific health events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:health:#{source}")
    end)
  end

  defp extract_threat_indicators(source, result) do
    case result do
      %{status: :completed, result: data} ->
        %{
          source: source,
          timestamp: DateTime.utc_now(),
          data_quality: assess_data_quality(data),
          threat_level: assess_threat_level(data),
          indicators: extract_specific_indicators(data, source),
          confidence: calculate_confidence(data, source)
        }

      %{status: :failed, error: error} ->
        %{
          source: source,
          timestamp: DateTime.utc_now(),
          error: true,
          error_message: error
        }

      _ ->
        %{source: source, timestamp: DateTime.utc_now(), no_data: true}
    end
  end

  defp assess_data_quality(data) when is_map(data) do
    # Assess data quality based on completeness and structure
    field_count = map_size(data)
    non_empty_fields = Enum.count(data, fn {_k, v} -> not is_nil(v) and v != "" end)

    case non_empty_fields / field_count do
      ratio when ratio > 0.8 -> :high
      ratio when ratio > 0.5 -> :medium
      _ -> :low
    end
  end

  defp assess_data_quality(_), do: :low

  defp assess_threat_level(data) when is_map(data) do
    # Simple threat level assessment based on known indicators
    threat_keywords = [
      "attack",
      "breach",
      "vulnerability",
      "malware",
      "threat",
      "compromise",
      "suspicious",
      "alert",
      "warning",
      "critical"
    ]

    data_string = data |> Jason.encode!() |> String.downcase()

    threat_count =
      Enum.count(threat_keywords, fn keyword ->
        String.contains?(data_string, keyword)
      end)

    case threat_count do
      count when count >= 5 -> :critical
      count when count >= 3 -> :high
      count when count >= 1 -> :medium
      _ -> :low
    end
  end

  defp assess_threat_level(_), do: :low

  defp extract_specific_indicators(data, source) when is_map(data) do
    # Extract source-specific threat indicators
    case source do
      "czech-ares" ->
        extract_business_indicators(data)

      "shodan" ->
        extract_infrastructure_indicators(data)

      "virustotal" ->
        extract_malware_indicators(data)

      _ ->
        extract_generic_indicators(data)
    end
  end

  defp extract_specific_indicators(_, _), do: %{}

  defp extract_business_indicators(data) do
    %{
      company_status: Map.get(data, :status),
      financial_health: assess_financial_health(data),
      regulatory_issues: detect_regulatory_issues(data)
    }
  end

  defp extract_infrastructure_indicators(data) do
    %{
      open_ports: Map.get(data, :ports, []),
      services: Map.get(data, :services, []),
      vulnerabilities: Map.get(data, :vulns, [])
    }
  end

  defp extract_malware_indicators(data) do
    %{
      detection_ratio: Map.get(data, :positives, 0) / Map.get(data, :total, 1),
      threat_names: Map.get(data, :scans, %{}) |> extract_threat_names(),
      file_reputation: assess_file_reputation(data)
    }
  end

  defp extract_generic_indicators(data) do
    %{
      data_size: map_size(data),
      timestamp: DateTime.utc_now(),
      has_alerts: detect_alert_keywords(data)
    }
  end

  defp calculate_confidence(data, source) when is_map(data) do
    # Calculate confidence based on data quality and source reliability
    data_quality_score =
      case assess_data_quality(data) do
        :high -> 0.9
        :medium -> 0.6
        :low -> 0.3
      end

    source_reliability = get_source_reliability(source)

    (data_quality_score + source_reliability) / 2
  end

  defp calculate_confidence(_, _), do: 0.1

  defp get_source_reliability(source) do
    # Source reliability scores (could be loaded from configuration)
    reliability_map = %{
      "czech-ares" => 0.95,
      "czech-justice" => 0.9,
      "virustotal" => 0.85,
      "shodan" => 0.8,
      "abuse-ipdb" => 0.75
    }

    Map.get(reliability_map, source, 0.5)
  end

  defp trim_buffer(buffer, window_seconds) do
    cutoff_time = DateTime.utc_now() |> DateTime.add(-window_seconds, :second)

    # Remove entries older than window
    buffer
    |> :queue.to_list()
    |> Enum.filter(fn {timestamp, _source, _indicators} ->
      DateTime.compare(timestamp, cutoff_time) == :gt
    end)
    |> :queue.from_list()
  end

  defp correlate_crisis_patterns(buffer, thresholds) do
    patterns = extract_patterns_from_buffer(buffer)

    # Analyze different crisis types
    cascade_analysis = analyze_cascade_patterns(patterns)
    cyber_analysis = analyze_cyber_patterns(patterns)
    financial_analysis = analyze_financial_patterns(patterns)

    # Check thresholds
    cond do
      cascade_analysis.risk > thresholds.cascade_threshold ->
        {:crisis_detected, %{type: :cascade_failure, analysis: cascade_analysis}}

      cyber_analysis.risk > thresholds.cyber_threshold ->
        {:crisis_detected, %{type: :cyber_attack, analysis: cyber_analysis}}

      financial_analysis.risk > thresholds.financial_threshold ->
        {:crisis_detected, %{type: :financial_crisis, analysis: financial_analysis}}

      cascade_analysis.risk > thresholds.threat_threshold ->
        {:elevated_threat, cascade_analysis.risk}

      true ->
        :normal
    end
  end

  defp extract_patterns_from_buffer(buffer) do
    buffer
    |> :queue.to_list()
    |> Enum.group_by(fn {_timestamp, source, _indicators} -> source end)
    |> Enum.map(fn {source, entries} ->
      indicators = Enum.map(entries, fn {_timestamp, _source, indicators} -> indicators end)
      {source, indicators}
    end)
    |> Enum.into(%{})
  end

  defp analyze_cascade_patterns(patterns) do
    # Simple cascade risk analysis
    infrastructure_sources = ["shodan", "censys", "czech-energy-regulator"]
    infrastructure_patterns = Map.take(patterns, infrastructure_sources)

    risk =
      case map_size(infrastructure_patterns) do
        size when size >= 3 -> 0.8
        size when size >= 2 -> 0.6
        size when size >= 1 -> 0.4
        _ -> 0.2
      end

    %{risk: risk, affected_sources: Map.keys(infrastructure_patterns)}
  end

  defp analyze_cyber_patterns(patterns) do
    cyber_sources = ["virustotal", "abuse-ipdb", "shodan", "greynoise"]
    cyber_patterns = Map.take(patterns, cyber_sources)

    risk =
      case map_size(cyber_patterns) do
        size when size >= 3 -> 0.9
        size when size >= 2 -> 0.7
        size when size >= 1 -> 0.5
        _ -> 0.1
      end

    %{risk: risk, affected_sources: Map.keys(cyber_patterns)}
  end

  defp analyze_financial_patterns(patterns) do
    financial_sources = ["czech-ares", "czech-cnb", "czech-commercial-register"]
    financial_patterns = Map.take(patterns, financial_sources)

    risk =
      case map_size(financial_patterns) do
        size when size >= 2 -> 0.7
        size when size >= 1 -> 0.5
        _ -> 0.2
      end

    %{risk: risk, affected_sources: Map.keys(financial_patterns)}
  end

  defp handle_correlation_result({:crisis_detected, crisis_info}, state) do
    # Broadcast crisis detection
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "crisis:intelligence:patterns",
      {:crisis_detected,
       %{
         stream_id: state.stream_id,
         crisis_type: crisis_info.type,
         analysis: crisis_info.analysis,
         timestamp: DateTime.utc_now()
       }}
    )

    # Trigger crisis predictor
    Task.start(fn ->
      CrisisPredictor.predict_crisis(extract_current_intelligence(state), %{
        crisis_type: crisis_info.type
      })
    end)

    state
  end

  defp handle_correlation_result({:elevated_threat, threat_level}, state) do
    # Broadcast threat elevation
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "crisis:intelligence:alerts",
      {:threat_elevated,
       %{
         stream_id: state.stream_id,
         threat_level: threat_level,
         timestamp: DateTime.utc_now()
       }}
    )

    state
  end

  defp handle_correlation_result(:normal, state), do: state

  defp merge_threat_indicators(existing, new) do
    Map.merge(existing, new, fn _key, existing_val, new_val ->
      # Merge threat indicators, keeping most recent
      if is_map(existing_val) and is_map(new_val) do
        Map.merge(existing_val, new_val)
      else
        new_val
      end
    end)
  end

  defp execute_intelligence_scan(scan_request) do
    Logger.info("Executing intelligence scan: #{scan_request.scan_id}")

    # Execute sources in parallel
    scan_request.sources
    |> Task.async_stream(
      fn source ->
        execute_source_scan(source, scan_request.target, scan_request.scope)
      end,
      max_concurrency: 10,
      timeout: 30_000
    )
    |> Enum.reduce(%{results: [], errors: []}, fn
      {:ok, {:ok, result}}, acc ->
        %{acc | results: [result | acc.results]}

      {:ok, {:error, error}}, acc ->
        %{acc | errors: [error | acc.errors]}

      {:exit, reason}, acc ->
        %{acc | errors: [reason | acc.errors]}
    end)
    |> broadcast_scan_results(scan_request.scan_id)
  end

  defp execute_source_scan(source, target, scope) do
    # Build appropriate input for the source
    input = build_source_input(source, target, scope)

    # Execute with rate limiting
    case PrismaticOsintCore.RateLimiter.check_rate_limit(source) do
      :ok ->
        PrismaticOSINT.execute_tool(source, input)

      {:error, :rate_limited} ->
        {:error, :rate_limited}
    end
  end

  defp build_source_input(source, target, scope) do
    # Build source-specific input parameters
    base_input = %{query: target}

    case {source, scope} do
      {"czech-ares", _} ->
        %{query: target, format: "json"}

      {"shodan", :comprehensive} ->
        %{query: target, facets: "port,country,org"}

      {"virustotal", _} ->
        %{resource: target}

      {_, :comprehensive} ->
        Map.put(base_input, :detailed, true)

      {_, _} ->
        base_input
    end
  end

  defp broadcast_scan_results(results, scan_id) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "crisis:intelligence:feeds",
      {:scan_completed,
       %{
         scan_id: scan_id,
         results: results,
         completed_at: DateTime.utc_now()
       }}
    )
  end

  defp calculate_current_threat_level(threat_indicators) do
    if map_size(threat_indicators) == 0 do
      :normal
    else
      # Calculate average threat level
      threat_levels =
        Enum.map(threat_indicators, fn {_source, indicators} ->
          Map.get(indicators, :threat_level, :low)
        end)

      critical_count = Enum.count(threat_levels, &(&1 == :critical))
      high_count = Enum.count(threat_levels, &(&1 == :high))

      cond do
        critical_count >= 2 -> :critical
        critical_count >= 1 or high_count >= 3 -> :high
        high_count >= 1 -> :medium
        true -> :normal
      end
    end
  end

  defp summarize_source_health(health_map) do
    if map_size(health_map) == 0 do
      %{healthy: 0, error: 0, total: 0}
    else
      healthy =
        Enum.count(health_map, fn {_source, health} ->
          Map.get(health, :status) == :healthy
        end)

      error = map_size(health_map) - healthy

      %{healthy: healthy, error: error, total: map_size(health_map)}
    end
  end

  defp extract_current_intelligence(state) do
    %{
      threat_indicators: state.threat_indicators,
      pattern_buffer: :queue.to_list(state.pattern_buffer),
      source_health: state.source_health,
      last_correlation: state.last_correlation
    }
  end

  # Helper functions for indicator extraction
  defp assess_financial_health(data) do
    # Placeholder for financial health assessment
    case Map.get(data, :status) do
      "AKTIVNI" -> :healthy
      "V_LIKVIDACI" -> :distressed
      "ZRUSENA" -> :failed
      _ -> :unknown
    end
  end

  defp detect_regulatory_issues(data) do
    # Check for regulatory problems
    issues = []

    issues =
      if Map.get(data, :insolvency_proceedings), do: [:insolvency | issues], else: issues

    issues = if Map.get(data, :court_proceedings), do: [:court_case | issues], else: issues

    issues
  end

  defp extract_threat_names(scans) when is_map(scans) do
    scans
    |> Enum.filter(fn {_engine, result} -> Map.get(result, :detected, false) end)
    |> Enum.map(fn {_engine, result} -> Map.get(result, :result) end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_threat_names(_), do: []

  defp assess_file_reputation(data) do
    positives = Map.get(data, :positives, 0)
    total = Map.get(data, :total, 1)

    case positives / total do
      ratio when ratio > 0.5 -> :malicious
      ratio when ratio > 0.1 -> :suspicious
      _ -> :clean
    end
  end

  defp detect_alert_keywords(data) when is_map(data) do
    alert_keywords = ["alert", "warning", "critical", "urgent", "attention"]
    data_string = data |> Jason.encode!() |> String.downcase()

    Enum.any?(alert_keywords, fn keyword ->
      String.contains?(data_string, keyword)
    end)
  end

  defp detect_alert_keywords(_), do: false

  defp check_high_priority_refresh_due(last_correlation) do
    time_since = DateTime.diff(DateTime.utc_now(), last_correlation, :millisecond)
    time_since >= @high_priority_refresh
  end

  defp execute_high_priority_refresh(_state) do
    Logger.debug("Executing high-priority intelligence refresh")

    # Execute high-priority sources
    @czech_priority_sources
    # Limit to avoid rate limiting
    |> Enum.take(5)
    |> Enum.each(fn source ->
      Task.start(fn ->
        execute_source_refresh(source, :high_priority)
      end)
    end)
  end

  defp execute_standard_refresh(state) do
    Logger.debug("Executing standard intelligence refresh")

    # Execute a subset of sources for standard refresh
    state.active_sources
    # Random subset to distribute load
    |> Enum.take_random(10)
    |> Enum.each(fn source ->
      Task.start(fn ->
        execute_source_refresh(source, :standard)
      end)
    end)
  end

  defp execute_source_refresh(source, priority) do
    # Simple refresh execution - could be enhanced with specific targets
    input = %{query: "status", refresh: true, priority: priority}

    case PrismaticOsintCore.RateLimiter.check_rate_limit(source) do
      :ok ->
        case PrismaticOSINT.execute_tool(source, input) do
          {:ok, _run_id} ->
            Logger.debug("Refreshed source: #{source}")

          {:error, reason} ->
            Logger.warning("Failed to refresh source #{source}: #{inspect(reason)}")
        end

      {:error, :rate_limited} ->
        Logger.debug("Source #{source} rate limited during refresh")
    end
  end

  defp assess_result_quality(result) do
    case result do
      %{status: :completed, result: data} when is_map(data) ->
        case map_size(data) do
          size when size > 10 -> :high
          size when size > 3 -> :medium
          _ -> :low
        end

      %{status: :completed} ->
        :medium

      _ ->
        :low
    end
  end
end
