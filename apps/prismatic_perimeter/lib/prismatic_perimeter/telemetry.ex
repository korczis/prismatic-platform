defmodule PrismaticPerimeter.Telemetry do
  @moduledoc """
  Telemetry event definitions and handlers for Prismatic Perimeter.

  ## Event Prefixes

  All events are prefixed with `[:prismatic_perimeter, ...]`

  ## Available Events

  ### Discovery Events

  - `[:prismatic_perimeter, :discovery, :start]` - Discovery initiated
  - `[:prismatic_perimeter, :discovery, :stop]` - Discovery completed
  - `[:prismatic_perimeter, :discovery, :exception]` - Discovery failed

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
        %{domain: "example.com", depth: :standard}
      )
  """

  use GenServer
  require Logger

  @doc """
  Starts the telemetry handler.
  """
  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticPerimeter.Telemetry.start_link(arg_1)
    result

    iex> PrismaticPerimeter.Telemetry.start_link(arg_2)
    result

    iex> PrismaticPerimeter.Telemetry.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticPerimeter.Telemetry.init([])
    result

    iex> PrismaticPerimeter.Telemetry.init([])
    result

    iex> PrismaticPerimeter.Telemetry.init([])
    result
  """
  def init(_opts) do
    attach_handlers()
    {:ok, %{}}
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
  @doc """
  Emits discovery start given domain and given opts.

    iex> PrismaticPerimeter.Telemetry.emit_discovery_start(arg_1, [])
    result

    iex> PrismaticPerimeter.Telemetry.emit_discovery_start(arg_2, [])
    result

    iex> PrismaticPerimeter.Telemetry.emit_discovery_start(arg_3, [])
    result
  """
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
  @doc """
  Emits discovery stop given domain and given duration ms and given results.

    iex> PrismaticPerimeter.Telemetry.emit_discovery_stop(arg_1, arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Telemetry.emit_discovery_stop(arg_2, arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Telemetry.emit_discovery_stop(arg_3, arg_3, arg_3)
    result
  """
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
  @doc """
  Emits monitor alert given domain and given severity and given details.

    iex> PrismaticPerimeter.Telemetry.emit_monitor_alert(arg_1, arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Telemetry.emit_monitor_alert(arg_2, arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Telemetry.emit_monitor_alert(arg_3, arg_3, arg_3)
    result
  """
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
  @doc """
  Emits ioc match given domain and given ioc type and given severity and given ioc details.

    iex> PrismaticPerimeter.Telemetry.emit_ioc_match(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Telemetry.emit_ioc_match(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Telemetry.emit_ioc_match(arg_3, arg_3, arg_3, arg_3)
    result
  """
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
  @doc """
  Emits compliance finding given domain and given framework and given severity and given category and given finding.

    iex> PrismaticPerimeter.Telemetry.emit_compliance_finding(arg_1, arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Telemetry.emit_compliance_finding(arg_2, arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Telemetry.emit_compliance_finding(arg_3, arg_3, arg_3, arg_3, arg_3)
    result
  """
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
      [:prismatic_perimeter, :risk, :score, :stop]
    ]

    :telemetry.attach_many(
      "prismatic-perimeter-telemetry",
      events,
      &handle_event/4,
      nil
    )
  end

  defp handle_event(event, measurements, metadata, _config) do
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

      _ ->
        :ok
    end
  end
end
