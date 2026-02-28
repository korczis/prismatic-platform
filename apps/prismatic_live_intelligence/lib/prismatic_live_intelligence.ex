defmodule PrismaticLiveIntelligence do
  @moduledoc """
  Real-time cross-system intelligence orchestration with live data streams,
  event-driven updates, and adaptive workflow coordination.

  Provides live intelligence capabilities including:
  - Real-time data stream processing via Broadway/GenStage
  - Cross-system event correlation and pattern detection
  - Adaptive workflow orchestration based on live events
  - Predictive threat assessment and risk scoring
  - Command center for live intelligence visualization

  ## Architecture

  Built on top of Intelligence Fusion MVP, OSINT Core, DD Pipeline, and Academy
  systems to provide real-time orchestration layer.

  ### Core Components

  - `LiveOrchestrator` - Central coordination GenServer
  - `IntelligenceStream` - GenStage producer/consumer pipeline
  - `EventCorrelator` - Cross-system pattern detection with ETS
  - `AdaptiveWorkflow` - Dynamic workflow modification
  - `ThreatAssessment` - Real-time risk scoring engine
  """

  alias PrismaticLiveIntelligence.{
    LiveOrchestrator,
    IntelligenceStream,
    EventCorrelator,
    AdaptiveWorkflow,
    ThreatAssessment
  }

  @doc """
  Start a live intelligence session with real-time coordination.

  ## Examples

      {:ok, session_id} = PrismaticLiveIntelligence.start_live_session(%{
        entity: %{type: :company, identifier: "Suspicious Corp"},
        monitoring_streams: [:osint, :dd, :security, :market],
        correlation_rules: [:sanctions_watch, :entity_relationships],
        auto_escalation: true
      })
  """
  @spec start_live_session(map()) :: {:ok, String.t()} | {:error, term()}
  def start_live_session(config) do
    LiveOrchestrator.start_session(config)
  end

  @doc """
  Get current state of live intelligence session.
  """
  @spec get_live_session(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_live_session(session_id) do
    LiveOrchestrator.get_session(session_id)
  end

  @doc """
  Subscribe to live intelligence events for a session.
  """
  @spec subscribe_to_session(String.t()) :: :ok
  def subscribe_to_session(session_id) do
    Phoenix.PubSub.subscribe(
      PrismaticWeb.PubSub,
      "live_intelligence:session:#{session_id}"
    )
  end

  @doc """
  Subscribe to global live intelligence events.
  """
  @spec subscribe_to_global_events() :: :ok
  def subscribe_to_global_events do
    Phoenix.PubSub.subscribe(
      PrismaticWeb.PubSub,
      "live_intelligence:global"
    )
  end

  @doc """
  Get real-time threat assessment for entity.
  """
  @spec assess_threat(map()) :: {:ok, map()} | {:error, term()}
  def assess_threat(entity) do
    ThreatAssessment.assess(entity)
  end

  @doc """
  Get current correlation patterns and confidence scores.
  """
  @spec get_correlations(String.t()) :: {:ok, list(map())} | {:error, term()}
  def get_correlations(session_id) do
    EventCorrelator.get_correlations(session_id)
  end

  @doc """
  Trigger adaptive workflow modification based on new events.
  """
  @spec adapt_workflow(String.t(), list(map())) :: {:ok, map()} | {:error, term()}
  def adapt_workflow(session_id, events) do
    AdaptiveWorkflow.adapt(session_id, events)
  end

  @doc """
  Get live intelligence system statistics.
  """
  @spec get_live_statistics() :: {:ok, map()}
  def get_live_statistics do
    LiveOrchestrator.get_statistics()
  end

  @doc """
  Start monitoring specific data streams for intelligence events.
  """
  @spec start_stream_monitoring(atom(), map()) :: {:ok, pid()} | {:error, term()}
  def start_stream_monitoring(stream_type, config) do
    IntelligenceStream.start_monitoring(stream_type, config)
  end

  @doc """
  Stop monitoring data stream.
  """
  @spec stop_stream_monitoring(pid()) :: :ok
  def stop_stream_monitoring(stream_pid) do
    IntelligenceStream.stop_monitoring(stream_pid)
  end

  @doc """
  Inject test event into live intelligence system for testing.
  """
  @spec inject_test_event(map()) :: :ok
  def inject_test_event(event) when is_map(event) do
    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:test_events",
      {:test_event, event, System.system_time(:millisecond)}
    )
  end

  @doc """
  Get event replay history for session.
  """
  @spec get_event_history(String.t(), keyword()) :: {:ok, list(map())} | {:error, term()}
  def get_event_history(session_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    from_timestamp = Keyword.get(opts, :from)

    EventCorrelator.get_event_history(session_id, limit, from_timestamp)
  end

  @doc """
  Perform predictive analysis based on current intelligence patterns.
  """
  @spec predict_threats(String.t()) :: {:ok, list(map())} | {:error, term()}
  def predict_threats(session_id) do
    ThreatAssessment.predict(session_id)
  end
end