defmodule PrismaticVisitorIntelligence.Mycelial.Bridge do
  @moduledoc """
  Mycelial network bridge for Visitor Intelligence.

  Propagates visitor intelligence patterns through the mycelial network:
  - High-value visitor alerts
  - Company identification patterns
  - Intent signal patterns
  - Conversion funnel patterns
  - Cross-domain visitor correlation

  ## Pattern Types

  1. **Visitor Patterns**: Engagement and intent signals
  2. **Company Patterns**: B2B identification and enrichment
  3. **Conversion Patterns**: Funnel progression signals
  4. **Alert Patterns**: High-value visitor notifications

  ## Cross-References

  - Mycelial Network: apps/prismatic/lib/prismatic/mycelium/
  - Living Intelligence: apps/prismatic/lib/prismatic/mycelium/living/
  - Pattern Evolution: apps/prismatic/lib/prismatic/evolution/
  """

  use GenServer

  require Logger

  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, CompanyProfile}

  @mycelial_namespace :visitor_intelligence
  @pubsub_topic "mycelial:visitor_intelligence"

  defstruct [
    :metrics,
    :subscriptions,
    :pattern_cache
  ]

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Propagate high-value visitor alert through mycelial network.

  ## Examples

      Bridge.propagate_high_value_visitor(%VisitorSession{
        intent_score: 0.85,
        engagement_score: 0.90
      })

  """
  @spec propagate_high_value_visitor(VisitorSession.t()) :: :ok | {:error, term()}
  def propagate_high_value_visitor(%VisitorSession{} = session) do
    if session.intent_score >= 0.6 or session.engagement_score >= 0.7 do
      metadata = session.metadata || %{}
      pattern = %{
        namespace: @mycelial_namespace,
        type: :high_value_visitor,
        visitor_fingerprint: Map.get(metadata, :fingerprint),
        intent_score: session.intent_score,
        engagement_score: session.engagement_score,
        company_id: session.company_profile_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      broadcast_pattern(pattern)
    else
      :ok
    end
  end

  @doc """
  Propagate company identification pattern.

  ## Examples

      Bridge.propagate_company_identification(%CompanyProfile{
        name: "Acme Corp",
        industry: "Technology"
      })

  """
  @spec propagate_company_identification(CompanyProfile.t()) :: :ok | {:error, term()}
  def propagate_company_identification(%CompanyProfile{} = company) do
    pattern = %{
      namespace: @mycelial_namespace,
      type: :company_identification,
      company_id: company.id,
      company_name: company.name,
      domain: company.domain,
      industry: company.industry,
      employee_count: company.employee_count,
      lead_score: company.lead_score,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    broadcast_pattern(pattern)
  end

  @doc """
  Propagate intent signal pattern for cross-domain learning.

  ## Examples

      Bridge.propagate_intent_signal("visitor_123", :pricing_page, 0.85)

  """
  @spec propagate_intent_signal(String.t(), atom(), float()) :: :ok | {:error, term()}
  def propagate_intent_signal(visitor_fingerprint, signal_type, score) do
    pattern = %{
      namespace: @mycelial_namespace,
      type: :intent_signal,
      visitor_fingerprint: visitor_fingerprint,
      signal_type: signal_type,
      score: score,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    broadcast_pattern(pattern)
  end

  @doc """
  Propagate conversion funnel event.

  ## Examples

      Bridge.propagate_conversion_event("visitor_123", :demo_requested, %{
        source: "pricing_page",
        company: "Acme Corp"
      })

  """
  @spec propagate_conversion_event(String.t(), atom(), map()) :: :ok | {:error, term()}
  def propagate_conversion_event(visitor_fingerprint, event_type, metadata \\ %{}) do
    pattern = %{
      namespace: @mycelial_namespace,
      type: :conversion_event,
      visitor_fingerprint: visitor_fingerprint,
      event_type: event_type,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    broadcast_pattern(pattern)
  end

  @doc """
  Query mycelial network for similar visitors/patterns.

  ## Examples

      patterns = Bridge.query_similar_patterns(:high_value_visitor, %{
        industry: "Technology",
        min_intent_score: 0.7
      })

  """
  @spec query_similar_patterns(atom(), map()) :: [map()]
  def query_similar_patterns(pattern_type, criteria) do
    GenServer.call(__MODULE__, {:query_patterns, pattern_type, criteria}, 10_000)
  end

  @doc """
  Subscribe to mycelial patterns from other domains.

  ## Examples

      Bridge.subscribe_to_patterns([:osint_enrichment, :company_intel])

  """
  @spec subscribe_to_patterns([atom()]) :: :ok
  def subscribe_to_patterns(pattern_types) do
    GenServer.cast(__MODULE__, {:subscribe, pattern_types})
  end

  @doc """
  Get bridge statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("[Mycelial.Bridge] Starting visitor intelligence bridge...")

    # Subscribe to relevant mycelial topics
    subscribe_to_mycelial_network()

    state = %__MODULE__{
      metrics: %{
        patterns_sent: 0,
        patterns_received: 0,
        high_value_alerts: 0,
        company_identifications: 0
      },
      subscriptions: [],
      pattern_cache: :ets.new(:mycelial_pattern_cache, [:set, :private])
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state.metrics, state}
  end

  @impl true
  def handle_call({:query_patterns, pattern_type, criteria}, _from, state) do
    Logger.debug("[Mycelial.Bridge] Querying patterns: type=#{pattern_type}")

    # Query local pattern cache
    patterns =
      :ets.tab2list(state.pattern_cache)
      |> Enum.map(fn {_key, pattern} -> pattern end)
      |> Enum.filter(fn pattern ->
        pattern.type == pattern_type and matches_criteria?(pattern, criteria)
      end)
      |> Enum.take(100)

    {:reply, patterns, state}
  end

  @impl true
  def handle_cast({:subscribe, pattern_types}, state) do
    Logger.info("[Mycelial.Bridge] Subscribing to patterns: #{inspect(pattern_types)}")

    new_subscriptions = Enum.uniq(state.subscriptions ++ pattern_types)
    {:noreply, %{state | subscriptions: new_subscriptions}}
  end

  @impl true
  def handle_cast({:pattern_received, pattern}, state) do
    # Cache received pattern
    cache_key = {pattern.namespace, pattern.type, Map.get(pattern, :timestamp) || DateTime.utc_now()}
    :ets.insert(state.pattern_cache, {cache_key, pattern})

    # Update metrics
    new_metrics = %{state.metrics | patterns_received: state.metrics.patterns_received + 1}

    # Process pattern if relevant
    process_received_pattern(pattern)

    {:noreply, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_info({:mycelial_pattern, pattern}, state) do
    # Handle patterns from other domains
    handle_cast({:pattern_received, pattern}, state)
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  defp broadcast_pattern(pattern) do
    Logger.debug("[Mycelial.Bridge] Broadcasting pattern: #{pattern.type}")

    # Broadcast via Phoenix.PubSub if available
    case try_pubsub_broadcast(pattern) do
      :ok ->
        # Also update local metrics
        GenServer.cast(__MODULE__, {:pattern_sent, pattern.type})
        :ok

      {:error, reason} ->
        Logger.warning("[Mycelial.Bridge] Failed to broadcast: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp try_pubsub_broadcast(pattern) do
    # Try to broadcast via Phoenix.PubSub
    pubsub = Application.get_env(:prismatic_visitor_intelligence, :pubsub, Prismatic.PubSub)

    if Code.ensure_loaded?(Phoenix.PubSub) do
      Phoenix.PubSub.broadcast(pubsub, @pubsub_topic, {:mycelial_pattern, pattern})
    else
      # Fallback: log the pattern
      Logger.debug("[Mycelial.Bridge] Pattern (no PubSub): #{inspect(pattern)}")
      :ok
    end
  rescue
    _ -> :ok
  end

  defp subscribe_to_mycelial_network do
    # Subscribe to Phoenix.PubSub topics
    pubsub = Application.get_env(:prismatic_visitor_intelligence, :pubsub, Prismatic.PubSub)

    if Code.ensure_loaded?(Phoenix.PubSub) do
      topics = [
        @pubsub_topic,
        "mycelial:osint",
        "mycelial:company_intel",
        "mycelial:enrichment"
      ]

      Enum.each(topics, fn topic ->
        Phoenix.PubSub.subscribe(pubsub, topic)
      end)

      Logger.info("[Mycelial.Bridge] Subscribed to mycelial topics")
    end
  rescue
    _ ->
      Logger.debug("[Mycelial.Bridge] PubSub not available, skipping subscription")
  end

  defp matches_criteria?(pattern, criteria) do
    Enum.all?(criteria, fn {key, value} ->
      case Map.get(pattern, key) do
        nil -> false
        pattern_value when is_number(pattern_value) and is_number(value) ->
          pattern_value >= value
        pattern_value ->
          pattern_value == value
      end
    end)
  end

  defp process_received_pattern(%{namespace: :osint, type: :company_enrichment} = pattern) do
    # Enrich local company profiles with OSINT data
    Logger.debug("[Mycelial.Bridge] Received OSINT company enrichment: #{inspect(pattern)}")
  end

  defp process_received_pattern(%{namespace: :investigations, type: :entity_identified} = pattern) do
    # Correlate with visitor intelligence
    Logger.debug("[Mycelial.Bridge] Received investigation entity: #{inspect(pattern)}")
  end

  defp process_received_pattern(_pattern), do: :ok
end
