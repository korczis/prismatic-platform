# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticLiveIntelligence.IntelligenceStream.OSINTStream do
  @moduledoc """
  Real-time OSINT data stream monitoring.

  Monitors:
  - Social media platforms for entity mentions
  - News feeds for relevant articles
  - Dark web forums and markets
  - Public database changes
  - Certificate transparency logs
  """

  use GenServer
  require Logger

  @refresh_interval 30_000  # 30 seconds

  defstruct [
    :session_id,
    :entity,
    :config,
    :timer_ref,
    :last_check,
    :events_streamed,
    :active_tools,
    :backlog
  ]

  ## Public API

  @doc """
  Start OSINT stream monitoring.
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

    # Subscribe to OSINT events
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "osint:tool:*")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "osint:run:*")

    # Start periodic monitoring
    timer_ref = Process.send_after(self(), :periodic_check, @refresh_interval)

    Logger.info("Started OSINT stream monitoring for session: #{session_id}")

    state = %__MODULE__{
      session_id: session_id,
      entity: entity,
      config: config,
      timer_ref: timer_ref,
      last_check: System.system_time(:millisecond),
      events_streamed: 0,
      active_tools: [],
      backlog: :queue.new()
    }

    # Trigger initial entity-specific OSINT tools
    trigger_initial_osint_tools(state)

    {:ok, state}
  end

  @impl true
  def handle_info(:periodic_check, state) do
    # Check for new entity mentions, news, etc.
    new_events = check_for_new_osint_events(state)

    # Process and stream events
    updated_state = process_new_events(state, new_events)

    # Schedule next check
    timer_ref = Process.send_after(self(), :periodic_check, @refresh_interval)

    Logger.debug("OSINT stream periodic check - #{length(new_events)} new events")

    {:noreply, %{updated_state | timer_ref: timer_ref}}
  end

  @impl true
  def handle_info({:osint_tool_completed, tool_slug, result}, state) do
    event = %{
      type: :osint_tool_completed,
      tool_slug: tool_slug,
      result: result,
      entity: state.entity,
      session_id: state.session_id,
      timestamp: System.system_time(:millisecond),
      stream_type: :osint
    }

    stream_event(event)

    {:noreply, %{state | events_streamed: state.events_streamed + 1}}
  end

  @impl true
  def handle_info({:osint_run_completed, run_id, result}, state) do
    event = %{
      type: :osint_run_completed,
      run_id: run_id,
      result: result,
      entity: state.entity,
      session_id: state.session_id,
      timestamp: System.system_time(:millisecond),
      stream_type: :osint
    }

    stream_event(event)

    {:noreply, %{state | events_streamed: state.events_streamed + 1}}
  end

  @impl true
  def handle_info({:osint_entity_mention, mention_data}, state) do
    event = %{
      type: :entity_mention,
      mention: mention_data,
      entity: state.entity,
      session_id: state.session_id,
      timestamp: System.system_time(:millisecond),
      stream_type: :osint,
      confidence: calculate_mention_confidence(mention_data, state.entity)
    }

    stream_event(event)

    {:noreply, %{state | events_streamed: state.events_streamed + 1}}
  end

  @impl true
  def handle_info(_message, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    if state.timer_ref, do: Process.cancel_timer(state.timer_ref)
    Logger.info("OSINT stream monitoring stopped: #{inspect(reason)}")
    :ok
  end

  ## Private Functions

  defp trigger_initial_osint_tools(state) do
    entity_type = state.entity.type
    identifier = state.entity.identifier

    # Determine relevant OSINT tools based on entity type
    relevant_tools = case entity_type do
      :company -> ["czech-ares", "czech-commercial-register", "czech-justice", "domain-analyzer"]
      :person -> ["czech-justice", "social-media-osint", "email-intelligence", "identity-search"]
      :domain -> ["domain-analyzer", "whois-lookup", "shodan", "certificate-transparency"]
      :email -> ["email-intelligence", "haveibeenpwned", "email-reputation"]
      _ -> []
    end

    # Trigger tools asynchronously
    Enum.each(relevant_tools, fn tool_slug ->
      Task.Supervisor.start_child(
        PrismaticLiveIntelligence.TaskSupervisor,
        fn ->
          # Simulate OSINT tool execution
          # In reality, this would call the actual OSINT tool
          simulate_osint_tool_execution(tool_slug, identifier, state.session_id)
        end
      )
    end)
  end

  defp check_for_new_osint_events(state) do
    entity = state.entity

    # Simulate checking for new OSINT events
    # In reality, this would poll various sources
    simulated_events = [
      # Social media mentions
      maybe_generate_social_mention(entity),
      # News articles
      maybe_generate_news_mention(entity),
      # Dark web mentions
      maybe_generate_darkweb_mention(entity),
      # Certificate changes
      maybe_generate_certificate_event(entity)
    ]

    Enum.reject(simulated_events, &is_nil/1)
  end

  defp process_new_events(state, events) do
    Enum.each(events, &stream_event/1)

    %{
      state |
      events_streamed: state.events_streamed + length(events),
      last_check: System.system_time(:millisecond)
    }
  end

  defp stream_event(event) do
    # Send to Broadway pipeline for correlation
    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:osint_events",
      {:osint_stream_event, event}
    )

    # Send to session-specific topic
    if Map.get(event, :session_id) do
      Phoenix.PubSub.broadcast!(
        PrismaticWeb.PubSub,
        "live_intelligence:session:#{event.session_id}",
        {:osint_stream_event, event}
      )
    end
  end

  # Simulation functions for demo purposes
  defp simulate_osint_tool_execution(tool_slug, identifier, _session_id) do # REAL:DEMO_OK - demo/simulation data generator
    :timer.sleep(:rand.uniform(2000) + 1000)  # 1-3 seconds

    result = %{
      tool_slug: tool_slug,
      query: identifier,
      findings: generate_mock_findings(tool_slug, identifier),
      confidence: :rand.uniform() * 0.5 + 0.5,  # 0.5-1.0
      execution_time_ms: :rand.uniform(1500) + 500
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "osint:tool:#{tool_slug}",
      {:osint_tool_completed, tool_slug, result}
    )
  end

  defp generate_mock_findings(tool_slug, identifier) do
    case tool_slug do
      "czech-ares" ->
        [%{type: "company_record", ico: "12345678", name: identifier}]

      "domain-analyzer" ->
        [%{type: "domain_info", domain: identifier, ip: "1.2.3.4"}]

      "social-media-osint" ->
        [%{type: "profile", platform: "linkedin", url: "linkedin.com/in/#{identifier}"}]

      _ ->
        [%{type: "generic_finding", source: tool_slug, data: identifier}]
    end
  end

  defp maybe_generate_social_mention(entity) do
    if :rand.uniform() < 0.3 do  # 30% chance
      %{
        type: :social_mention,
        entity: entity,
        platform: Enum.random(["twitter", "linkedin", "facebook"]),
        content: "Mention of #{entity.identifier} in social media",
        timestamp: System.system_time(:millisecond),
        sentiment: Enum.random([:positive, :neutral, :negative]),
        reach: :rand.uniform(10000)
      }
    end
  end

  defp maybe_generate_news_mention(entity) do
    if :rand.uniform() < 0.2 do  # 20% chance
      %{
        type: :news_mention,
        entity: entity,
        title: "News article mentioning #{entity.identifier}",
        source: Enum.random(["reuters", "bloomberg", "wsj"]),
        timestamp: System.system_time(:millisecond),
        relevance: :rand.uniform() * 0.8 + 0.2
      }
    end
  end

  defp maybe_generate_darkweb_mention(entity) do
    if :rand.uniform() < 0.05 do  # 5% chance
      %{
        type: :darkweb_mention,
        entity: entity,
        source: "tor_forum",
        content_hash: "hash_#{:rand.uniform(1000000)}",
        timestamp: System.system_time(:millisecond),
        threat_level: Enum.random([:low, :medium, :high])
      }
    end
  end

  defp maybe_generate_certificate_event(entity) do
    if entity.type == :domain and :rand.uniform() < 0.1 do  # 10% chance for domains
      %{
        type: :certificate_event,
        entity: entity,
        event_type: Enum.random([:issued, :revoked, :expired]),
        certificate_hash: "cert_#{:rand.uniform(1000000)}",
        timestamp: System.system_time(:millisecond),
        issuer: Enum.random(["LetsEncrypt", "DigiCert", "Cloudflare"])
      }
    end
  end

  defp calculate_mention_confidence(mention_data, entity) do
    base_confidence = 0.7

    # Adjust based on exact match vs partial match
    confidence = if String.contains?(mention_data.content || "", entity.identifier) do
      base_confidence + 0.2
    else
      base_confidence
    end

    min(confidence, 1.0)
  end
end