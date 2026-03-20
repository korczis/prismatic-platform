# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticLiveIntelligence.IntelligenceStream.MarketStream do
  @moduledoc """
  Real-time Market Intelligence stream monitoring.

  Monitors:
  - Competitive intelligence
  - Industry changes and trends
  - Market sentiment analysis
  - Financial market movements
  - Regulatory changes
  """

  use GenServer
  require Logger

  @refresh_interval 90_000  # 1.5 minutes
  @financial_check_interval 600_000  # 10 minutes

  defstruct [
    :session_id,
    :entity,
    :config,
    :timer_ref,
    :financial_timer_ref,
    :last_check,
    :events_streamed,
    :market_feeds,
    :tracked_competitors
  ]

  ## Public API

  @doc """
  Start Market Intelligence stream monitoring.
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

    # Subscribe to market intelligence events
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "market:competitive:*")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "market:industry:*")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "market:financial:*")

    # Start periodic monitoring
    timer_ref = Process.send_after(self(), :periodic_check, @refresh_interval)
    financial_timer_ref = Process.send_after(self(), :financial_check, @financial_check_interval)

    Logger.info("Started Market Intelligence stream monitoring for session: #{session_id}")

    state = %__MODULE__{
      session_id: session_id,
      entity: entity,
      config: config,
      timer_ref: timer_ref,
      financial_timer_ref: financial_timer_ref,
      last_check: System.system_time(:millisecond),
      events_streamed: 0,
      market_feeds: initialize_market_feeds(),
      tracked_competitors: identify_competitors(entity)
    }

    # Initialize market monitoring
    initialize_market_monitoring(state)

    {:ok, state}
  end

  @impl true
  def handle_info(:periodic_check, state) do
    # Check for market intelligence updates
    new_events = check_market_events(state)

    # Process and stream events
    updated_state = process_market_events(state, new_events)

    # Schedule next check
    timer_ref = Process.send_after(self(), :periodic_check, @refresh_interval)

    Logger.debug("Market stream periodic check - #{length(new_events)} new events")

    {:noreply, %{updated_state | timer_ref: timer_ref}}
  end

  @impl true
  def handle_info(:financial_check, state) do
    # Check financial markets and indicators
    financial_events = check_financial_events(state)

    # Process financial intelligence
    updated_state = process_financial_events(state, financial_events)

    # Schedule next financial check
    financial_timer_ref = Process.send_after(self(), :financial_check, @financial_check_interval)

    Logger.debug("Financial market check - #{length(financial_events)} new events")

    {:noreply, %{updated_state | financial_timer_ref: financial_timer_ref}}
  end

  @impl true
  def handle_info({:competitive_intelligence_update, intel_data}, state) do
    event = %{
      type: :competitive_intelligence,
      intelligence: intel_data,
      entity: state.entity,
      session_id: state.session_id,
      timestamp: System.system_time(:millisecond),
      stream_type: :market,
      relevance: assess_competitive_relevance(intel_data, state.entity),
      impact: Map.get(intel_data, :impact, :medium)
    }

    stream_market_event(event)

    {:noreply, %{state | events_streamed: state.events_streamed + 1}}
  end

  @impl true
  def handle_info({:industry_change_detected, change_data}, state) do
    event = %{
      type: :industry_change,
      change: change_data,
      entity: state.entity,
      session_id: state.session_id,
      timestamp: System.system_time(:millisecond),
      stream_type: :market,
      impact_level: Map.get(change_data, :impact_level, :medium),
      affected_sectors: Map.get(change_data, :sectors, [])
    }

    stream_market_event(event)

    {:noreply, %{state | events_streamed: state.events_streamed + 1}}
  end

  @impl true
  def handle_info({:market_sentiment_shift, sentiment_data}, state) do
    event = %{
      type: :market_sentiment_shift,
      sentiment: sentiment_data,
      entity: state.entity,
      session_id: state.session_id,
      timestamp: System.system_time(:millisecond),
      stream_type: :market,
      sentiment_change: Map.get(sentiment_data, :change, :neutral),
      confidence: Map.get(sentiment_data, :confidence, 0.5)
    }

    stream_market_event(event)

    {:noreply, %{state | events_streamed: state.events_streamed + 1}}
  end

  @impl true
  def handle_info(_message, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    if state.timer_ref, do: Process.cancel_timer(state.timer_ref)
    if state.financial_timer_ref, do: Process.cancel_timer(state.financial_timer_ref)
    Logger.info("Market Intelligence stream monitoring stopped: #{inspect(reason)}")
    :ok
  end

  ## Private Functions

  defp initialize_market_feeds do
    [
      %{name: "Bloomberg Terminal", type: :financial, priority: :high},
      %{name: "Reuters Market Data", type: :financial, priority: :high},
      %{name: "TechCrunch", type: :industry_news, priority: :medium},
      %{name: "Crunchbase", type: :competitive, priority: :medium},
      %{name: "Pitchbook", type: :competitive, priority: :medium},
      %{name: "CB Insights", type: :market_analysis, priority: :high},
      %{name: "Gartner Research", type: :industry_analysis, priority: :high}
    ]
  end

  defp identify_competitors(entity) do
    case entity.type do
      :company ->
        # In reality, would use AI/ML to identify competitors
        generate_mock_competitors(entity.identifier)

      _ ->
        []
    end
  end

  defp initialize_market_monitoring(state) do
    entity = state.entity

    # Set up market monitoring based on entity type
    case entity.type do
      :company ->
        monitor_company_market_intelligence(entity.identifier, state.session_id)

      :domain ->
        monitor_domain_market_trends(entity.identifier, state.session_id)

      _ ->
        monitor_generic_market_trends(entity, state.session_id)
    end
  end

  defp check_market_events(state) do
    # Simulate market event checking
    simulated_events = [
      maybe_generate_competitive_move(state),
      maybe_generate_industry_trend(state),
      maybe_generate_regulatory_change(state),
      maybe_generate_market_opportunity(state),
      maybe_generate_sentiment_change(state)
    ]

    Enum.reject(simulated_events, &is_nil/1)
  end

  defp check_financial_events(state) do
    # Simulate financial event checking
    simulated_events = [
      maybe_generate_stock_movement(state),
      maybe_generate_funding_news(state),
      maybe_generate_economic_indicator(state),
      maybe_generate_currency_movement(state)
    ]

    Enum.reject(simulated_events, &is_nil/1)
  end

  defp process_market_events(state, events) do
    Enum.each(events, &stream_market_event/1)

    %{
      state |
      events_streamed: state.events_streamed + length(events),
      last_check: System.system_time(:millisecond)
    }
  end

  defp process_financial_events(state, events) do
    Enum.each(events, &stream_market_event/1)

    %{
      state |
      events_streamed: state.events_streamed + length(events)
    }
  end

  defp stream_market_event(event) do
    # Send to Broadway pipeline for correlation
    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:market_events",
      {:market_stream_event, event}
    )

    # Send to session-specific topic
    if Map.get(event, :session_id) do
      Phoenix.PubSub.broadcast!(
        PrismaticWeb.PubSub,
        "live_intelligence:session:#{event.session_id}",
        {:market_stream_event, event}
      )
    end

    # High impact events get broader broadcast
    if Map.get(event, :impact) in [:high, :critical] or Map.get(event, :impact_level) in [:high, :critical] do
      Phoenix.PubSub.broadcast!(
        PrismaticWeb.PubSub,
        "market:intelligence:alert",
        {:market_intelligence_update, event}
      )
    end
  end

  # Market monitoring functions
  defp monitor_company_market_intelligence(company_name, session_id) do
    Task.Supervisor.start_child(
      PrismaticLiveIntelligence.TaskSupervisor,
      fn ->
        simulate_company_market_monitoring(company_name, session_id)
      end
    )
  end

  defp monitor_domain_market_trends(domain, session_id) do
    Task.Supervisor.start_child(
      PrismaticLiveIntelligence.TaskSupervisor,
      fn ->
        simulate_domain_market_monitoring(domain, session_id)
      end
    )
  end

  defp monitor_generic_market_trends(entity, session_id) do
    Task.Supervisor.start_child(
      PrismaticLiveIntelligence.TaskSupervisor,
      fn ->
        simulate_generic_market_monitoring(entity, session_id)
      end
    )
  end

  # Simulation functions
  defp simulate_company_market_monitoring(company, session_id) do # REAL:DEMO_OK - demo/simulation data generator
    :timer.sleep(3000)

    intel_data = %{
      type: :company_analysis,
      company: company,
      analysis_type: Enum.random([:funding, :product_launch, :partnership, :acquisition]),
      impact: Enum.random([:low, :medium, :high]),
      confidence: :rand.uniform() * 0.8 + 0.2,
      session_id: session_id
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "market:competitive:company",
      {:competitive_intelligence_update, intel_data}
    )
  end

  defp simulate_domain_market_monitoring(domain, session_id) do # REAL:DEMO_OK - demo/simulation data generator
    :timer.sleep(2000)

    trend_data = %{
      type: :domain_trends,
      domain: domain,
      trend_type: Enum.random([:traffic, :technology_adoption, :seo_ranking]),
      impact_level: Enum.random([:low, :medium, :high]),
      session_id: session_id
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "market:industry:web",
      {:industry_change_detected, trend_data}
    )
  end

  defp simulate_generic_market_monitoring(entity, session_id) do # REAL:DEMO_OK - demo/simulation data generator
    :timer.sleep(1500)

    market_data = %{
      type: :generic_market_analysis,
      entity: entity,
      analysis_focus: :general_trends,
      impact_level: :medium,
      session_id: session_id
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "market:intelligence:generic",
      {:market_intelligence_update, market_data}
    )
  end

  # Event generation functions
  defp maybe_generate_competitive_move(state) do
    if length(state.tracked_competitors) > 0 and :rand.uniform() < 0.25 do  # 25% chance
      competitor = Enum.random(state.tracked_competitors)

      %{
        type: :competitive_move,
        entity: state.entity,
        competitor: competitor,
        move_type: Enum.random([:product_launch, :pricing_change, :partnership, :acquisition]),
        impact: Enum.random([:medium, :high]),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :market
      }
    end
  end

  defp maybe_generate_industry_trend(state) do
    if :rand.uniform() < 0.2 do  # 20% chance
      %{
        type: :industry_trend,
        entity: state.entity,
        trend: Enum.random([:ai_adoption, :digital_transformation, :sustainability, :remote_work]),
        trend_direction: Enum.random([:increasing, :decreasing, :stabilizing]),
        impact_level: Enum.random([:medium, :high]),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :market
      }
    end
  end

  defp maybe_generate_regulatory_change(state) do
    if :rand.uniform() < 0.1 do  # 10% chance
      %{
        type: :regulatory_change,
        entity: state.entity,
        regulation_type: Enum.random([:gdpr, :financial, :environmental, :labor]),
        change_impact: Enum.random([:positive, :negative, :neutral]),
        compliance_deadline: System.system_time(:millisecond) + :rand.uniform(90) * 24 * 60 * 60 * 1000,
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :market
      }
    end
  end

  defp maybe_generate_market_opportunity(state) do
    if :rand.uniform() < 0.15 do  # 15% chance
      %{
        type: :market_opportunity,
        entity: state.entity,
        opportunity_type: Enum.random([:new_market, :technology_gap, :partnership]),
        market_size: Enum.random([:small, :medium, :large]),
        time_sensitivity: Enum.random([:low, :medium, :high]),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :market
      }
    end
  end

  defp maybe_generate_sentiment_change(state) do
    if :rand.uniform() < 0.2 do  # 20% chance
      %{
        type: :market_sentiment_change,
        entity: state.entity,
        previous_sentiment: Enum.random([:positive, :neutral, :negative]),
        current_sentiment: Enum.random([:positive, :neutral, :negative]),
        sentiment_strength: :rand.uniform() * 0.8 + 0.2,
        factors: [Enum.random(["news", "earnings", "analyst_reports", "social_media"])],
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :market
      }
    end
  end

  defp maybe_generate_stock_movement(state) do
    if state.entity.type == :company and :rand.uniform() < 0.3 do  # 30% for companies
      %{
        type: :stock_price_movement,
        entity: state.entity,
        price_change_percent: (:rand.uniform() - 0.5) * 20,  # -10% to +10%
        volume_change: (:rand.uniform() - 0.5) * 100,
        market_cap_impact: :rand.uniform() * 1000000,
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :market
      }
    end
  end

  defp maybe_generate_funding_news(state) do
    if state.entity.type == :company and :rand.uniform() < 0.05 do  # 5% for companies
      %{
        type: :funding_announcement,
        entity: state.entity,
        funding_round: Enum.random(["Seed", "Series A", "Series B", "Series C", "IPO"]),
        amount: :rand.uniform(100) * 1000000,  # $1M to $100M
        lead_investor: "Investor #{:rand.uniform(100)}",
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :market
      }
    end
  end

  defp maybe_generate_economic_indicator(state) do
    if :rand.uniform() < 0.1 do  # 10% chance
      %{
        type: :economic_indicator,
        entity: state.entity,
        indicator: Enum.random([:gdp, :inflation, :unemployment, :interest_rates]),
        value_change: (:rand.uniform() - 0.5) * 5,  # -2.5% to +2.5%
        geographic_scope: Enum.random([:local, :national, :global]),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :market
      }
    end
  end

  defp maybe_generate_currency_movement(state) do
    if :rand.uniform() < 0.2 do  # 20% chance
      %{
        type: :currency_movement,
        entity: state.entity,
        currency_pair: Enum.random(["USD/EUR", "USD/CZK", "EUR/CZK", "USD/JPY"]),
        change_percent: (:rand.uniform() - 0.5) * 4,  # -2% to +2%
        volatility: Enum.random([:low, :medium, :high]),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :market
      }
    end
  end

  defp generate_mock_competitors(company_name) do
    base_name = String.replace(company_name, ~r/\s+(s\.r\.o\.|Ltd\.|Inc\.|Corp\.?)$/i, "")

    [
      "Competitor A of #{base_name}",
      "#{base_name} Rival Corp",
      "Alternative to #{base_name}",
      "#{base_name} Challenger Ltd"
    ]
  end

  defp assess_competitive_relevance(intel_data, _entity) do
    # Simplified relevance scoring
    base_relevance = 0.5

    relevance = case Map.get(intel_data, :analysis_type) do
      :funding -> base_relevance + 0.3
      :acquisition -> base_relevance + 0.4
      :product_launch -> base_relevance + 0.2
      _ -> base_relevance
    end

    min(relevance, 1.0)
  end
end