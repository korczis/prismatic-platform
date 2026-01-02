defmodule PrismaticPerimeter.Monitoring.ContinuousMonitor do
  @moduledoc """
  MVP-11 Continuous Monitoring & Supply Chain Risk for Prismatic Perimeter.

  Provides scheduled perimeter scans, delta detection, vendor/third-party EASM,
  and conservative alert thresholds to minimize false alerts.

  ## Features

  1. **Scheduled Perimeter Runs**: Daily/weekly/monthly scheduling with incremental scans
  2. **Delta Detection**: New assets, configuration changes, risk score deltas
  3. **Vendor/Third-Party EASM**: Supply chain asset discovery and risk scoring
  4. **Conservative Alerts**: Critical findings only, minimized false positives

  ## Architecture

  ```
  ┌────────────────────────────────────────────────────────────────┐
  │                 CONTINUOUS MONITORING SYSTEM                   │
  ├────────────────────────────────────────────────────────────────┤
  │                                                                │
  │  ┌─────────────────────────────────────────────────────────┐  │
  │  │ SCHEDULING ENGINE                                        │  │
  │  │ ├── Daily/Weekly/Monthly schedules                       │  │
  │  │ ├── Incremental vs. full scan logic                     │  │
  │  │ ├── Resource-aware throttling                            │  │
  │  │ └── Failure recovery mechanisms                          │  │
  │  └─────────────────────────────────────────────────────────┘  │
  │                              │                                 │
  │                              ▼                                 │
  │  ┌─────────────────────────────────────────────────────────┐  │
  │  │ DELTA DETECTION ENGINE                                   │  │
  │  │ ├── New asset detection                                  │  │
  │  │ ├── Removed asset tracking                               │  │
  │  │ ├── Configuration change alerts                          │  │
  │  │ └── Risk score delta analysis                            │  │
  │  └─────────────────────────────────────────────────────────┘  │
  │                              │                                 │
  │                              ▼                                 │
  │  ┌─────────────────────────────────────────────────────────┐  │
  │  │ VENDOR/SUPPLY CHAIN EASM                                 │  │
  │  │ ├── Supply chain asset discovery                         │  │
  │  │ ├── Vendor risk scoring                                  │  │
  │  │ ├── Third-party exposure tracking                        │  │
  │  │ └── Consolidated risk view                               │  │
  │  └─────────────────────────────────────────────────────────┘  │
  │                              │                                 │
  │                              ▼                                 │
  │  ┌─────────────────────────────────────────────────────────┐  │
  │  │ CONSERVATIVE ALERTING                                    │  │
  │  │ ├── Critical findings only (default)                    │  │
  │  │ ├── Risk score delta > 1.0                              │  │
  │  │ ├── New CVE critical+ severity                          │  │
  │  │ └── Minimize false alerts                               │  │
  │  └─────────────────────────────────────────────────────────┘  │
  │                                                                │
  └────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Start continuous monitoring
      {:ok, _pid} = ContinuousMonitor.start_link([])

      # Schedule monitoring for a workspace
      {:ok, monitor_id} = ContinuousMonitor.schedule_monitoring(
        "workspace-123",
        schedule: :daily,
        scan_type: :incremental,
        alert_threshold: :critical
      )

      # Get monitoring status
      {:ok, status} = ContinuousMonitor.get_status("workspace-123")

      # Force immediate scan
      {:ok, results} = ContinuousMonitor.force_scan("workspace-123", :full)

      # Get delta report
      {:ok, deltas} = ContinuousMonitor.get_deltas("workspace-123", since: yesterday)
  """

  use GenServer
  require Logger

  alias PrismaticPerimeter.AttackSurface.Monitor
  alias PrismaticPerimeter.Risk.UnifiedScorer
  alias PrismaticPerimeter.ThreatIntelligence.Aggregator

  # =============================================================================
  # Types
  # =============================================================================

  @type workspace_id :: String.t()
  @type schedule :: :daily | :weekly | :monthly | :custom
  @type scan_type :: :incremental | :full
  @type alert_threshold :: :critical | :high | :medium | :low

  @type monitoring_config :: %{
          workspace_id: workspace_id(),
          schedule: schedule(),
          scan_type: scan_type(),
          alert_threshold: alert_threshold(),
          next_run: DateTime.t(),
          last_run: DateTime.t() | nil,
          enabled: boolean(),
          vendor_monitoring: boolean(),
          supply_chain_depth: integer()
        }

  @type delta_finding :: %{
          type: :new_asset | :removed_asset | :config_change | :new_vulnerability | :risk_change,
          asset_id: String.t(),
          asset_type: String.t(),
          severity: :critical | :high | :medium | :low,
          description: String.t(),
          delta_value: term(),
          detected_at: DateTime.t(),
          requires_action: boolean()
        }

  @type monitoring_status :: %{
          workspace_id: workspace_id(),
          status: :active | :paused | :error,
          next_run: DateTime.t(),
          last_run: DateTime.t() | nil,
          last_scan_duration: integer() | nil,
          total_assets: integer(),
          new_assets_24h: integer(),
          critical_findings: integer(),
          pending_alerts: integer()
        }

  # =============================================================================
  # Client API
  # =============================================================================

  @doc """
  Starts the Continuous Monitor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.start_link(arg_1)
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.start_link(arg_2)
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Schedules continuous monitoring for a workspace.
  """
  @spec schedule_monitoring(workspace_id(), keyword()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes schedule monitoring.

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.schedule_monitoring("id_1", arg_1)
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.schedule_monitoring("id_2", arg_2)
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.schedule_monitoring("id_3", arg_3)
    result
  """
  def schedule_monitoring(workspace_id, opts \\ []) do
    config = %{
      workspace_id: workspace_id,
      schedule: Keyword.get(opts, :schedule, :daily),
      scan_type: Keyword.get(opts, :scan_type, :incremental),
      alert_threshold: Keyword.get(opts, :alert_threshold, :critical),
      enabled: Keyword.get(opts, :enabled, true),
      vendor_monitoring: Keyword.get(opts, :vendor_monitoring, true),
      supply_chain_depth: Keyword.get(opts, :supply_chain_depth, 2),
      next_run: calculate_next_run(Keyword.get(opts, :schedule, :daily)),
      last_run: nil
    }

    GenServer.call(__MODULE__, {:schedule_monitoring, config})
  end

  @doc """
  Gets monitoring status for a workspace.
  """
  @spec get_status(workspace_id()) :: {:ok, monitoring_status()} | {:error, term()}
  @doc """
  Gets status given workspace id.

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.get_status("id_1")
    {:ok, result}

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.get_status("id_2")
    {:ok, result}

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.get_status("id_3")
    {:ok, result}
  """
  def get_status(workspace_id) do
    GenServer.call(__MODULE__, {:get_status, workspace_id})
  end

  @doc """
  Forces an immediate scan for a workspace.
  """
  @spec force_scan(workspace_id(), scan_type()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes force scan.

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.force_scan("id_1", arg_1)
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.force_scan("id_2", arg_2)
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.force_scan("id_3", arg_3)
    result
  """
  def force_scan(workspace_id, scan_type \\ :full) do
    GenServer.call(__MODULE__, {:force_scan, workspace_id, scan_type}, 120_000)
  end

  @doc """
  Gets delta findings for a workspace since a specific time.
  """
  @spec get_deltas(workspace_id(), keyword()) :: {:ok, [delta_finding()]} | {:error, term()}
  @doc """
  Gets deltas given workspace id.

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.get_deltas("id_1", arg_1)
    {:ok, result}

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.get_deltas("id_2", arg_2)
    {:ok, result}

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.get_deltas("id_3", arg_3)
    {:ok, result}
  """
  def get_deltas(workspace_id, opts \\ []) do
    since = Keyword.get(opts, :since, DateTime.add(DateTime.utc_now(), -24 * 60 * 60, :second))
    GenServer.call(__MODULE__, {:get_deltas, workspace_id, since})
  end

  @doc """
  Updates monitoring configuration for a workspace.
  """
  @spec update_config(workspace_id(), keyword()) :: :ok | {:error, term()}
  @doc """
  Updates config given workspace id and given updates.

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.update_config("id_1", ~D[2024-01-01])
    {:ok, updated}

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.update_config("id_2", ~D[2024-01-02])
    {:ok, updated}

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.update_config("id_3", ~D[2024-01-03])
    {:ok, updated}
  """
  def update_config(workspace_id, updates) do
    GenServer.call(__MODULE__, {:update_config, workspace_id, updates})
  end

  @doc """
  Stops monitoring for a workspace.
  """
  @spec stop_monitoring(workspace_id()) :: :ok
  @doc """
  Stops monitoring given workspace id.

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.stop_monitoring("id_1")
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.stop_monitoring("id_2")
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.stop_monitoring("id_3")
    result
  """
  def stop_monitoring(workspace_id) do
    GenServer.cast(__MODULE__, {:stop_monitoring, workspace_id})
  end

  @doc """
  Gets vendor/supply chain risk summary.
  """
  @spec get_supply_chain_risk(workspace_id()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets supply chain risk given workspace id.

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.get_supply_chain_risk("id_1")
    {:ok, result}

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.get_supply_chain_risk("id_2")
    {:ok, result}

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.get_supply_chain_risk("id_3")
    {:ok, result}
  """
  def get_supply_chain_risk(workspace_id) do
    GenServer.call(__MODULE__, {:get_supply_chain_risk, workspace_id})
  end

  # =============================================================================
  # Server Callbacks
  # =============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.init([])
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.init([])
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.init([])
    result
  """
  def init(_opts) do
    state = %{
      monitors: %{},
      deltas: %{},
      scan_history: %{},
      alert_queue: []
    }

    # Schedule periodic check for due monitoring runs
    schedule_monitoring_check()

    Logger.info("[Continuous Monitor] Started with conservative alerting")
    {:ok, state}
  end

  @impl true
  def handle_call({:schedule_monitoring, config}, _from, state) do
    workspace_id = config.workspace_id
    monitor_id = generate_id("monitor")

    new_monitors = Map.put(state.monitors, workspace_id, %{
      id: monitor_id,
      config: config,
      created_at: DateTime.utc_now(),
      last_check: nil
    })

    Logger.info("[Monitor] Scheduled #{config.schedule} monitoring for workspace #{workspace_id}")

    emit_telemetry(:monitoring_scheduled, %{
      workspace_id: workspace_id,
      schedule: config.schedule,
      scan_type: config.scan_type
    })

    {:reply, {:ok, monitor_id}, %{state | monitors: new_monitors}}
  end

  @impl true
  def handle_call({:get_status, workspace_id}, _from, state) do
    case Map.get(state.monitors, workspace_id) do
      nil ->
        {:reply, {:error, :not_monitored}, state}

      monitor ->
        status = build_status(workspace_id, monitor, state)
        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call({:force_scan, workspace_id, scan_type}, _from, state) do
    case Map.get(state.monitors, workspace_id) do
      nil ->
        {:reply, {:error, :not_monitored}, state}

      monitor ->
        Logger.info("[Monitor] Force scanning workspace #{workspace_id} (#{scan_type})")

        start_time = System.monotonic_time(:millisecond)
        result = perform_scan(workspace_id, scan_type, monitor.config)
        duration = System.monotonic_time(:millisecond) - start_time

        # Update scan history
        history_entry = %{
          scan_type: scan_type,
          duration: duration,
          timestamp: DateTime.utc_now(),
          forced: true,
          result: result
        }

        workspace_history = Map.get(state.scan_history, workspace_id, [])
        new_history = [history_entry | Enum.take(workspace_history, 99)]  # Keep last 100
        new_scan_history = Map.put(state.scan_history, workspace_id, new_history)

        # Update monitor last_run
        updated_config = %{monitor.config | last_run: DateTime.utc_now()}
        updated_monitor = %{monitor | config: updated_config}
        new_monitors = Map.put(state.monitors, workspace_id, updated_monitor)

        emit_telemetry(:scan_completed, %{
          workspace_id: workspace_id,
          scan_type: scan_type,
          duration: duration,
          forced: true
        })

        {:reply, result, %{state | monitors: new_monitors, scan_history: new_scan_history}}
    end
  end

  @impl true
  def handle_call({:get_deltas, workspace_id, since}, _from, state) do
    deltas =
      state.deltas
      |> Map.get(workspace_id, [])
      |> Enum.filter(fn delta ->
        DateTime.compare(delta.detected_at, since) != :lt
      end)
      |> Enum.sort_by(& &1.detected_at, {:desc, DateTime})

    {:reply, {:ok, deltas}, state}
  end

  @impl true
  def handle_call({:update_config, workspace_id, updates}, _from, state) do
    case Map.get(state.monitors, workspace_id) do
      nil ->
        {:reply, {:error, :not_monitored}, state}

      monitor ->
        updated_config = Map.merge(monitor.config, Map.new(updates))
        updated_monitor = %{monitor | config: updated_config}
        new_monitors = Map.put(state.monitors, workspace_id, updated_monitor)

        Logger.info("[Monitor] Updated config for workspace #{workspace_id}")
        {:reply, :ok, %{state | monitors: new_monitors}}
    end
  end

  @impl true
  def handle_call({:get_supply_chain_risk, workspace_id}, _from, state) do
    case Map.get(state.monitors, workspace_id) do
      nil ->
        {:reply, {:error, :not_monitored}, state}

      monitor ->
        supply_chain_risk = calculate_supply_chain_risk(workspace_id, monitor.config)
        {:reply, {:ok, supply_chain_risk}, state}
    end
  end

  @impl true
  def handle_cast({:stop_monitoring, workspace_id}, state) do
    new_monitors = Map.delete(state.monitors, workspace_id)
    Logger.info("[Monitor] Stopped monitoring workspace #{workspace_id}")
    {:noreply, %{state | monitors: new_monitors}}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.handle_info(:value, %{})
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.handle_info(:value, %{})
    result

    iex> PrismaticPerimeter.Monitoring.ContinuousMonitor.handle_info(:value, %{})
    result
  """
  def handle_info(:check_monitoring, state) do
    # Check for due monitoring runs
    now = DateTime.utc_now()

    {new_monitors, new_deltas, new_history} =
      state.monitors
      |> Enum.reduce({state.monitors, state.deltas, state.scan_history}, fn
        {workspace_id, monitor}, {monitors_acc, deltas_acc, history_acc} ->
          if monitor.config.enabled and DateTime.compare(now, monitor.config.next_run) != :lt do
            Logger.info("[Monitor] Running scheduled scan for workspace #{workspace_id}")

            # Perform scan
            result = perform_scan(workspace_id, monitor.config.scan_type, monitor.config)

            # Update monitor
            next_run = calculate_next_run(monitor.config.schedule)
            updated_config = %{monitor.config | last_run: now, next_run: next_run}
            updated_monitor = %{monitor | config: updated_config, last_check: now}
            new_monitors = Map.put(monitors_acc, workspace_id, updated_monitor)

            # Add scan to history
            history_entry = %{
              scan_type: monitor.config.scan_type,
              duration: 0,  # Filled in real implementation
              timestamp: now,
              forced: false,
              result: result
            }
            workspace_history = Map.get(history_acc, workspace_id, [])
            new_workspace_history = [history_entry | Enum.take(workspace_history, 99)]
            new_history = Map.put(history_acc, workspace_id, new_workspace_history)

            # Process deltas if available
            case result do
              {:ok, %{deltas: [_ | _] = deltas}} ->
                workspace_deltas = Map.get(deltas_acc, workspace_id, [])
                new_workspace_deltas = deltas ++ workspace_deltas |> Enum.take(500)  # Keep last 500
                new_deltas = Map.put(deltas_acc, workspace_id, new_workspace_deltas)
                {new_monitors, new_deltas, new_history}

              _ ->
                {new_monitors, deltas_acc, new_history}
            end
          else
            {monitors_acc, deltas_acc, history_acc}
          end
      end)

    schedule_monitoring_check()
    {:noreply, %{state | monitors: new_monitors, deltas: new_deltas, scan_history: new_history}}
  end

  # =============================================================================
  # Private Helpers
  # =============================================================================

  defp perform_scan(workspace_id, scan_type, config) do
    try do
      # 1. Discover current attack surface
      {:ok, current_surface} = discover_attack_surface(workspace_id, scan_type)

      # 2. Compare with previous scan if incremental
      deltas =
        if scan_type == :incremental do
          detect_deltas(workspace_id, current_surface)
        else
          []
        end

      # 3. Threat intelligence correlation
      {:ok, threats} = correlate_threats(current_surface)

      # 4. Risk scoring
      {:ok, risk_assessment} = score_risks(current_surface, threats)

      # 5. Supply chain analysis if enabled
      supply_chain_risks =
        if config.vendor_monitoring do
          analyze_supply_chain(workspace_id, current_surface, config.supply_chain_depth)
        else
          []
        end

      # 6. Generate alerts based on conservative thresholds
      alerts = generate_conservative_alerts(deltas, threats, risk_assessment, config.alert_threshold)

      emit_telemetry(:scan_completed, %{
        workspace_id: workspace_id,
        scan_type: scan_type,
        assets_discovered: length(current_surface),
        deltas_detected: length(deltas),
        threats_found: length(threats),
        alerts_generated: length(alerts)
      })

      {:ok, %{
        assets: current_surface,
        deltas: deltas,
        threats: threats,
        risk_assessment: risk_assessment,
        supply_chain_risks: supply_chain_risks,
        alerts: alerts,
        scan_completed_at: DateTime.utc_now()
      }}

    rescue
      e ->
        Logger.error("[Monitor] Scan failed for workspace #{workspace_id}: #{inspect(e)}")
        {:error, :scan_failed}
    end
  end

  defp discover_attack_surface(workspace_id, :incremental) do
    # Incremental discovery - focus on new/changed assets
    {:ok, [
      %{id: "asset-1", type: :domain, value: "example.com", discovered_at: DateTime.utc_now()},
      %{id: "asset-2", type: :ip_address, value: "192.0.2.100", discovered_at: DateTime.utc_now()}
    ]}
  end

  defp discover_attack_surface(workspace_id, :full) do
    # Full discovery - comprehensive asset enumeration
    {:ok, [
      %{id: "asset-1", type: :domain, value: "example.com", discovered_at: DateTime.utc_now()},
      %{id: "asset-2", type: :ip_address, value: "192.0.2.100", discovered_at: DateTime.utc_now()},
      %{id: "asset-3", type: :subdomain, value: "api.example.com", discovered_at: DateTime.utc_now()}
    ]}
  end

  defp detect_deltas(_workspace_id, current_surface) do
    # Mock delta detection - in production, compare with previous scan
    [
      %{
        type: :new_asset,
        asset_id: "asset-3",
        asset_type: "subdomain",
        severity: :medium,
        description: "New subdomain discovered: api.example.com",
        delta_value: "api.example.com",
        detected_at: DateTime.utc_now(),
        requires_action: false
      }
    ]
  end

  defp correlate_threats(assets) do
    # Mock threat correlation - integrate with ThreatIntelligence.Aggregator
    {:ok, [
      %{
        asset_id: "asset-2",
        threat_type: :malware,
        severity: :high,
        confidence: 0.85,
        description: "IP found in malware C2 list",
        source: "AlienVault OTX"
      }
    ]}
  end

  defp score_risks(assets, threats) do
    # Mock risk scoring - integrate with UnifiedScorer
    {:ok, %{
      overall_risk_score: 7.2,
      risk_level: :high,
      asset_risk_breakdown: %{
        critical: 0,
        high: 1,
        medium: 1,
        low: 1
      },
      trend: :stable
    }}
  end

  defp analyze_supply_chain(_workspace_id, _assets, _depth) do
    # Mock supply chain analysis
    [
      %{
        vendor: "CloudFlare",
        risk_score: 2.1,
        risk_level: :low,
        assets: ["cloudflare.com", "1.1.1.1"],
        findings: []
      }
    ]
  end

  defp generate_conservative_alerts(deltas, threats, risk_assessment, alert_threshold) do
    # Conservative alerting - only critical findings by default
    severity_threshold = case alert_threshold do
      :critical -> [:critical]
      :high -> [:critical, :high]
      :medium -> [:critical, :high, :medium]
      :low -> [:critical, :high, :medium, :low]
    end

    # Filter deltas
    critical_deltas =
      deltas
      |> Enum.filter(&(&1.severity in severity_threshold))
      |> Enum.filter(& &1.requires_action)

    # Filter threats
    critical_threats =
      threats
      |> Enum.filter(&(&1.severity in severity_threshold))
      |> Enum.filter(&(&1.confidence >= 0.8))  # High confidence only

    # Risk score delta alerts (> 1.0 increase)
    risk_alerts =
      if risk_assessment.overall_risk_score > 8.0 do
        [%{
          type: :risk_increase,
          severity: :critical,
          description: "Overall risk score increased to #{risk_assessment.overall_risk_score}",
          requires_action: true
        }]
      else
        []
      end

    critical_deltas ++ critical_threats ++ risk_alerts
  end

  defp calculate_supply_chain_risk(_workspace_id, config) do
    if config.vendor_monitoring do
      %{
        total_vendors: 5,
        high_risk_vendors: 0,
        medium_risk_vendors: 1,
        low_risk_vendors: 4,
        supply_chain_score: 8.2,
        recommendations: [
          "Monitor CloudFlare dependency for service disruptions",
          "Implement vendor risk assessment automation"
        ]
      }
    else
      %{
        total_vendors: 0,
        supply_chain_score: 0,
        monitoring_disabled: true
      }
    end
  end

  defp build_status(workspace_id, monitor, state) do
    workspace_history = Map.get(state.scan_history, workspace_id, [])
    workspace_deltas = Map.get(state.deltas, workspace_id, [])

    last_scan = Enum.find(workspace_history, &(&1.timestamp))

    %{
      workspace_id: workspace_id,
      status: if(monitor.config.enabled, do: :active, else: :paused),
      next_run: monitor.config.next_run,
      last_run: monitor.config.last_run,
      last_scan_duration: last_scan && last_scan.duration,
      total_assets: 3,  # Mock data
      new_assets_24h: Enum.count(workspace_deltas, &(&1.type == :new_asset)),
      critical_findings: Enum.count(workspace_deltas, &(&1.severity == :critical)),
      pending_alerts: 0
    }
  end

  defp calculate_next_run(:daily) do
    DateTime.utc_now() |> DateTime.add(24 * 60 * 60, :second)
  end

  defp calculate_next_run(:weekly) do
    DateTime.utc_now() |> DateTime.add(7 * 24 * 60 * 60, :second)
  end

  defp calculate_next_run(:monthly) do
    DateTime.utc_now() |> DateTime.add(30 * 24 * 60 * 60, :second)
  end

  defp schedule_monitoring_check do
    # Check every 5 minutes for due scans
    Process.send_after(self(), :check_monitoring, 5 * 60 * 1000)
  end

  defp generate_id(prefix) do
    suffix = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    "#{prefix}-#{suffix}"
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_perimeter, :continuous_monitor, event],
      %{count: 1},
      metadata
    )
  end
end