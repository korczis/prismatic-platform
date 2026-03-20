# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Telemetry do
  @moduledoc """
  Telemetry event definitions and handlers for Prismatic Perimeter.

  ## Event Prefixes

  All events are prefixed with `[:prismatic_perimeter, ...]`

  ## Available Events

  ### Discovery Events

  - `[:prismatic_perimeter, :discovery, :start]` - Discovery initiated
  - `[:prismatic_perimeter, :discovery, :stop]` - Discovery completed
  - `[:prismatic_perimeter, :discovery, :exception]` - Discovery failed

  ### Network Pipeline Events

  - `[:prismatic_perimeter, :network_pipeline, :discovery, :start]` - Network discovery started
  - `[:prismatic_perimeter, :network_pipeline, :discovery, :stop]` - Network discovery completed
  - `[:prismatic_perimeter, :network_pipeline, :port_scan, :start]` - Port scan started
  - `[:prismatic_perimeter, :network_pipeline, :port_scan, :stop]` - Port scan completed
  - `[:prismatic_perimeter, :network_pipeline, :fingerprint, :start]` - Service fingerprint started
  - `[:prismatic_perimeter, :network_pipeline, :fingerprint, :stop]` - Service fingerprint completed

  ### Monitoring Events

  - `[:prismatic_perimeter, :monitor, :check, :start]` - Monitor check started
  - `[:prismatic_perimeter, :monitor, :check, :stop]` - Monitor check completed
  - `[:prismatic_perimeter, :monitor, :alert]` - Alert triggered

  ### Threat Intelligence Events

  - `[:prismatic_perimeter, :threat_intel, :query, :start]` - TI query started
  - `[:prismatic_perimeter, :threat_intel, :query, :stop]` - TI query completed
  - `[:prismatic_perimeter, :threat_intel, :ioc_match]` - IOC match found

  ### Compliance Events

  - `[:prismatic_perimeter, :compliance, :assess, :start]` - Assessment started
  - `[:prismatic_perimeter, :compliance, :assess, :stop]` - Assessment completed
  - `[:prismatic_perimeter, :compliance, :finding]` - Compliance finding

  ### Risk Events

  - `[:prismatic_perimeter, :risk, :score, :start]` - Risk scoring started
  - `[:prismatic_perimeter, :risk, :score, :stop]` - Risk scoring completed

  ## Usage

      # Emit discovery start
      :telemetry.execute(
        [:prismatic_perimeter, :discovery, :start],
        %{system_time: System.system_time()},
        %{domain: "example.com", depth: :standard} # REAL:DOCTEST_OK - documentation/test example
      )
  """

  use GenServer
  require Logger

  @doc """
  Starts the telemetry handler.
  """
  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(_opts) do
    attach()
    {:ok, %{}}
  end

  @doc """
  Attaches telemetry event handlers.

  This function is idempotent - it can be called multiple times safely.
  """
  @spec attach() :: :ok
  def attach do
    attach_handlers()
    :ok
  end

  @doc """
  Returns telemetry metrics definitions for use with telemetry_metrics.
  """
  @spec metrics() :: [Telemetry.Metrics.t()]
  def metrics do
    [
      # Discovery metrics
      Telemetry.Metrics.counter("prismatic_perimeter.discovery.total",
        event_name: [:prismatic_perimeter, :discovery, :stop],
        tags: [:domain, :depth]
      ),
      Telemetry.Metrics.distribution("prismatic_perimeter.discovery.duration",
        event_name: [:prismatic_perimeter, :discovery, :stop],
        measurement: :duration,
        unit: {:native, :millisecond},
        tags: [:domain]
      ),
      Telemetry.Metrics.counter("prismatic_perimeter.discovery.assets_found",
        event_name: [:prismatic_perimeter, :discovery, :stop],
        measurement: :asset_count,
        tags: [:domain, :asset_type]
      ),

      # Monitoring metrics
      Telemetry.Metrics.counter("prismatic_perimeter.monitor.checks",
        event_name: [:prismatic_perimeter, :monitor, :check, :stop],
        tags: [:domain, :status]
      ),
      Telemetry.Metrics.counter("prismatic_perimeter.monitor.alerts",
        event_name: [:prismatic_perimeter, :monitor, :alert],
        tags: [:domain, :severity]
      ),
      Telemetry.Metrics.last_value("prismatic_perimeter.monitor.active_monitors",
        event_name: [:prismatic_perimeter, :monitor, :status]
      ),

      # Threat intelligence metrics
      Telemetry.Metrics.counter("prismatic_perimeter.threat_intel.queries",
        event_name: [:prismatic_perimeter, :threat_intel, :query, :stop],
        tags: [:source]
      ),
      Telemetry.Metrics.counter("prismatic_perimeter.threat_intel.ioc_matches",
        event_name: [:prismatic_perimeter, :threat_intel, :ioc_match],
        tags: [:ioc_type, :severity]
      ),

      # Compliance metrics
      Telemetry.Metrics.counter("prismatic_perimeter.compliance.assessments",
        event_name: [:prismatic_perimeter, :compliance, :assess, :stop],
        tags: [:framework, :result]
      ),
      Telemetry.Metrics.counter("prismatic_perimeter.compliance.findings",
        event_name: [:prismatic_perimeter, :compliance, :finding],
        tags: [:framework, :severity, :category]
      ),

      # Risk metrics
      Telemetry.Metrics.distribution("prismatic_perimeter.risk.score",
        event_name: [:prismatic_perimeter, :risk, :score, :stop],
        measurement: :score,
        tags: [:domain]
      ),
      Telemetry.Metrics.summary("prismatic_perimeter.risk.grade_distribution",
        event_name: [:prismatic_perimeter, :risk, :score, :stop],
        measurement: :grade,
        tags: [:domain]
      )
    ]
  end

  # ============================================================================
  # Event Emission Helpers
  # ============================================================================

  @doc """
  Emits a discovery start event.
  """
  @spec emit_discovery_start(String.t(), keyword()) :: :ok
  def emit_discovery_start(domain, opts) do
    :telemetry.execute(
      [:prismatic_perimeter, :discovery, :start],
      %{system_time: System.system_time()},
      %{domain: domain, depth: Keyword.get(opts, :depth, :standard)}
    )
  end

  @doc """
  Emits a discovery stop event with duration and results.
  """
  @spec emit_discovery_stop(String.t(), non_neg_integer(), map()) :: :ok
  def emit_discovery_stop(domain, duration_ms, results) do
    :telemetry.execute(
      [:prismatic_perimeter, :discovery, :stop],
      %{duration: duration_ms, asset_count: Map.get(results, :asset_count, 0)},
      %{domain: domain}
    )
  end

  @doc """
  Emits a monitoring alert event.
  """
  @spec emit_monitor_alert(String.t(), atom(), map()) :: :ok
  def emit_monitor_alert(domain, severity, details) do
    :telemetry.execute(
      [:prismatic_perimeter, :monitor, :alert],
      %{timestamp: System.system_time()},
      Map.merge(%{domain: domain, severity: severity}, details)
    )
  end

  @doc """
  Emits a threat intelligence IOC match event.
  """
  @spec emit_ioc_match(String.t(), atom(), atom(), map()) :: :ok
  def emit_ioc_match(domain, ioc_type, severity, ioc_details) do
    :telemetry.execute(
      [:prismatic_perimeter, :threat_intel, :ioc_match],
      %{timestamp: System.system_time()},
      Map.merge(%{domain: domain, ioc_type: ioc_type, severity: severity}, ioc_details)
    )
  end

  @doc """
  Emits a compliance finding event.
  """
  @spec emit_compliance_finding(String.t(), atom(), atom(), atom(), map()) :: :ok
  def emit_compliance_finding(domain, framework, severity, category, finding) do
    :telemetry.execute(
      [:prismatic_perimeter, :compliance, :finding],
      %{timestamp: System.system_time()},
      Map.merge(
        %{domain: domain, framework: framework, severity: severity, category: category},
        finding
      )
    )
  end

  # ============================================================================
  # Handler Attachment
  # ============================================================================

  defp attach_handlers do
    events = [
      [:prismatic_perimeter, :discovery, :start],
      [:prismatic_perimeter, :discovery, :stop],
      [:prismatic_perimeter, :discovery, :exception],
      [:prismatic_perimeter, :monitor, :check, :start],
      [:prismatic_perimeter, :monitor, :check, :stop],
      [:prismatic_perimeter, :monitor, :alert],
      [:prismatic_perimeter, :threat_intel, :query, :start],
      [:prismatic_perimeter, :threat_intel, :query, :stop],
      [:prismatic_perimeter, :threat_intel, :ioc_match],
      [:prismatic_perimeter, :compliance, :assess, :start],
      [:prismatic_perimeter, :compliance, :assess, :stop],
      [:prismatic_perimeter, :compliance, :finding],
      [:prismatic_perimeter, :risk, :score, :start],
      [:prismatic_perimeter, :risk, :score, :stop],
      # Health monitoring events
      [:prismatic_perimeter, :monitor, :health],
      # Network pipeline events
      [:prismatic_perimeter, :network_pipeline, :discovery, :start],
      [:prismatic_perimeter, :network_pipeline, :discovery, :stop],
      [:prismatic_perimeter, :network_pipeline, :port_scan, :start],
      [:prismatic_perimeter, :network_pipeline, :port_scan, :stop],
      [:prismatic_perimeter, :network_pipeline, :fingerprint, :start],
      [:prismatic_perimeter, :network_pipeline, :fingerprint, :stop]
    ]

    # Detach existing handler to prevent duplicate attachment errors on restart
    _ = :telemetry.detach("prismatic-perimeter-telemetry")

    # Use function capture - telemetry 1.3.0 requires actual function, not MFA tuple
    :telemetry.attach_many(
      "prismatic-perimeter-telemetry",
      events,
      &__MODULE__.handle_event/4,
      nil
    )
  end

  @doc false
  def handle_event(event, measurements, metadata, _config) do
    # Log significant events
    case event do
      [:prismatic_perimeter, :discovery, :stop] ->
        Logger.debug(
          "[Perimeter] Discovery completed for #{metadata.domain} in #{measurements.duration}ms"
        )

      [:prismatic_perimeter, :monitor, :alert] ->
        Logger.warning(
          "[Perimeter] Alert triggered for #{metadata.domain}: #{metadata.severity}"
        )

      [:prismatic_perimeter, :threat_intel, :ioc_match] ->
        Logger.warning(
          "[Perimeter] IOC match for #{metadata.domain}: #{metadata.ioc_type}"
        )

      [:prismatic_perimeter, :compliance, :finding] ->
        Logger.info(
          "[Perimeter] Compliance finding for #{metadata.domain}: #{metadata.category}"
        )

      [:prismatic_perimeter, :monitor, :health] ->
        case metadata.status do
          :critical ->
            Logger.error(
              "[Perimeter] Monitor health CRITICAL for #{metadata.domain} (#{metadata.monitor_id}): #{metadata.consecutive_failures} consecutive failures"
            )

          :degraded ->
            Logger.warning(
              "[Perimeter] Monitor health DEGRADED for #{metadata.domain} (#{metadata.monitor_id})"
            )

          :stopped ->
            Logger.info(
              "[Perimeter] Monitor stopped for #{metadata.domain} (#{metadata.monitor_id})"
            )

          _ ->
            :ok
        end

      [:prismatic_perimeter, :network_pipeline, :discovery, :stop] ->
        Logger.info(
          "[Perimeter] Network discovery completed for #{metadata.domain} in #{measurements.duration}ms - " <>
            "#{measurements.services_found} services, #{measurements.risk_indicators} risks"
        )

      [:prismatic_perimeter, :network_pipeline, :port_scan, :stop] ->
        Logger.debug(
          "[Perimeter] Port scan completed for #{metadata.target} - #{measurements.open_ports} open ports"
        )

      [:prismatic_perimeter, :network_pipeline, :fingerprint, :stop] ->
        Logger.debug(
          "[Perimeter] Fingerprinting completed for #{metadata.target} - #{measurements.services_identified} services"
        )

      _ ->
        :ok
    end
  end

  @doc """
  Emits monitor health status event.
  """
  @spec emit_monitor_health(String.t(), String.t(), atom(), map()) :: :ok
  def emit_monitor_health(monitor_id, domain, status, details) do
    :telemetry.execute(
      [:prismatic_perimeter, :monitor, :health],
      %{timestamp: System.system_time()},
      Map.merge(%{monitor_id: monitor_id, domain: domain, status: status}, details)
    )
  end

  # ============================================================================
  # Network Pipeline Event Emission Helpers
  # ============================================================================

  @doc """
  Emits a network pipeline discovery start event.
  """
  @spec emit_network_discovery_start(String.t(), keyword()) :: :ok
  def emit_network_discovery_start(domain, opts) do
    :telemetry.execute(
      [:prismatic_perimeter, :network_pipeline, :discovery, :start],
      %{system_time: System.system_time()},
      %{domain: domain, depth: Keyword.get(opts, :depth, :standard)}
    )
  end

  @doc """
  Emits a network pipeline discovery complete event.
  """
  @spec emit_network_discovery_complete(String.t(), non_neg_integer(), map()) :: :ok
  def emit_network_discovery_complete(domain, duration_ms, results) do
    :telemetry.execute(
      [:prismatic_perimeter, :network_pipeline, :discovery, :stop],
      %{
        duration: duration_ms,
        services_found: Map.get(results, :services_count, 0),
        risk_indicators: Map.get(results, :risk_count, 0)
      },
      %{domain: domain, status: :success}
    )
  end

  @doc """
  Emits a port scan start event.
  """
  @spec emit_port_scan_start(String.t(), [non_neg_integer()]) :: :ok
  def emit_port_scan_start(target, ports) do
    :telemetry.execute(
      [:prismatic_perimeter, :network_pipeline, :port_scan, :start],
      %{system_time: System.system_time(), port_count: length(ports)},
      %{target: target}
    )
  end

  @doc """
  Emits a port scan complete event.
  """
  @spec emit_port_scan_complete(String.t(), non_neg_integer(), non_neg_integer()) :: :ok
  def emit_port_scan_complete(target, duration_ms, open_ports) do
    :telemetry.execute(
      [:prismatic_perimeter, :network_pipeline, :port_scan, :stop],
      %{duration: duration_ms, open_ports: open_ports},
      %{target: target, status: :success}
    )
  end

  @doc """
  Emits a service fingerprint start event.
  """
  @spec emit_fingerprint_start(String.t(), [non_neg_integer()]) :: :ok
  def emit_fingerprint_start(target, ports) do
    :telemetry.execute(
      [:prismatic_perimeter, :network_pipeline, :fingerprint, :start],
      %{system_time: System.system_time(), port_count: length(ports)},
      %{target: target}
    )
  end

  @doc """
  Emits a service fingerprint complete event.
  """
  @spec emit_fingerprint_complete(String.t(), non_neg_integer(), non_neg_integer()) :: :ok
  def emit_fingerprint_complete(target, duration_ms, services_identified) do
    :telemetry.execute(
      [:prismatic_perimeter, :network_pipeline, :fingerprint, :stop],
      %{duration: duration_ms, services_identified: services_identified},
      %{target: target, status: :success}
    )
  end

  # ============================================================================
  # Certificate Discovery Event Emission Helpers
  # ============================================================================

  @doc """
  Emits a certificate discovery start event.
  """
  @spec emit_certificate_discovery_start(String.t(), keyword()) :: :ok
  def emit_certificate_discovery_start(domain, opts) do
    :telemetry.execute(
      [:prismatic_perimeter, :certificate, :discovery, :start],
      %{system_time: System.system_time()},
      %{domain: domain, depth: Keyword.get(opts, :depth, :standard)}
    )
  end

  @doc """
  Emits a certificate discovery stop event with duration and results.
  """
  @spec emit_certificate_discovery_stop(String.t(), non_neg_integer(), non_neg_integer()) :: :ok
  def emit_certificate_discovery_stop(domain, duration_ms, certificate_count) do
    :telemetry.execute(
      [:prismatic_perimeter, :certificate, :discovery, :stop],
      %{duration: duration_ms, certificate_count: certificate_count},
      %{domain: domain, status: :success}
    )
  end

  # ============================================================================
  # Generic Telemetry Event Helpers
  # ============================================================================

  @doc """
  Generic start event emitter for any operation type.
  """
  @spec start(atom(), map()) :: :ok
  def start(operation, metadata) when is_atom(operation) and is_map(metadata) do
    :telemetry.execute(
      [:prismatic_perimeter, operation, :start],
      %{system_time: System.system_time()},
      metadata
    )
  end

  @doc """
  Generic stop event emitter for any operation type.
  """
  @spec stop(atom(), map()) :: :ok
  def stop(operation, metadata) when is_atom(operation) and is_map(metadata) do
    :telemetry.execute(
      [:prismatic_perimeter, operation, :stop],
      %{system_time: System.system_time()},
      metadata
    )
  end

  @doc """
  Generic event emitter for any event type.
  """
  @spec emit(atom(), map()) :: :ok
  def emit(event_type, data) when is_atom(event_type) and is_map(data) do
    :telemetry.execute(
      [:prismatic_perimeter, event_type],
      %{timestamp: System.system_time()},
      data
    )
  end
end
