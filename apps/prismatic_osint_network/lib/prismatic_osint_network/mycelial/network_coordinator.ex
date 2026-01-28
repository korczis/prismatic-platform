defmodule PrismaticOsintNetwork.Mycelial.NetworkCoordinator do
  @moduledoc """
  Mycelial Network Coordinator for Network OSINT Operations.

  Coordinates dark/network scanning tools, manages tool health,
  correlates scan results across tools, and maintains stealth
  awareness during reconnaissance operations.

  ## Tool Similarity Groups

  - **Port Scanners**: {masscan, nmap} - Share target lists, result correlation
  - **Subdomain Discovery**: {subfinder, amass} - Share discovered domains, dedup
  - **HTTP Probing**: {nuclei, httpx} - Share live hosts, vulnerability correlation
  - **Reconnaissance**: {theharvester, recon_ng} - Share entity findings

  ## Coordination Capabilities

  - **Result Correlation**: Cross-tool result fusion and deduplication
  - **Rate Limit Coordination**: Prevent detection through coordinated timing
  - **Tool Health Monitoring**: Track tool availability and performance
  - **Stealth Mode**: Timing jitter, IP rotation awareness, scan pacing
  - **Result Deduplication**: Unified view from multiple scan tools

  ## Mycelial Signals

  - `:tool_degraded` - Scanning tool health below threshold
  - `:scan_complete` - Scan completed with results summary
  - `:target_discovered` - New target found during reconnaissance
  - `:rate_limit_approaching` - Rate limit threshold near for a tool
  - `:stealth_violation` - Scan pattern may have been detected

  ## Usage

      # Get coordinator health
      {:ok, health} = NetworkCoordinator.get_domain_health()

      # Get similar tools for a given tool
      tools = NetworkCoordinator.get_similar_tools(:nmap)

      # Correlate results from multiple scans
      {:ok, correlated} = NetworkCoordinator.correlate_results(scan_results)

      # Check stealth status
      {:ok, status} = NetworkCoordinator.stealth_status()
  """

  use GenServer
  require Logger

  # Tool configuration
  @tools %{
    nmap: %{
      type: :port_scanner,
      group: :port_scanners,
      binary: "nmap",
      rate_limit: %{max_per_minute: 10, cooldown_ms: 6000},
      stealth_profile: :moderate
    },
    masscan: %{
      type: :port_scanner,
      group: :port_scanners,
      binary: "masscan",
      rate_limit: %{max_per_minute: 5, cooldown_ms: 12_000},
      stealth_profile: :aggressive
    },
    subfinder: %{
      type: :subdomain_discovery,
      group: :subdomain_discovery,
      binary: "subfinder",
      rate_limit: %{max_per_minute: 20, cooldown_ms: 3000},
      stealth_profile: :passive
    },
    amass: %{
      type: :subdomain_discovery,
      group: :subdomain_discovery,
      binary: "amass",
      rate_limit: %{max_per_minute: 15, cooldown_ms: 4000},
      stealth_profile: :moderate
    },
    nuclei: %{
      type: :vulnerability_scanner,
      group: :http_probing,
      binary: "nuclei",
      rate_limit: %{max_per_minute: 30, cooldown_ms: 2000},
      stealth_profile: :moderate
    },
    httpx: %{
      type: :http_prober,
      group: :http_probing,
      binary: "httpx",
      rate_limit: %{max_per_minute: 50, cooldown_ms: 1200},
      stealth_profile: :passive
    },
    theharvester: %{
      type: :reconnaissance,
      group: :reconnaissance,
      binary: "theHarvester",
      rate_limit: %{max_per_minute: 10, cooldown_ms: 6000},
      stealth_profile: :passive
    }
  }

  # Similarity groups for result correlation
  @similarity_groups %{
    port_scanners: [:nmap, :masscan],
    subdomain_discovery: [:subfinder, :amass],
    http_probing: [:nuclei, :httpx],
    reconnaissance: [:theharvester]
  }

  @health_check_interval :timer.minutes(5)
  @stealth_check_interval :timer.minutes(2)

  defstruct [
    :started_at,
    :tool_states,
    :scan_history,
    :correlation_cache,
    :stealth_state,
    :rate_limit_state,
    :learned_patterns
  ]

  # ===== Client API =====

  @doc """
  Start the Network Coordinator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get aggregate health for all network scanning tools.
  """
  @spec get_domain_health() :: {:ok, map()}
  def get_domain_health do
    GenServer.call(__MODULE__, :get_domain_health, 15_000)
  end

  @doc """
  Get tools similar to the given tool (same group).
  """
  @spec get_similar_tools(atom()) :: [atom()]
  def get_similar_tools(tool_id) when is_atom(tool_id) do
    GenServer.call(__MODULE__, {:get_similar_tools, tool_id})
  end

  @doc """
  Correlate scan results from multiple tools.

  Performs deduplication, confidence merging, and unified result generation
  from heterogeneous tool outputs.

  ## Parameters

  - `results` - List of `%{tool: atom(), findings: [map()]}` entries

  ## Returns

  Correlated and deduplicated results with confidence scores.
  """
  @spec correlate_results([map()]) :: {:ok, map()} | {:error, term()}
  def correlate_results(results) when is_list(results) do
    GenServer.call(__MODULE__, {:correlate_results, results}, 30_000)
  end

  @doc """
  Record a completed scan for history tracking.
  """
  @spec record_scan(atom(), map()) :: :ok
  def record_scan(tool_id, scan_data) when is_atom(tool_id) and is_map(scan_data) do
    GenServer.cast(__MODULE__, {:record_scan, tool_id, scan_data})
  end

  @doc """
  Check current stealth status across all tools.

  Returns aggregate stealth assessment including timing patterns,
  scan frequency, and detection risk.
  """
  @spec stealth_status() :: {:ok, map()}
  def stealth_status do
    GenServer.call(__MODULE__, :stealth_status)
  end

  @doc """
  Get rate limit status for a specific tool or all tools.
  """
  @spec get_rate_limit_status(atom() | :all) :: {:ok, map()}
  def get_rate_limit_status(tool_id \\ :all) do
    GenServer.call(__MODULE__, {:get_rate_limit_status, tool_id})
  end

  @doc """
  Check if a scan is safe to execute (rate limit and stealth).
  """
  @spec can_scan?(atom()) :: {:ok, :clear} | {:error, :rate_limited | :stealth_risk}
  def can_scan?(tool_id) when is_atom(tool_id) do
    GenServer.call(__MODULE__, {:can_scan, tool_id})
  end

  @doc """
  Apply a cross-domain fix propagated from the hub.
  """
  @spec apply_cross_domain_fix(atom(), map()) :: :ok | {:error, term()}
  def apply_cross_domain_fix(fix_type, fix_data) do
    GenServer.call(__MODULE__, {:apply_cross_domain_fix, fix_type, fix_data})
  end

  @doc """
  Subscribe to network coordinator events.
  """
  @spec subscribe() :: :ok
  def subscribe do
    broadcast_safe(fn ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:network:events")
    end)
  end

  # ===== GenServer Implementation =====

  @impl true
  @spec init(keyword()) :: {:ok, term()}
  def init(_opts) do
    tool_states =
      @tools
      |> Enum.map(fn {id, config} ->
        {id,
         %{
           config: config,
           health: :unknown,
           health_score: 0.5,
           available: check_tool_binary(config.binary),
           last_scan: nil,
           scans_this_minute: 0,
           total_scans: 0,
           total_findings: 0,
           errors: 0,
           last_error: nil
         }}
      end)
      |> Enum.into(%{})

    state = %__MODULE__{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      tool_states: tool_states,
      scan_history: [],
      correlation_cache: %{},
      stealth_state: %{
        overall_risk: :low,
        scan_frequency: 0,
        last_assessment: DateTime.utc_now() |> DateTime.truncate(:second),
        violations: []
      },
      rate_limit_state: initialize_rate_limits(),
      learned_patterns: %{}
    }

    schedule_health_check()
    schedule_stealth_check()

    available_count = Enum.count(tool_states, fn {_, s} -> s.available end)

    Logger.info(
      "[NetworkCoordinator] Initialized with #{map_size(@tools)} tools (#{available_count} available)"
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:get_domain_health, _from, state) do
    health = build_health_report(state)
    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_call({:get_similar_tools, tool_id}, _from, state) do
    similar = find_similar_tools(tool_id)
    {:reply, similar, state}
  end

  @impl true
  def handle_call({:correlate_results, results}, _from, state) do
    correlated = perform_correlation(results)
    {:reply, {:ok, correlated}, state}
  end

  @impl true
  def handle_call(:stealth_status, _from, state) do
    status = assess_stealth(state)
    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_rate_limit_status, :all}, _from, state) do
    status =
      state.tool_states
      |> Enum.map(fn {id, tool_state} ->
        config = Map.get(@tools, id, %{})
        rate_config = Map.get(config, :rate_limit, %{})

        {id,
         %{
           scans_this_minute: tool_state.scans_this_minute,
           max_per_minute: Map.get(rate_config, :max_per_minute, 0),
           available: tool_state.scans_this_minute < Map.get(rate_config, :max_per_minute, 0),
           cooldown_ms: Map.get(rate_config, :cooldown_ms, 0)
         }}
      end)
      |> Enum.into(%{})

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_rate_limit_status, tool_id}, _from, state) do
    case Map.get(state.tool_states, tool_id) do
      nil ->
        {:reply, {:ok, %{error: :tool_not_found}}, state}

      tool_state ->
        config = Map.get(@tools, tool_id, %{})
        rate_config = Map.get(config, :rate_limit, %{})

        status = %{
          tool_id => %{
            scans_this_minute: tool_state.scans_this_minute,
            max_per_minute: Map.get(rate_config, :max_per_minute, 0),
            available: tool_state.scans_this_minute < Map.get(rate_config, :max_per_minute, 0),
            cooldown_ms: Map.get(rate_config, :cooldown_ms, 0)
          }
        }

        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call({:can_scan, tool_id}, _from, state) do
    result = check_scan_clearance(tool_id, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:apply_cross_domain_fix, fix_type, fix_data}, _from, state) do
    Logger.info(
      "[NetworkCoordinator] Applying cross-domain fix: #{fix_type}"
    )

    new_state =
      case fix_type do
        :rate_limit_adjustment ->
          apply_rate_limit_fix(fix_data, state)

        :stealth_mode_update ->
          apply_stealth_fix(fix_data, state)

        _ ->
          Logger.debug(
            "[NetworkCoordinator] Unknown fix type: #{fix_type}, recording pattern"
          )

          state
      end

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_cast({:record_scan, tool_id, scan_data}, state) do
    scan_record = %{
      tool_id: tool_id,
      target: Map.get(scan_data, :target),
      findings_count: Map.get(scan_data, :findings_count, 0),
      duration_ms: Map.get(scan_data, :duration_ms, 0),
      status: Map.get(scan_data, :status, :completed),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Update tool state
    new_tool_states =
      Map.update!(state.tool_states, tool_id, fn tool_state ->
        %{
          tool_state
          | last_scan: DateTime.utc_now() |> DateTime.truncate(:second),
            scans_this_minute: tool_state.scans_this_minute + 1,
            total_scans: tool_state.total_scans + 1,
            total_findings: tool_state.total_findings + scan_record.findings_count
        }
      end)

    new_history = [scan_record | Enum.take(state.scan_history, 499)]

    new_state = %{
      state
      | tool_states: new_tool_states,
        scan_history: new_history
    }

    # Emit scan complete signal
    emit_signal("mycelial:network:events", %{
      type: :scan_complete,
      tool_id: tool_id,
      findings_count: scan_record.findings_count,
      duration_ms: scan_record.duration_ms,
      timestamp: scan_record.timestamp
    })

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_checks(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:stealth_check, state) do
    stealth_assessment = assess_stealth(state)

    new_stealth_state = %{
      state.stealth_state
      | overall_risk: stealth_assessment.overall_risk,
        scan_frequency: stealth_assessment.scan_frequency,
        last_assessment: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_state = %{state | stealth_state: new_stealth_state}

    if stealth_assessment.overall_risk in [:high, :critical] do
      Logger.warning(
        "[NetworkCoordinator] Stealth risk elevated: #{stealth_assessment.overall_risk}"
      )

      emit_signal("mycelial:network:events", %{
        type: :stealth_violation,
        risk_level: stealth_assessment.overall_risk,
        scan_frequency: stealth_assessment.scan_frequency,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    end

    schedule_stealth_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:reset_rate_limits, state) do
    new_tool_states =
      state.tool_states
      |> Enum.map(fn {id, tool_state} ->
        {id, %{tool_state | scans_this_minute: 0}}
      end)
      |> Enum.into(%{})

    schedule_rate_limit_reset()
    {:noreply, %{state | tool_states: new_tool_states}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===== Private Implementation =====

  defp find_similar_tools(tool_id) do
    case Map.get(@tools, tool_id) do
      nil ->
        []

      %{group: group} ->
        Map.get(@similarity_groups, group, [])
        |> Enum.reject(&(&1 == tool_id))
    end
  end

  defp check_tool_binary(binary) do
    case System.find_executable(binary) do
      nil -> false
      _path -> true
    end
  end

  defp initialize_rate_limits do
    schedule_rate_limit_reset()
    %{reset_interval_ms: 60_000}
  end

  defp build_health_report(state) do
    tool_healths =
      state.tool_states
      |> Enum.map(fn {id, tool_state} ->
        {id,
         %{
           health: tool_state.health,
           score: tool_state.health_score,
           available: tool_state.available,
           total_scans: tool_state.total_scans,
           total_findings: tool_state.total_findings,
           errors: tool_state.errors,
           last_scan: tool_state.last_scan
         }}
      end)
      |> Enum.into(%{})

    scores = Enum.map(tool_healths, fn {_, h} -> h.score end)

    avg_score =
      if scores != [] do
        Float.round(Enum.sum(scores) / length(scores), 2)
      else
        0.0
      end

    overall_health =
      cond do
        avg_score >= 0.9 -> :healthy
        avg_score >= 0.7 -> :degraded
        true -> :unhealthy
      end

    %{
      domain: :network,
      overall_health: overall_health,
      health_score: avg_score,
      tools: tool_healths,
      stealth_status: state.stealth_state.overall_risk,
      scan_history_count: length(state.scan_history),
      total_scans:
        Enum.reduce(state.tool_states, 0, fn {_, s}, acc -> acc + s.total_scans end),
      total_findings:
        Enum.reduce(state.tool_states, 0, fn {_, s}, acc -> acc + s.total_findings end),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp perform_correlation(results) do
    # Group findings by target (IP, domain, port, etc.)
    all_findings =
      results
      |> Enum.flat_map(fn result ->
        tool = Map.get(result, :tool, :unknown)
        findings = Map.get(result, :findings, [])
        Enum.map(findings, &Map.put(&1, :source_tool, tool))
      end)

    # Deduplicate by target identifier
    grouped =
      all_findings
      |> Enum.group_by(fn finding ->
        target = Map.get(finding, :target, Map.get(finding, :host, "unknown"))
        port = Map.get(finding, :port, "any")
        "#{target}:#{port}"
      end)

    # Merge grouped findings
    correlated =
      grouped
      |> Enum.map(fn {key, findings} ->
        tools = Enum.map(findings, &Map.get(&1, :source_tool)) |> Enum.uniq()

        # Higher confidence when multiple tools agree
        base_confidence = min(length(tools) * 0.3 + 0.4, 1.0)

        %{
          key: key,
          tools: tools,
          tool_count: length(tools),
          confidence: Float.round(base_confidence, 2),
          findings: findings,
          finding_count: length(findings),
          correlated: length(tools) > 1
        }
      end)

    %{
      total_input_findings: length(all_findings),
      correlated_groups: length(correlated),
      multi_tool_confirmations: Enum.count(correlated, & &1.correlated),
      single_tool_findings: Enum.count(correlated, &(!&1.correlated)),
      results: correlated,
      correlation_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp assess_stealth(state) do
    # Count recent scans
    now = DateTime.utc_now()

    recent_scans =
      state.scan_history
      |> Enum.filter(fn scan ->
        DateTime.diff(now, scan.timestamp, :second) < 300
      end)

    scan_frequency = length(recent_scans)

    # Check for aggressive tool usage
    aggressive_scans =
      recent_scans
      |> Enum.filter(fn scan ->
        tool_config = Map.get(@tools, scan.tool_id, %{})
        Map.get(tool_config, :stealth_profile) == :aggressive
      end)
      |> length()

    # Assess overall risk
    overall_risk =
      cond do
        aggressive_scans > 3 -> :critical
        scan_frequency > 20 -> :high
        scan_frequency > 10 -> :moderate
        scan_frequency > 5 -> :low
        true -> :minimal
      end

    %{
      overall_risk: overall_risk,
      scan_frequency: scan_frequency,
      aggressive_scans: aggressive_scans,
      recent_scan_count: length(recent_scans),
      tools_active:
        recent_scans
        |> Enum.map(& &1.tool_id)
        |> Enum.uniq(),
      assessment_time: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_scan_clearance(tool_id, state) do
    case Map.get(state.tool_states, tool_id) do
      nil ->
        {:error, :tool_not_found}

      tool_state ->
        config = Map.get(@tools, tool_id, %{})
        rate_config = Map.get(config, :rate_limit, %{})
        max_per_minute = Map.get(rate_config, :max_per_minute, 10)

        cond do
          not tool_state.available ->
            {:error, :tool_not_available}

          tool_state.scans_this_minute >= max_per_minute ->
            {:error, :rate_limited}

          state.stealth_state.overall_risk == :critical ->
            {:error, :stealth_risk}

          true ->
            {:ok, :clear}
        end
    end
  end

  defp perform_health_checks(state) do
    new_tool_states =
      state.tool_states
      |> Enum.map(fn {id, tool_state} ->
        config = Map.get(@tools, id, %{})
        available = check_tool_binary(config.binary)

        health =
          cond do
            not available -> :unavailable
            tool_state.errors > 5 -> :unhealthy
            tool_state.errors > 2 -> :degraded
            true -> :healthy
          end

        health_score =
          cond do
            not available -> 0.0
            health == :healthy -> 1.0
            health == :degraded -> 0.6
            true -> 0.2
          end

        updated = %{
          tool_state
          | available: available,
            health: health,
            health_score: health_score
        }

        # Emit degradation signal if needed
        if tool_state.health == :healthy and health != :healthy do
          emit_signal("mycelial:network:events", %{
            type: :tool_degraded,
            tool_id: id,
            health: health,
            health_score: health_score,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          })
        end

        {id, updated}
      end)
      |> Enum.into(%{})

    %{state | tool_states: new_tool_states}
  end

  defp apply_rate_limit_fix(fix_data, state) do
    Logger.info("[NetworkCoordinator] Applying rate limit adjustment from cross-domain fix")

    # Record the learned pattern
    pattern = %{
      type: :rate_limit_adjustment,
      source: Map.get(fix_data, :origin_domain),
      strategy: Map.get(fix_data, :strategy),
      applied_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    existing = Map.get(state.learned_patterns, :rate_limits, [])
    new_patterns = Map.put(state.learned_patterns, :rate_limits, [pattern | existing])

    %{state | learned_patterns: new_patterns}
  end

  defp apply_stealth_fix(fix_data, state) do
    Logger.info("[NetworkCoordinator] Applying stealth mode update from cross-domain fix")

    new_risk = Map.get(fix_data, :recommended_risk_level, state.stealth_state.overall_risk)

    new_stealth = %{
      state.stealth_state
      | overall_risk: new_risk,
        last_assessment: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %{state | stealth_state: new_stealth}
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp schedule_stealth_check do
    Process.send_after(self(), :stealth_check, @stealth_check_interval)
  end

  defp schedule_rate_limit_reset do
    Process.send_after(self(), :reset_rate_limits, 60_000)
  end

  defp emit_signal(topic, signal) do
    broadcast_safe(fn ->
      Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, signal)
    end)
  end

  defp broadcast_safe(fun) do
    try do
      fun.()
    rescue
      _ -> :ok
    end
  end
end
