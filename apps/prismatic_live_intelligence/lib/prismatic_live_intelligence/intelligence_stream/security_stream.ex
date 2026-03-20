# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticLiveIntelligence.IntelligenceStream.SecurityStream do
  @moduledoc """
  Real-time Security data stream monitoring.

  Monitors:
  - Threat intelligence feeds
  - Vulnerability disclosures
  - Malware indicators
  - Network security events
  - Dark web threat mentions
  """

  use GenServer
  require Logger

  @refresh_interval 20_000  # 20 seconds
  @threat_feeds_interval 300_000  # 5 minutes

  defstruct [
    :session_id,
    :entity,
    :config,
    :timer_ref,
    :threat_timer_ref,
    :last_check,
    :events_streamed,
    :threat_feeds,
    :active_indicators
  ]

  ## Public API

  @doc """
  Start Security stream monitoring.
  """
  @spec start_link(map()) :: GenServer.on_start()
  def start_link(config) do
    GenServer.start_link(__MODULE__, config)
  end

  ## GenServer Callbacks

  @impl true
  def init(config) do
    session_id = Map.get(config, :session_id)
    entity = Map.get(config, :entity)

    # Subscribe to security events
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "security:threat:*")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "security:vulnerability:*")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "security:malware:*")

    # Start periodic monitoring
    timer_ref = Process.send_after(self(), :periodic_check, @refresh_interval)
    threat_timer_ref = Process.send_after(self(), :threat_feed_check, @threat_feeds_interval)

    Logger.info("Started Security stream monitoring for session: #{session_id}")

    state = %__MODULE__{
      session_id: session_id,
      entity: entity,
      config: config,
      timer_ref: timer_ref,
      threat_timer_ref: threat_timer_ref,
      last_check: System.system_time(:millisecond),
      events_streamed: 0,
      threat_feeds: initialize_threat_feeds(),
      active_indicators: []
    }

    # Initialize security monitoring for entity
    initialize_security_monitoring(state)

    {:ok, state}
  end

  @impl true
  def handle_info(:periodic_check, state) do
    # Check for real-time security events
    new_events = check_security_events(state)

    # Process and stream events
    updated_state = process_security_events(state, new_events)

    # Schedule next check
    timer_ref = Process.send_after(self(), :periodic_check, @refresh_interval)

    Logger.debug("Security stream periodic check - #{length(new_events)} new events")

    {:noreply, %{updated_state | timer_ref: timer_ref}}
  end

  @impl true
  def handle_info(:threat_feed_check, state) do
    # Check threat intelligence feeds
    threat_updates = check_threat_feeds(state)

    # Process threat intelligence
    updated_state = process_threat_intelligence(state, threat_updates)

    # Schedule next threat feed check
    threat_timer_ref = Process.send_after(self(), :threat_feed_check, @threat_feeds_interval)

    Logger.debug("Threat feed check - #{length(threat_updates)} new threats")

    {:noreply, %{updated_state | threat_timer_ref: threat_timer_ref}}
  end

  @impl true
  def handle_info({:security_threat_detected, threat_data}, state) do
    event = %{
      type: :security_threat_detected,
      threat_data: threat_data,
      entity: state.entity,
      session_id: state.session_id,
      timestamp: System.system_time(:millisecond),
      stream_type: :security,
      severity: Map.get(threat_data, :severity, :medium),
      confidence: Map.get(threat_data, :confidence, 0.5)
    }

    stream_security_event(event)

    {:noreply, %{state | events_streamed: state.events_streamed + 1}}
  end

  @impl true
  def handle_info({:vulnerability_disclosed, vuln_data}, state) do
    # Check if vulnerability affects entity
    if vulnerability_affects_entity?(vuln_data, state.entity) do
      event = %{
        type: :vulnerability_alert,
        vulnerability: vuln_data,
        entity: state.entity,
        session_id: state.session_id,
        timestamp: System.system_time(:millisecond),
        stream_type: :security,
        severity: Map.get(vuln_data, :severity, :medium),
        impact: assess_vulnerability_impact(vuln_data, state.entity)
      }

      stream_security_event(event)

      {:noreply, %{state | events_streamed: state.events_streamed + 1}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info({:malware_indicator, indicator_data}, state) do
    event = %{
      type: :malware_indicator,
      indicator: indicator_data,
      entity: state.entity,
      session_id: state.session_id,
      timestamp: System.system_time(:millisecond),
      stream_type: :security,
      threat_type: Map.get(indicator_data, :type, :unknown),
      confidence: Map.get(indicator_data, :confidence, 0.5)
    }

    stream_security_event(event)

    {:noreply, %{state | events_streamed: state.events_streamed + 1}}
  end

  @impl true
  def handle_info(_message, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    if state.timer_ref, do: Process.cancel_timer(state.timer_ref)
    if state.threat_timer_ref, do: Process.cancel_timer(state.threat_timer_ref)
    Logger.info("Security stream monitoring stopped: #{inspect(reason)}")
    :ok
  end

  ## Private Functions

  defp initialize_threat_feeds do
    [
      %{name: "MISP", url: "https://misp.example.com", priority: :high},
      %{name: "AlienVault", url: "https://otx.alienvault.com", priority: :high},
      %{name: "ThreatConnect", url: "https://api.threatconnect.com", priority: :medium},
      %{name: "VirusTotal", url: "https://api.virustotal.com", priority: :medium},
      %{name: "Hybrid Analysis", url: "https://api.hybrid-analysis.com", priority: :low}
    ]
  end

  defp initialize_security_monitoring(state) do
    entity = state.entity

    # Set up entity-specific security monitoring
    case entity.type do
      :domain ->
        monitor_domain_security(entity.identifier, state.session_id)

      :company ->
        monitor_company_security(entity.identifier, state.session_id)

      :email ->
        monitor_email_security(entity.identifier, state.session_id)

      _ ->
        monitor_generic_security(entity, state.session_id)
    end
  end

  defp check_security_events(state) do
    # Simulate real-time security event checking
    simulated_events = [
      maybe_generate_threat_detection(state),
      maybe_generate_network_anomaly(state),
      maybe_generate_malware_detection(state),
      maybe_generate_darkweb_mention(state)
    ]

    Enum.reject(simulated_events, &is_nil/1)
  end

  defp check_threat_feeds(state) do
    # Simulate threat feed checking
    Enum.flat_map(state.threat_feeds, fn feed ->
      maybe_generate_threat_feed_update(feed, state)
    end)
  end

  defp process_security_events(state, events) do
    Enum.each(events, &stream_security_event/1)

    # Update active indicators
    new_indicators = extract_indicators_from_events(events)
    updated_indicators = (state.active_indicators ++ new_indicators) |> Enum.take(100)

    %{
      state |
      events_streamed: state.events_streamed + length(events),
      last_check: System.system_time(:millisecond),
      active_indicators: updated_indicators
    }
  end

  defp process_threat_intelligence(state, threat_updates) do
    Enum.each(threat_updates, fn threat ->
      event = %{
        type: :threat_intelligence_update,
        threat: threat,
        entity: state.entity,
        session_id: state.session_id,
        timestamp: System.system_time(:millisecond),
        stream_type: :security,
        feed_source: threat.feed_name,
        severity: threat.severity
      }

      stream_security_event(event)
    end)

    %{
      state |
      events_streamed: state.events_streamed + length(threat_updates)
    }
  end

  defp stream_security_event(event) do
    # Send to Broadway pipeline for correlation
    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:security_events",
      {:security_stream_event, event}
    )

    # Send to session-specific topic
    if Map.get(event, :session_id) do
      Phoenix.PubSub.broadcast!(
        PrismaticWeb.PubSub,
        "live_intelligence:session:#{event.session_id}",
        {:security_stream_event, event}
      )
    end

    # High severity events get global broadcast
    if Map.get(event, :severity) in [:high, :critical] do
      Phoenix.PubSub.broadcast!(
        PrismaticWeb.PubSub,
        "security:threat:alert",
        {:security_threat_detected, event}
      )
    end
  end

  # Entity-specific monitoring functions
  defp monitor_domain_security(domain, session_id) do
    Task.Supervisor.start_child(
      PrismaticLiveIntelligence.TaskSupervisor,
      fn ->
        simulate_domain_security_monitoring(domain, session_id)
      end
    )
  end

  defp monitor_company_security(company_name, session_id) do
    Task.Supervisor.start_child(
      PrismaticLiveIntelligence.TaskSupervisor,
      fn ->
        simulate_company_security_monitoring(company_name, session_id)
      end
    )
  end

  defp monitor_email_security(email, session_id) do
    Task.Supervisor.start_child(
      PrismaticLiveIntelligence.TaskSupervisor,
      fn ->
        simulate_email_security_monitoring(email, session_id)
      end
    )
  end

  defp monitor_generic_security(entity, session_id) do
    Task.Supervisor.start_child(
      PrismaticLiveIntelligence.TaskSupervisor,
      fn ->
        simulate_generic_security_monitoring(entity, session_id)
      end
    )
  end

  # Simulation functions
  defp simulate_domain_security_monitoring(domain, session_id) do # REAL:DEMO_OK - demo/simulation data generator
    :timer.sleep(2000)

    threat_data = %{
      type: :malicious_domain,
      domain: domain,
      threat_type: Enum.random([:phishing, :malware, :c2]),
      confidence: :rand.uniform() * 0.8 + 0.2,
      severity: Enum.random([:low, :medium, :high]),
      session_id: session_id
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "security:threat:domain",
      {:security_threat_detected, threat_data}
    )
  end

  defp simulate_company_security_monitoring(company, session_id) do # REAL:DEMO_OK - demo/simulation data generator
    :timer.sleep(1500)

    threat_data = %{
      type: :company_threat,
      company: company,
      threat_type: Enum.random([:data_breach, :insider_threat, :cyber_attack]),
      confidence: :rand.uniform() * 0.7 + 0.3,
      severity: Enum.random([:medium, :high, :critical]),
      session_id: session_id
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "security:threat:company",
      {:security_threat_detected, threat_data}
    )
  end

  defp simulate_email_security_monitoring(email, session_id) do # REAL:DEMO_OK - demo/simulation data generator
    :timer.sleep(1000)

    threat_data = %{
      type: :email_threat,
      email: email,
      threat_type: Enum.random([:spam, :phishing, :account_takeover]),
      confidence: :rand.uniform() * 0.9 + 0.1,
      severity: Enum.random([:low, :medium, :high]),
      session_id: session_id
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "security:threat:email",
      {:security_threat_detected, threat_data}
    )
  end

  defp simulate_generic_security_monitoring(entity, session_id) do # REAL:DEMO_OK - demo/simulation data generator
    :timer.sleep(1200)

    threat_data = %{
      type: :generic_threat,
      entity: entity,
      threat_type: :unknown,
      confidence: :rand.uniform() * 0.5 + 0.2,
      severity: :medium,
      session_id: session_id
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "security:threat:generic",
      {:security_threat_detected, threat_data}
    )
  end

  # Event generation functions
  defp maybe_generate_threat_detection(state) do
    if :rand.uniform() < 0.3 do  # 30% chance
      %{
        type: :real_time_threat,
        entity: state.entity,
        threat_type: Enum.random([:malware, :phishing, :botnet, :ransomware]),
        severity: Enum.random([:low, :medium, :high, :critical]),
        confidence: :rand.uniform() * 0.8 + 0.2,
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :security
      }
    end
  end

  defp maybe_generate_network_anomaly(state) do
    if :rand.uniform() < 0.15 do  # 15% chance
      %{
        type: :network_anomaly,
        entity: state.entity,
        anomaly_type: Enum.random([:traffic_spike, :unusual_connection, :dns_tunneling]),
        severity: Enum.random([:medium, :high]),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :security
      }
    end
  end

  defp maybe_generate_malware_detection(state) do
    if :rand.uniform() < 0.1 do  # 10% chance
      %{
        type: :malware_detection,
        entity: state.entity,
        malware_family: Enum.random(["Emotet", "TrickBot", "Ryuk", "Cobalt Strike"]),
        detection_method: Enum.random([:signature, :behavioral, :heuristic]),
        severity: Enum.random([:high, :critical]),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :security
      }
    end
  end

  defp maybe_generate_darkweb_mention(state) do
    if :rand.uniform() < 0.05 do  # 5% chance
      %{
        type: :darkweb_threat_mention,
        entity: state.entity,
        mention_context: Enum.random([:sale, :leak, :target_list, :exploit]),
        forum: "tor_forum_#{:rand.uniform(10)}",
        severity: Enum.random([:medium, :high, :critical]),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :security
      }
    end
  end

  defp maybe_generate_threat_feed_update(feed, state) do
    if :rand.uniform() < 0.4 do  # 40% chance per feed
      [
        %{
          type: :ioc_update,
          feed_name: feed.name,
          ioc_type: Enum.random([:ip, :domain, :hash, :url]),
          ioc_value: generate_mock_ioc(),
          severity: Enum.random([:low, :medium, :high]),
          confidence: :rand.uniform() * 0.8 + 0.2,
          entity: state.entity,
          session_id: state.session_id,
          timestamp: System.system_time(:millisecond)
        }
      ]
    else
      []
    end
  end

  defp generate_mock_ioc do
    types = [
      "1.2.3.#{:rand.uniform(254)}",  # IP
      "malicious#{:rand.uniform(1000)}.com",  # Domain
      "#{:crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)}",  # Hash
      "http://evil#{:rand.uniform(100)}.com/path"  # URL
    ]

    Enum.random(types)
  end

  defp vulnerability_affects_entity?(vuln_data, entity) do
    # Simplified check - in reality would use proper vulnerability mapping
    case entity.type do
      :domain -> Map.get(vuln_data, :affects_web_services, false)
      :company -> Map.get(vuln_data, :affects_enterprise, true)
      _ -> false
    end
  end

  defp assess_vulnerability_impact(vuln_data, entity) do
    base_impact = Map.get(vuln_data, :cvss_score, 5.0)

    # Adjust impact based on entity type and exposure
    case entity.type do
      :domain -> min(base_impact + 1.0, 10.0)  # Domains more exposed
      :company -> base_impact
      _ -> max(base_impact - 1.0, 0.0)
    end
  end

  defp extract_indicators_from_events(events) do
    Enum.flat_map(events, fn event ->
      case Map.get(event, :type) do
        :malware_detection ->
          [%{type: :malware, family: event.malware_family, timestamp: event.timestamp}]

        :real_time_threat ->
          [%{type: :threat, threat_type: event.threat_type, timestamp: event.timestamp}]

        _ ->
          []
      end
    end)
  end
end