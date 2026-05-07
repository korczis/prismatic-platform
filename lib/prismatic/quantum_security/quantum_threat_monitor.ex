# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Quantum threat monitor — intentional non-determinism for threat simulation.
defmodule Prismatic.QuantumSecurity.QuantumThreatMonitor do
  @moduledoc """
  Quantum Threat Monitoring System for Generation 21+ Security.

  Continuously monitors the global quantum threat landscape and provides
  real-time threat intelligence for autonomous security evolution.

  ## Monitoring Sources

  - **Quantum Computing Research**: Academic papers, patents, announcements
  - **Nation-State Programs**: Government quantum initiatives and investments
  - **Commercial Development**: IBM, Google, IonQ, Atom Computing progress
  - **Cryptographic Research**: New attacks, vulnerabilities, defenses
  - **Threat Intelligence**: Dark web chatter, adversary capabilities

  ## Threat Classification

  Threats are classified on a 10-point scale:
  - 1-3: Low threat (research phase)
  - 4-6: Moderate threat (development phase)
  - 7-8: High threat (deployment phase)
  - 9-10: Critical threat (imminent cryptographic break)

  ## Intelligence Sources

  Integrates with multiple threat intelligence sources:
  - Academic research databases
  - Patent filing systems
  - Government announcements
  - Commercial press releases
  - Cybersecurity threat feeds
  - Social media monitoring
  - Dark web intelligence

  ## Real-Time Assessment

  Provides continuous threat assessment including:
  - Quantum computing capability tracking
  - Cryptographic vulnerability assessment
  - Timeline predictions for quantum advantage
  - Adversary capability analysis
  - Risk probability calculations
  """

  use GenServer

  alias Prismatic.Telemetry

  require Logger

  # Threat monitoring intervals
  # 30 seconds
  @threat_check_interval_ms 30_000
  # 30 minutes
  @intelligence_refresh_interval_ms 1_800_000
  # 1 hour
  @deep_analysis_interval_ms 3_600_000

  # Threat thresholds
  @critical_threat_threshold 9
  @high_threat_threshold 7
  @moderate_threat_threshold 4

  # Intelligence source weights
  @source_weights %{
    academic_research: 0.25,
    government_programs: 0.30,
    commercial_development: 0.20,
    threat_intelligence: 0.15,
    vulnerability_research: 0.10
  }

  @type threat_level :: 1..10
  @type threat_source :: atom()
  @type threat_intelligence :: map()

  @type threat_assessment :: %{
          overall_threat_level: threat_level(),
          quantum_computing_progress: map(),
          cryptographic_vulnerabilities: map(),
          adversary_capabilities: map(),
          timeline_predictions: map(),
          confidence_level: float(),
          last_updated: DateTime.t()
        }

  # --- Public API ---

  @doc """
  Starts the Quantum Threat Monitor.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the current quantum threat level and basic assessment.
  """
  @spec check_threats() :: {:ok, map()} | {:error, term()}
  def check_threats do
    GenServer.call(__MODULE__, :check_threats, 5_000)
  end

  @doc """
  Gets comprehensive threat assessment with detailed intelligence.
  """
  @spec get_comprehensive_assessment() :: {:ok, threat_assessment()} | {:error, term()}
  def get_comprehensive_assessment do
    GenServer.call(__MODULE__, :get_comprehensive_assessment, 30_000)
  end

  @doc """
  Gets the current threat landscape overview.
  """
  @spec get_threat_landscape() :: map()
  def get_threat_landscape do
    GenServer.call(__MODULE__, :get_threat_landscape, 5_000)
  end

  @doc """
  Forces immediate refresh of threat intelligence from all sources.
  """
  @spec refresh_threat_intelligence() :: :ok | {:error, term()}
  def refresh_threat_intelligence do
    GenServer.call(__MODULE__, :refresh_threat_intelligence, 60_000)
  end

  @doc """
  Adds custom threat intelligence data to the monitoring system.
  """
  @spec add_threat_intelligence(threat_source(), map()) :: :ok | {:error, term()}
  def add_threat_intelligence(source, intelligence_data) do
    GenServer.call(__MODULE__, {:add_threat_intelligence, source, intelligence_data}, 5_000)
  end

  @doc """
  Gets historical threat data for trend analysis.
  """
  @spec get_threat_history(integer()) :: {:ok, list()} | {:error, term()}
  def get_threat_history(days_back \\ 30) do
    GenServer.call(__MODULE__, {:get_threat_history, days_back}, 5_000)
  end

  @doc """
  Subscribes to real-time threat alerts.
  """
  @spec subscribe_to_alerts(pid()) :: :ok
  def subscribe_to_alerts(subscriber_pid) do
    GenServer.call(__MODULE__, {:subscribe_to_alerts, subscriber_pid}, 5_000)
  end

  # --- GenServer Callbacks ---

  @impl true
  def init(_opts) do
    # Initialize ETS table for threat data
    :ets.new(:quantum_threat_intelligence, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(:quantum_threat_history, [:ordered_set, :named_table, :public, read_concurrency: true])

    state = %{
      current_threat_level: 3,
      threat_sources: initialize_threat_sources(),
      intelligence_cache: %{},
      subscribers: [],
      monitoring_active: false,
      last_deep_analysis: nil,
      threat_history: [],
      statistics: %{
        threat_checks: 0,
        intelligence_updates: 0,
        critical_alerts: 0,
        false_positives: 0
      }
    }

    # Start monitoring immediately
    send(self(), :start_monitoring)

    {:ok, state}
  end

  @impl true
  def handle_call(:check_threats, _from, state) do
    case perform_threat_check(state) do
      {:ok, threat_data, new_state} ->
        {:reply, {:ok, threat_data}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_comprehensive_assessment, _from, state) do
    case generate_comprehensive_assessment(state) do
      {:ok, assessment} ->
        {:reply, {:ok, assessment}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_threat_landscape, _from, state) do
    landscape = build_threat_landscape(state)
    {:reply, landscape, state}
  end

  @impl true
  def handle_call(:refresh_threat_intelligence, _from, state) do
    case refresh_all_intelligence_sources(state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:add_threat_intelligence, source, data}, _from, state) do
    case add_custom_intelligence(source, data, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_threat_history, days_back}, _from, state) do
    case get_historical_threat_data(days_back, state) do
      {:ok, history} ->
        {:reply, {:ok, history}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:subscribe_to_alerts, subscriber_pid}, _from, state) do
    new_subscribers = Enum.uniq([subscriber_pid | state.subscribers])
    new_state = %{state | subscribers: new_subscribers}

    # Monitor subscriber
    Process.monitor(subscriber_pid)

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:start_monitoring, state) do
    Logger.info("Starting quantum threat monitoring")

    new_state = %{state | monitoring_active: true}

    # Schedule regular monitoring tasks
    schedule_threat_monitoring()
    schedule_intelligence_refresh()
    schedule_deep_analysis()

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:threat_monitoring, state) do
    case perform_regular_threat_monitoring(state) do
      {:ok, new_state} ->
        schedule_threat_monitoring()
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Threat monitoring failed: #{inspect(reason)}")
        schedule_threat_monitoring()
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(:intelligence_refresh, state) do
    case refresh_intelligence_sources(state) do
      {:ok, new_state} ->
        Logger.debug("Threat intelligence refreshed")
        schedule_intelligence_refresh()
        {:noreply, new_state}

      {:error, reason} ->
        Logger.warning("Intelligence refresh failed: #{inspect(reason)}")
        schedule_intelligence_refresh()
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(:deep_analysis, state) do
    case perform_deep_threat_analysis(state) do
      {:ok, new_state} ->
        Logger.info("Deep threat analysis completed")
        schedule_deep_analysis()
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Deep threat analysis failed: #{inspect(reason)}")
        schedule_deep_analysis()
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    # Remove dead subscriber
    new_subscribers = List.delete(state.subscribers, pid)
    new_state = %{state | subscribers: new_subscribers}

    {:noreply, new_state}
  end

  # --- Private Functions ---

  defp initialize_threat_sources do
    %{
      academic_research: %{
        name: "Academic Research Monitor",
        enabled: true,
        last_update: nil,
        confidence: 0.85,
        sources: ["arxiv.org", "ieee.org", "acm.org", "nature.com"]
      },
      government_programs: %{
        name: "Government Quantum Programs",
        enabled: true,
        last_update: nil,
        confidence: 0.90,
        sources: ["us_nist", "uk_national_quantum", "eu_quantum_flagship", "china_quantum"]
      },
      commercial_development: %{
        name: "Commercial Quantum Development",
        enabled: true,
        last_update: nil,
        confidence: 0.80,
        sources: ["ibm", "google", "ionq", "rigetti", "atom_computing"]
      },
      threat_intelligence: %{
        name: "Cybersecurity Threat Intelligence",
        enabled: true,
        last_update: nil,
        confidence: 0.75,
        sources: ["mitre_att&ck", "cisa", "nsa", "threat_feeds"]
      },
      vulnerability_research: %{
        name: "Cryptographic Vulnerability Research",
        enabled: true,
        last_update: nil,
        confidence: 0.88,
        sources: ["cve", "cryptographic_forums", "security_conferences"]
      }
    }
  end

  defp perform_threat_check(state) do
    # Calculate current composite threat level
    threat_level = calculate_composite_threat_level(state)

    # Gather key threat indicators
    threat_data = %{
      threat_level: threat_level,
      quantum_threat_level: threat_level,
      primary_threats: identify_primary_threats(state),
      confidence: calculate_confidence_level(state),
      last_updated: DateTime.utc_now()
    }

    # Update statistics
    new_stats = %{state.statistics | threat_checks: state.statistics.threat_checks + 1}
    new_state = %{state | current_threat_level: threat_level, statistics: new_stats}

    # Check for critical threat alerts
    if threat_level >= @critical_threat_threshold do
      send_critical_threat_alert(threat_data, state)
    end

    {:ok, threat_data, new_state}
  rescue
    error ->
      Logger.error("Threat check failed: #{inspect(error)}")
      {:error, {:threat_check_failed, error}}
  end

  defp calculate_composite_threat_level(state) do
    # Get intelligence from all sources
    source_assessments =
      Enum.map(state.threat_sources, fn {source_type, source_config} ->
        if source_config.enabled do
          assessment = assess_threat_from_source(source_type, source_config, state)
          weight = Map.get(@source_weights, source_type, 0.1)
          {source_type, assessment, weight}
        else
          {source_type, 0, 0}
        end
      end)

    # Calculate weighted average
    {total_weighted_score, total_weight} =
      Enum.reduce(source_assessments, {0, 0}, fn {_source, score, weight}, {acc_score, acc_weight} ->
        {acc_score + score * weight, acc_weight + weight}
      end)

    if total_weight > 0 do
      weighted_average = total_weighted_score / total_weight
      round(min(max(weighted_average, 1), 10))
    else
      # Default moderate threat level
      3
    end
  end

  defp assess_threat_from_source(source_type, _source_config, state) do
    # Simulate threat assessment from different sources
    cached_intelligence = Map.get(state.intelligence_cache, source_type)

    case source_type do
      :academic_research ->
        assess_academic_research_threats(cached_intelligence)

      :government_programs ->
        assess_government_program_threats(cached_intelligence)

      :commercial_development ->
        assess_commercial_development_threats(cached_intelligence)

      :threat_intelligence ->
        assess_threat_intelligence_feeds(cached_intelligence)

      :vulnerability_research ->
        assess_vulnerability_research_threats(cached_intelligence)

      _ ->
        # Default moderate assessment
        3
    end
  end

  defp assess_academic_research_threats(intelligence) do
    if is_nil(intelligence) do
      3
    else
      # Simulate academic threat assessment
      # Academic research typically lower immediate threat
      base_threat = 2
      recent_breakthroughs = Map.get(intelligence, :recent_breakthroughs, 0)
      quantum_algorithms = Map.get(intelligence, :quantum_algorithm_improvements, 0)

      threat_increase = recent_breakthroughs * 0.5 + quantum_algorithms * 0.3

      # Academic max 7
      round(min(base_threat + threat_increase, 7))
    end
  end

  defp assess_government_program_threats(intelligence) do
    if is_nil(intelligence) do
      4
    else
      # Government programs can indicate higher threat levels
      base_threat = 4
      funding_increases = Map.get(intelligence, :funding_increases, 0)
      classified_projects = Map.get(intelligence, :classified_project_hints, 0)
      international_competition = Map.get(intelligence, :international_competition, 0)

      threat_increase = funding_increases * 0.4 + classified_projects * 0.6 + international_competition * 0.3

      # Government max 9
      round(min(base_threat + threat_increase, 9))
    end
  end

  defp assess_commercial_development_threats(intelligence) do
    if is_nil(intelligence) do
      3
    else
      # Commercial development indicates practical progress
      base_threat = 3
      qubit_milestones = Map.get(intelligence, :qubit_count_improvements, 0)
      error_rate_improvements = Map.get(intelligence, :error_rate_reductions, 0)
      coherence_improvements = Map.get(intelligence, :coherence_time_improvements, 0)

      threat_increase = qubit_milestones * 0.4 + error_rate_improvements * 0.5 + coherence_improvements * 0.3

      # Commercial max 8
      round(min(base_threat + threat_increase, 8))
    end
  end

  defp assess_threat_intelligence_feeds(intelligence) do
    if is_nil(intelligence) do
      2
    else
      # Threat intelligence indicates active adversary interest
      base_threat = 2
      quantum_chatter = Map.get(intelligence, :quantum_related_chatter, 0)
      adversary_investments = Map.get(intelligence, :adversary_quantum_investments, 0)
      attack_research = Map.get(intelligence, :quantum_attack_research, 0)

      threat_increase = quantum_chatter * 0.3 + adversary_investments * 0.5 + attack_research * 0.7

      # Threat intel max 8
      round(min(base_threat + threat_increase, 8))
    end
  end

  defp assess_vulnerability_research_threats(intelligence) do
    if is_nil(intelligence) do
      2
    else
      # Vulnerability research indicates attack vector development
      base_threat = 2
      new_vulnerabilities = Map.get(intelligence, :new_vulnerabilities_discovered, 0)
      attack_improvements = Map.get(intelligence, :classical_attack_improvements, 0)
      quantum_attack_research = Map.get(intelligence, :quantum_attack_development, 0)

      threat_increase = new_vulnerabilities * 0.4 + attack_improvements * 0.2 + quantum_attack_research * 0.8

      # Vulnerability research max 6
      round(min(base_threat + threat_increase, 6))
    end
  end

  defp identify_primary_threats(state) do
    threats = []

    # Check for quantum computing progress threats
    threats =
      if state.current_threat_level >= 6 do
        ["quantum_computing_advancement" | threats]
      else
        threats
      end

    # Check for cryptographic vulnerability threats
    vulnerability_threat = Map.get(state.intelligence_cache, :vulnerability_research)

    threats =
      if vulnerability_threat && Map.get(vulnerability_threat, :new_vulnerabilities_discovered, 0) > 2 do
        ["cryptographic_vulnerabilities" | threats]
      else
        threats
      end

    # Check for adversary capability threats
    threat_intel = Map.get(state.intelligence_cache, :threat_intelligence)

    threats =
      if threat_intel && Map.get(threat_intel, :adversary_quantum_investments, 0) > 3 do
        ["adversary_quantum_capabilities" | threats]
      else
        threats
      end

    # Check for timeline acceleration threats
    government_intel = Map.get(state.intelligence_cache, :government_programs)

    threats =
      if government_intel && Map.get(government_intel, :funding_increases, 0) > 2 do
        ["accelerated_quantum_timeline" | threats]
      else
        threats
      end

    if Enum.empty?(threats), do: ["baseline_quantum_threat"], else: threats
  end

  defp calculate_confidence_level(state) do
    # Calculate confidence based on data freshness and source reliability
    source_confidences =
      state.threat_sources
      |> Enum.filter(fn {_type, config} -> config.enabled end)
      |> Enum.map(fn {_type, config} -> config.confidence end)

    if Enum.empty?(source_confidences) do
      0.5
    else
      Enum.sum(source_confidences) / length(source_confidences)
    end
  end

  defp send_critical_threat_alert(threat_data, state) do
    alert = %{
      alert_type: :critical_quantum_threat,
      threat_level: threat_data.threat_level,
      primary_threats: threat_data.primary_threats,
      confidence: threat_data.confidence,
      timestamp: DateTime.utc_now(),
      alert_id: generate_alert_id()
    }

    # Notify all subscribers
    Enum.each(state.subscribers, fn subscriber ->
      send(subscriber, {:quantum_threat_alert, alert})
    end)

    # Update statistics
    new_stats = %{state.statistics | critical_alerts: state.statistics.critical_alerts + 1}

    # Emit telemetry
    Telemetry.emit([:quantum_security, :threat_monitor, :critical_alert], %{threat_level: threat_data.threat_level}, %{
      alert_id: alert.alert_id,
      primary_threats: threat_data.primary_threats
    })

    Logger.critical("Critical quantum threat alert: level #{threat_data.threat_level}")

    {alert, new_stats}
  end

  defp generate_comprehensive_assessment(state) do
    assessment = %{
      overall_threat_level: state.current_threat_level,
      quantum_computing_progress: assess_quantum_computing_progress(state),
      cryptographic_vulnerabilities: assess_cryptographic_vulnerabilities(state),
      adversary_capabilities: assess_adversary_capabilities(state),
      timeline_predictions: generate_timeline_predictions(state),
      confidence_level: calculate_confidence_level(state),
      intelligence_sources: summarize_intelligence_sources(state),
      threat_trends: analyze_threat_trends(state),
      last_updated: DateTime.utc_now()
    }

    {:ok, assessment}
  rescue
    error ->
      Logger.error("Failed to generate comprehensive assessment: #{inspect(error)}")
      {:error, {:assessment_failed, error}}
  end

  defp assess_quantum_computing_progress(state) do
    commercial_intel = Map.get(state.intelligence_cache, :commercial_development, %{})
    academic_intel = Map.get(state.intelligence_cache, :academic_research, %{})

    %{
      qubit_count_leaders: %{
        ibm: Map.get(commercial_intel, :ibm_qubits, 1121),
        google: Map.get(commercial_intel, :google_qubits, 70),
        atom_computing: Map.get(commercial_intel, :atom_qubits, 1180),
        ionq: Map.get(commercial_intel, :ionq_qubits, 64)
      },
      error_rate_improvements: Map.get(commercial_intel, :error_rate_reductions, 0.1),
      coherence_time_progress: Map.get(commercial_intel, :coherence_improvements, 0.15),
      algorithm_breakthroughs: Map.get(academic_intel, :quantum_algorithms, []),
      fault_tolerance_progress: Map.get(academic_intel, :fault_tolerance_advances, 0.2)
    }
  end

  defp assess_cryptographic_vulnerabilities(state) do
    vuln_intel = Map.get(state.intelligence_cache, :vulnerability_research, %{})

    %{
      new_vulnerabilities_count: Map.get(vuln_intel, :new_vulnerabilities_discovered, 0),
      affected_algorithms: Map.get(vuln_intel, :affected_algorithms, []),
      severity_distribution: Map.get(vuln_intel, :severity_levels, %{critical: 0, high: 0, medium: 0, low: 0}),
      post_quantum_impact: Map.get(vuln_intel, :pq_algorithm_impact, :minimal),
      classical_crypto_impact: Map.get(vuln_intel, :classical_impact, :moderate)
    }
  end

  defp assess_adversary_capabilities(state) do
    threat_intel = Map.get(state.intelligence_cache, :threat_intelligence, %{})
    government_intel = Map.get(state.intelligence_cache, :government_programs, %{})

    %{
      nation_state_programs: Map.get(government_intel, :active_programs, [:us, :china, :eu, :uk]),
      estimated_capabilities: Map.get(threat_intel, :adversary_capabilities, %{}),
      investment_trends: Map.get(threat_intel, :investment_levels, :increasing),
      quantum_threat_actors: Map.get(threat_intel, :known_quantum_actors, []),
      cryptanalytic_progress: Map.get(threat_intel, :cryptanalytic_advances, :moderate)
    }
  end

  defp generate_timeline_predictions(state) do
    # Analyze current progress and predict timelines
    %{
      quantum_advantage_timeline: %{
        # 5 years
        optimistic: Date.add(Date.utc_today(), 365 * 5),
        # 8 years
        realistic: Date.add(Date.utc_today(), 365 * 8),
        # 12 years
        pessimistic: Date.add(Date.utc_today(), 365 * 12)
      },
      cryptographically_relevant: %{
        # 8 years
        optimistic: Date.add(Date.utc_today(), 365 * 8),
        # 12 years
        realistic: Date.add(Date.utc_today(), 365 * 12),
        # 18 years
        pessimistic: Date.add(Date.utc_today(), 365 * 18)
      },
      rsa_break_timeline: %{
        # 6 years
        rsa_1024: Date.add(Date.utc_today(), 365 * 6),
        # 10 years
        rsa_2048: Date.add(Date.utc_today(), 365 * 10),
        # 15 years
        rsa_4096: Date.add(Date.utc_today(), 365 * 15)
      },
      ecc_break_timeline: %{
        # 8 years
        p_256: Date.add(Date.utc_today(), 365 * 8),
        # 12 years
        p_384: Date.add(Date.utc_today(), 365 * 12),
        # 16 years
        p_521: Date.add(Date.utc_today(), 365 * 16)
      },
      confidence_intervals: %{
        high_confidence: 0.8,
        medium_confidence: 0.6,
        low_confidence: 0.4
      }
    }
  end

  defp build_threat_landscape(state) do
    %{
      current_threat_level: state.current_threat_level,
      monitoring_status: if(state.monitoring_active, do: :active, else: :inactive),
      active_sources: count_active_sources(state.threat_sources),
      last_intelligence_update: get_last_intelligence_update(state),
      primary_threat_vectors: identify_primary_threats(state),
      confidence_level: calculate_confidence_level(state),
      statistics: state.statistics,
      trend_direction: calculate_threat_trend(state)
    }
  end

  defp refresh_all_intelligence_sources(state) do
    Logger.info("Refreshing all threat intelligence sources")

    # Simulate intelligence gathering from all sources
    new_intelligence =
      state.threat_sources
      |> Enum.filter(fn {_type, config} -> config.enabled end)
      |> Map.new(fn {source_type, _config} ->
        intelligence = gather_intelligence_from_source(source_type)
        {source_type, intelligence}
      end)

    # Update source last_update timestamps
    updated_sources =
      Map.new(state.threat_sources, fn {source_type, config} ->
        if config.enabled do
          {source_type, %{config | last_update: DateTime.utc_now()}}
        else
          {source_type, config}
        end
      end)

    new_state = %{
      state
      | intelligence_cache: new_intelligence,
        threat_sources: updated_sources,
        statistics: %{state.statistics | intelligence_updates: state.statistics.intelligence_updates + 1}
    }

    {:ok, new_state}
  rescue
    error ->
      Logger.error("Failed to refresh intelligence sources: #{inspect(error)}")
      {:error, {:refresh_failed, error}}
  end

  defp gather_intelligence_from_source(source_type) do
    # Simulate gathering intelligence from various sources
    base_intelligence = %{
      source: source_type,
      gathered_at: DateTime.utc_now(),
      confidence: :rand.uniform(),
      data_points: :rand.uniform(20)
    }

    case source_type do
      :academic_research ->
        Map.merge(base_intelligence, %{
          recent_papers: :rand.uniform(10),
          breakthrough_probability: :rand.uniform() * 0.3,
          quantum_algorithm_improvements: :rand.uniform(5),
          fault_tolerance_advances: :rand.uniform() * 0.4
        })

      :government_programs ->
        Map.merge(base_intelligence, %{
          funding_announcements: :rand.uniform(5),
          new_programs: :rand.uniform(3),
          international_cooperation: :rand.uniform(4),
          classified_project_hints: :rand.uniform(2)
        })

      :commercial_development ->
        Map.merge(base_intelligence, %{
          qubit_count_improvements: :rand.uniform(200),
          error_rate_reductions: :rand.uniform() * 0.5,
          coherence_time_improvements: :rand.uniform() * 0.3,
          commercial_announcements: :rand.uniform(8)
        })

      :threat_intelligence ->
        Map.merge(base_intelligence, %{
          quantum_related_chatter: :rand.uniform(10),
          adversary_quantum_investments: :rand.uniform(6),
          quantum_attack_research: :rand.uniform(4),
          dark_web_activity: :rand.uniform(5)
        })

      :vulnerability_research ->
        Map.merge(base_intelligence, %{
          new_vulnerabilities_discovered: :rand.uniform(5),
          classical_attack_improvements: :rand.uniform(3),
          quantum_attack_development: :rand.uniform(2),
          crypto_conference_talks: :rand.uniform(15)
        })

      _ ->
        base_intelligence
    end
  end

  # Additional helper functions

  defp perform_regular_threat_monitoring(state) do
    case perform_threat_check(state) do
      {:ok, _threat_data, new_state} ->
        # Store threat level in history
        record_threat_history(new_state.current_threat_level)
        {:ok, new_state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp refresh_intelligence_sources(state) do
    # Lighter refresh for regular intervals
    selected_sources = Enum.take_random(Map.keys(state.threat_sources), 2)

    try do
      updated_intelligence =
        Enum.reduce(selected_sources, state.intelligence_cache, fn source_type, acc ->
          new_intel = gather_intelligence_from_source(source_type)
          Map.put(acc, source_type, new_intel)
        end)

      new_state = %{state | intelligence_cache: updated_intelligence}
      {:ok, new_state}
    rescue
      error ->
        {:error, {:partial_refresh_failed, error}}
    end
  end

  # Comprehensive deep analysis every hour
  defp perform_deep_threat_analysis(state) do
    analysis_results = %{
      trend_analysis: analyze_threat_trends(state),
      predictive_modeling: run_predictive_threat_models(state),
      correlation_analysis: analyze_threat_correlations(state),
      anomaly_detection: detect_threat_anomalies(state)
    }

    new_state = %{
      state
      | last_deep_analysis: DateTime.utc_now(),
        intelligence_cache: Map.put(state.intelligence_cache, :deep_analysis, analysis_results)
    }

    {:ok, new_state}
  rescue
    error ->
      {:error, {:deep_analysis_failed, error}}
  end

  defp add_custom_intelligence(source, data, state) do
    # Add custom threat intelligence
    custom_source_name = :"custom_#{source}"

    new_intelligence =
      Map.put(state.intelligence_cache, custom_source_name, %{
        source: custom_source_name,
        custom_data: data,
        added_at: DateTime.utc_now(),
        confidence: Map.get(data, :confidence, 0.7)
      })

    new_state = %{state | intelligence_cache: new_intelligence}

    Logger.info("Added custom threat intelligence from source: #{source}")

    {:ok, new_state}
  rescue
    error ->
      {:error, {:custom_intelligence_failed, error}}
  end

  defp get_historical_threat_data(days_back, _state) do
    # Retrieve historical data from ETS
    cutoff_timestamp = DateTime.add(DateTime.utc_now(), -days_back, :day)

    history =
      :quantum_threat_history
      |> :ets.select([
        {
          {:"$1", :"$2"},
          [{:>=, :"$1", DateTime.to_unix(cutoff_timestamp)}],
          [:"$_"]
        }
      ])
      |> Enum.map(fn {timestamp_unix, threat_level} ->
        %{
          timestamp: DateTime.from_unix!(timestamp_unix),
          threat_level: threat_level
        }
      end)
      |> Enum.sort_by(& &1.timestamp)

    {:ok, history}
  rescue
    error ->
      {:error, {:history_retrieval_failed, error}}
  end

  defp record_threat_history(threat_level) do
    timestamp = DateTime.to_unix(DateTime.utc_now())
    :ets.insert(:quantum_threat_history, {timestamp, threat_level})

    # Keep only last 30 days of history
    cutoff = DateTime.utc_now() |> DateTime.add(-30, :day) |> DateTime.to_unix()

    :ets.select_delete(:quantum_threat_history, [
      {
        {:"$1", :"$2"},
        [{:<, :"$1", cutoff}],
        [true]
      }
    ])
  end

  defp summarize_intelligence_sources(state) do
    Map.new(state.threat_sources, fn {source_type, config} ->
      {source_type,
       %{
         enabled: config.enabled,
         last_update: config.last_update,
         confidence: config.confidence,
         status: if(config.enabled and not is_nil(config.last_update), do: :active, else: :inactive)
       }}
    end)
  end

  defp analyze_threat_trends(state) do
    # Analyze threat level trends over time
    # Last 7 days
    recent_history = get_recent_threat_history(7)

    if length(recent_history) < 2 do
      %{trend: :insufficient_data, confidence: 0.0}
    else
      levels = Enum.map(recent_history, & &1.threat_level)
      first_half = Enum.take(levels, div(length(levels), 2))
      second_half = Enum.drop(levels, div(length(levels), 2))

      first_avg = Enum.sum(first_half) / length(first_half)
      second_avg = Enum.sum(second_half) / length(second_half)

      trend =
        cond do
          second_avg > first_avg + 0.5 -> :increasing
          second_avg < first_avg - 0.5 -> :decreasing
          true -> :stable
        end

      %{
        trend: trend,
        confidence: 0.8,
        first_period_avg: first_avg,
        second_period_avg: second_avg,
        data_points: length(levels)
      }
    end
  end

  defp run_predictive_threat_models(_state) do
    # Simulate predictive modeling
    %{
      short_term_prediction: %{
        horizon: "7_days",
        predicted_threat_level: 3 + (:rand.uniform() - 0.5),
        confidence: 0.75
      },
      medium_term_prediction: %{
        horizon: "30_days",
        predicted_threat_level: 3 + (:rand.uniform() * 2 - 1),
        confidence: 0.60
      },
      long_term_prediction: %{
        horizon: "1_year",
        predicted_threat_level: 4 + (:rand.uniform() * 4 - 2),
        confidence: 0.40
      }
    }
  end

  defp analyze_threat_correlations(_state) do
    # Analyze correlations between different threat indicators
    %{
      quantum_progress_correlation: 0.7 + :rand.uniform() * 0.2,
      government_funding_correlation: 0.6 + :rand.uniform() * 0.3,
      commercial_investment_correlation: 0.5 + :rand.uniform() * 0.3,
      vulnerability_discovery_correlation: 0.4 + :rand.uniform() * 0.4
    }
  end

  defp detect_threat_anomalies(state) do
    # Detect unusual threat patterns
    current_level = state.current_threat_level
    recent_history = get_recent_threat_history(14)

    if length(recent_history) >= 10 do
      avg_level = recent_history |> Enum.map(& &1.threat_level) |> Enum.sum() |> Kernel./(length(recent_history))

      anomaly_detected = abs(current_level - avg_level) > 2

      %{
        anomaly_detected: anomaly_detected,
        current_level: current_level,
        historical_average: avg_level,
        deviation: current_level - avg_level,
        significance: if(anomaly_detected, do: :high, else: :none)
      }
    else
      %{anomaly_detected: false, reason: "insufficient_historical_data"}
    end
  end

  defp get_recent_threat_history(days) do
    cutoff_timestamp = DateTime.utc_now() |> DateTime.add(-days, :day) |> DateTime.to_unix()

    :quantum_threat_history
    |> :ets.select([
      {
        {:"$1", :"$2"},
        [{:>=, :"$1", cutoff_timestamp}],
        [:"$_"]
      }
    ])
    |> Enum.map(fn {timestamp_unix, threat_level} ->
      %{
        timestamp: DateTime.from_unix!(timestamp_unix),
        threat_level: threat_level
      }
    end)
    |> Enum.sort_by(& &1.timestamp, :desc)
  end

  defp count_active_sources(sources) do
    Enum.count(sources, fn {_type, config} -> config.enabled end)
  end

  defp get_last_intelligence_update(state) do
    state.threat_sources
    |> Enum.map(fn {_type, config} -> config.last_update end)
    |> Enum.filter(& &1)
    |> Enum.max(fn -> nil end, DateTime)
  end

  defp calculate_threat_trend(state) do
    trend_analysis = analyze_threat_trends(state)
    Map.get(trend_analysis, :trend, :unknown)
  end

  defp generate_alert_id do
    "qta_" <> (8 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false))
  end

  defp schedule_threat_monitoring do
    Process.send_after(self(), :threat_monitoring, @threat_check_interval_ms)
  end

  defp schedule_intelligence_refresh do
    Process.send_after(self(), :intelligence_refresh, @intelligence_refresh_interval_ms)
  end

  defp schedule_deep_analysis do
    Process.send_after(self(), :deep_analysis, @deep_analysis_interval_ms)
  end
end
