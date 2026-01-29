defmodule PrismaticDeduction.BlackboardAdapter do
  @moduledoc """
  Blackboard integration adapter for Prismatic Deduction.

  Provides seamless integration with the Prismatic Blackboard system,
  enabling deduction findings to be published and consumed across
  the platform ecosystem for cross-agent reasoning sharing.

  ## Features

  - **Findings Publication**: Publish deduction findings to blackboard
  - **Cross-Agent Sharing**: Enable reasoning sharing between agents
  - **Audit Trail**: Full audit trail of deduction events
  - **Real-time Updates**: Subscribe to deduction result changes

  ## Blackboard Topics

  - `deduction_findings` - Published findings
  - `deduction_contradictions` - Contradiction alerts
  - `deduction_gaps` - Missing knowledge gaps
  - `deduction_graphs` - Graph state updates

  ## Usage

      # Start the adapter
      {:ok, _} = BlackboardAdapter.start_link()

      # Publish findings
      :ok = BlackboardAdapter.publish_findings(findings)

      # Subscribe to contradiction alerts
      :ok = BlackboardAdapter.subscribe_to_contradictions()

      # Get findings history
      {:ok, history} = BlackboardAdapter.get_history(time_window: 3600)

  """

  use GenServer

  require Logger

  alias PrismaticDeduction.{Findings, Graph}

  @typedoc "Blackboard event structure"
  @type blackboard_event :: %{
          event_type: atom(),
          source: String.t(),
          timestamp: DateTime.t(),
          data: map(),
          correlation_id: String.t(),
          severity: atom(),
          metadata: map()
        }

  @typedoc "Adapter state"
  @type state :: %{
          blackboard_available: boolean(),
          subscriptions: [atom()],
          event_buffer: [blackboard_event()],
          history: [map()],
          configuration: map()
        }

  # Configuration
  # Bounded topics as atoms to avoid String.to_atom at runtime
  @blackboard_topics [
    :deduction_findings,
    :deduction_contradictions,
    :deduction_gaps,
    :deduction_graphs
  ]
  # String versions for subscription
  @blackboard_topics_strings [
    "deduction_findings",
    "deduction_contradictions",
    "deduction_gaps",
    "deduction_graphs"
  ]

  # Pre-computed topic atoms for safe conversion
  @topic_atoms %{
    "deduction_findings" => :deduction_findings,
    "deduction_contradictions" => :deduction_contradictions,
    "deduction_gaps" => :deduction_gaps,
    "deduction_graphs" => :deduction_graphs
  }

  @severity_mapping %{
    implication_contradiction: :warning,
    direct_contradiction: :critical,
    missing_requirement: :info,
    implied_missing: :info
  }

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Starts the blackboard adapter.

  ## Options

  - `:auto_subscribe` - Automatically subscribe to relevant topics (default: true)
  - `:buffer_size` - Event buffer size (default: 1000)
  - `:history_retention` - History retention in seconds (default: 3600)

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Publishes deduction findings to the blackboard.

  Transforms findings into blackboard-compatible events and publishes
  them to relevant topics for cross-agent consumption.

  ## Parameters

  - `findings` - Findings to publish
  - `opts` - Publishing options

  ## Options

  - `:graph_id` - Associated graph ID
  - `:session_id` - Session identifier
  - `:include_graphs` - Include graph state (default: false)

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, findings} = PrismaticDeduction.run(graph)
      :ok = BlackboardAdapter.publish_findings(findings)

  """
  @spec publish_findings(Findings.t(), keyword()) :: :ok | {:error, term()}
  def publish_findings(%Findings{} = findings, opts \\ []) do
    if blackboard_available?() do
      GenServer.call(__MODULE__, {:publish_findings, findings, opts})
    else
      Logger.debug("[BlackboardAdapter] Blackboard not available, buffering findings")
      GenServer.call(__MODULE__, {:buffer_findings, findings, opts})
    end
  end

  @doc """
  Publishes a contradiction alert to the blackboard.

  Used for real-time alerting when critical contradictions are detected.

  ## Parameters

  - `contradiction` - Contradiction data
  - `opts` - Publishing options

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure

  """
  @spec publish_contradiction(map(), keyword()) :: :ok | {:error, term()}
  def publish_contradiction(contradiction, opts \\ []) do
    if blackboard_available?() do
      GenServer.call(__MODULE__, {:publish_contradiction, contradiction, opts})
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Publishes a graph state update to the blackboard.

  Enables other agents to track graph evolution and changes.

  ## Parameters

  - `graph_id` - Graph identifier
  - `graph` - Current graph state
  - `opts` - Publishing options

  ## Returns

  - `:ok` on success

  """
  @spec publish_graph_state(String.t(), Graph.t(), keyword()) :: :ok | {:error, term()}
  def publish_graph_state(graph_id, %Graph{} = graph, opts \\ []) do
    if blackboard_available?() do
      GenServer.call(__MODULE__, {:publish_graph_state, graph_id, graph, opts})
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Subscribes to contradiction alerts.

  Sets up subscription to receive real-time contradiction notifications.

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure

  """
  @spec subscribe_to_contradictions() :: :ok | {:error, term()}
  def subscribe_to_contradictions do
    if blackboard_available?() do
      GenServer.call(__MODULE__, :subscribe_to_contradictions)
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Subscribes to all deduction topics.

  Sets up subscriptions for comprehensive deduction event monitoring.

  ## Returns

  - `:ok` on success

  """
  @spec subscribe_to_all() :: :ok | {:error, term()}
  def subscribe_to_all do
    if blackboard_available?() do
      GenServer.call(__MODULE__, :subscribe_to_all)
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Gets the deduction event history.

  ## Options

  - `:time_window` - Time window in seconds (default: 3600)
  - `:event_types` - Filter by event types
  - `:severity` - Filter by severity

  ## Returns

  - `{:ok, history}` list of historical events
  - `{:error, reason}` on failure

  """
  @spec get_history(keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_history, opts})
  end

  @doc """
  Reads findings from the blackboard.

  Retrieves published findings from other agents or previous sessions.

  ## Options

  - `:time_window` - Time window in seconds (default: 300)
  - `:filter` - Filter criteria

  ## Returns

  - `{:ok, findings_list}` list of findings
  - `{:error, reason}` on failure

  """
  @spec read_findings(keyword()) :: {:ok, [map()]} | {:error, term()}
  def read_findings(opts \\ []) do
    if blackboard_available?() do
      GenServer.call(__MODULE__, {:read_findings, opts})
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Checks if blackboard integration is available.

  ## Returns

  - `true` if blackboard is available
  - `false` otherwise

  """
  @spec blackboard_available?() :: boolean()
  def blackboard_available? do
    Code.ensure_loaded?(PrismaticBlackboard) and
      Process.whereis(PrismaticBlackboard.Server) != nil
  end

  # ===========================================================================
  # GenServer Implementation
  # ===========================================================================

  @impl true
  @spec init(keyword()) :: {:ok, state()}
  def init(opts) do
    state = %{
      blackboard_available: blackboard_available?(),
      subscriptions: [],
      event_buffer: [],
      history: [],
      configuration: build_configuration(opts)
    }

    # Auto-subscribe if enabled
    if state.configuration.auto_subscribe and state.blackboard_available do
      schedule_auto_subscribe()
    end

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("[BlackboardAdapter] Initialized, blackboard_available=#{state.blackboard_available}")

    {:ok, state}
  end

  @impl true
  def handle_call({:publish_findings, findings, opts}, _from, state) do
    try do
      events = build_findings_events(findings, opts)

      results =
        Enum.map(events, fn event ->
          publish_to_blackboard(event)
        end)

      if Enum.all?(results, &(&1 == :ok)) do
        new_state = add_to_history(state, events)
        {:reply, :ok, new_state}
      else
        {:reply, {:error, :partial_publish_failure}, state}
      end
    rescue
      error ->
        Logger.error("[BlackboardAdapter] Failed to publish findings: #{inspect(error)}")
        {:reply, {:error, {:publish_failed, error}}, state}
    end
  end

  @impl true
  def handle_call({:buffer_findings, findings, opts}, _from, state) do
    events = build_findings_events(findings, opts)

    new_buffer =
      (state.event_buffer ++ events)
      |> Enum.take(-state.configuration.buffer_size)

    new_state = %{state | event_buffer: new_buffer}

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:publish_contradiction, contradiction, opts}, _from, state) do
    event = build_contradiction_event(contradiction, opts)

    case publish_to_blackboard(event) do
      :ok ->
        new_state = add_to_history(state, [event])
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:publish_graph_state, graph_id, graph, opts}, _from, state) do
    event = build_graph_state_event(graph_id, graph, opts)

    case publish_to_blackboard(event) do
      :ok ->
        new_state = add_to_history(state, [event])
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:subscribe_to_contradictions, _from, state) do
    case setup_subscription("deduction_contradictions") do
      :ok ->
        new_state = %{state | subscriptions: [:deduction_contradictions | state.subscriptions]}
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:subscribe_to_all, _from, state) do
    case setup_all_subscriptions() do
      {:ok, subscriptions} ->
        new_state = %{state | subscriptions: subscriptions}
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_history, opts}, _from, state) do
    filtered_history = filter_history(state.history, opts)
    {:reply, {:ok, filtered_history}, state}
  end

  @impl true
  def handle_call({:read_findings, opts}, _from, state) do
    case read_from_blackboard(opts) do
      {:ok, findings} ->
        {:reply, {:ok, findings}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info(:auto_subscribe, state) do
    if state.blackboard_available do
      case setup_all_subscriptions() do
        {:ok, subscriptions} ->
          {:noreply, %{state | subscriptions: subscriptions}}

        {:error, _} ->
          schedule_auto_subscribe()
          {:noreply, state}
      end
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:cleanup, state) do
    new_state = cleanup_history(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:flush_buffer, state) do
    if state.blackboard_available and length(state.event_buffer) > 0 do
      Enum.each(state.event_buffer, &publish_to_blackboard/1)
      {:noreply, %{state | event_buffer: []}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info({:blackboard_event, topic, event_data}, state) do
    Logger.debug("[BlackboardAdapter] Received blackboard event on #{topic}")
    handle_blackboard_event(topic, event_data)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===========================================================================
  # Private: Event Building
  # ===========================================================================

  @spec build_configuration(keyword()) :: map()
  defp build_configuration(opts) do
    %{
      auto_subscribe: Keyword.get(opts, :auto_subscribe, true),
      buffer_size: Keyword.get(opts, :buffer_size, 1000),
      history_retention: Keyword.get(opts, :history_retention, 3600),
      cleanup_interval: Keyword.get(opts, :cleanup_interval, 300_000)
    }
  end

  @spec build_findings_events(Findings.t(), keyword()) :: [blackboard_event()]
  defp build_findings_events(%Findings{} = findings, opts) do
    session_id = Keyword.get(opts, :session_id, generate_session_id())
    graph_id = Keyword.get(opts, :graph_id, nil)
    timestamp = DateTime.utc_now()

    # Main findings event
    main_event = %{
      event_type: :deduction_findings,
      source: "prismatic_deduction",
      timestamp: timestamp,
      data: %{
        total_contradictions: length(findings.contradictions),
        total_missing: length(findings.missing_requirements) + length(findings.implied_missing),
        max_severity: Findings.max_severity(findings),
        findings_by_rule: Findings.group_by_rule(findings),
        session_id: session_id,
        graph_id: graph_id
      },
      correlation_id: generate_correlation_id(),
      severity: determine_overall_severity(findings),
      metadata: %{
        platform_version: get_platform_version(),
        findings_count: Findings.total_count(findings)
      }
    }

    # Individual contradiction events for high-severity items
    contradiction_events =
      findings.contradictions
      |> Enum.filter(&(&1.severity >= 0.7))
      |> Enum.map(&build_contradiction_event(&1, session_id: session_id))

    # Gap events for missing requirements
    gap_events =
      (findings.missing_requirements ++ findings.implied_missing)
      |> Enum.filter(&(&1.severity >= 0.5))
      |> Enum.map(&build_gap_event(&1, session_id: session_id))

    [main_event | contradiction_events] ++ gap_events
  end

  @spec build_contradiction_event(map(), keyword()) :: blackboard_event()
  defp build_contradiction_event(contradiction, opts) do
    session_id = Keyword.get(opts, :session_id, generate_session_id())

    severity = Map.get(@severity_mapping, contradiction.type, :warning)

    %{
      event_type: :deduction_contradiction,
      source: "prismatic_deduction",
      timestamp: DateTime.utc_now(),
      data: %{
        type: contradiction.type,
        source_id: contradiction.source_id,
        target_id: contradiction.target_id,
        conflict_id: Map.get(contradiction, :conflict_id),
        reason: contradiction.reason,
        severity_score: contradiction.severity,
        rule: contradiction.rule
      },
      correlation_id: generate_correlation_id(),
      severity: severity,
      metadata: %{
        session_id: session_id,
        evolution_hooks: contradiction.meta
      }
    }
  end

  @spec build_gap_event(map(), keyword()) :: blackboard_event()
  defp build_gap_event(gap, opts) do
    session_id = Keyword.get(opts, :session_id, generate_session_id())

    %{
      event_type: :deduction_gap,
      source: "prismatic_deduction",
      timestamp: DateTime.utc_now(),
      data: %{
        type: gap.type,
        source_id: gap.source_id,
        missing_id: gap.missing_id,
        reason: gap.reason,
        severity_score: gap.severity,
        rule: gap.rule
      },
      correlation_id: generate_correlation_id(),
      severity: :info,
      metadata: %{
        session_id: session_id,
        growth_hint: gap.meta[:mycelial_growth_hint]
      }
    }
  end

  @spec build_graph_state_event(String.t(), Graph.t(), keyword()) :: blackboard_event()
  defp build_graph_state_event(graph_id, graph, opts) do
    session_id = Keyword.get(opts, :session_id, generate_session_id())

    %{
      event_type: :deduction_graph_state,
      source: "prismatic_deduction",
      timestamp: DateTime.utc_now(),
      data: %{
        graph_id: graph_id,
        claim_count: Graph.claim_count(graph),
        relation_count: Graph.relation_count(graph),
        relations_by_type: count_relations_by_type(graph)
      },
      correlation_id: generate_correlation_id(),
      severity: :info,
      metadata: %{
        session_id: session_id
      }
    }
  end

  # ===========================================================================
  # Private: Blackboard Integration
  # ===========================================================================

  @spec publish_to_blackboard(blackboard_event()) :: :ok | {:error, term()}
  defp publish_to_blackboard(event) do
    if Code.ensure_loaded?(PrismaticBlackboard) and
         function_exported?(PrismaticBlackboard, :publish, 2) do
      try do
        topic = determine_topic(event)
        apply(PrismaticBlackboard, :publish, [topic, event])
      rescue
        error ->
          Logger.error("[BlackboardAdapter] Publish failed: #{inspect(error)}")
          {:error, {:blackboard_publish_failed, error}}
      end
    else
      :ok
    end
  end

  @spec setup_subscription(String.t()) :: :ok | {:error, term()}
  defp setup_subscription(topic) do
    if Code.ensure_loaded?(PrismaticBlackboard) and
         function_exported?(PrismaticBlackboard, :subscribe, 2) do
      try do
        apply(PrismaticBlackboard, :subscribe, [topic, self()])
      rescue
        error -> {:error, {:subscription_failed, error}}
      end
    else
      :ok
    end
  end

  @spec setup_all_subscriptions() :: {:ok, [atom()]} | {:error, term()}
  defp setup_all_subscriptions do
    if Code.ensure_loaded?(PrismaticBlackboard) and
         function_exported?(PrismaticBlackboard, :subscribe, 2) do
      try do
        subscriptions =
          Enum.zip(@blackboard_topics_strings, @blackboard_topics)
          |> Enum.map(fn {topic_string, topic_atom} ->
            :ok = apply(PrismaticBlackboard, :subscribe, [topic_string, self()])
            topic_atom
          end)

        {:ok, subscriptions}
      rescue
        error -> {:error, {:subscription_failed, error}}
      end
    else
      {:ok, []}
    end
  end

  @spec read_from_blackboard(keyword()) :: {:ok, [map()]} | {:error, term()}
  defp read_from_blackboard(opts) do
    if Code.ensure_loaded?(PrismaticBlackboard) do
      try do
        time_window = Keyword.get(opts, :time_window, 300)
        filter = Keyword.get(opts, :filter, %{})

        case apply(PrismaticBlackboard, :query, ["deduction_findings", time_window, filter]) do
          {:ok, findings} -> {:ok, findings}
          {:error, reason} -> {:error, reason}
        end
      rescue
        error -> {:error, {:blackboard_read_failed, error}}
      end
    else
      {:error, :blackboard_not_loaded}
    end
  end

  @spec determine_topic(blackboard_event()) :: String.t()
  defp determine_topic(%{event_type: :deduction_findings}), do: "deduction_findings"
  defp determine_topic(%{event_type: :deduction_contradiction}), do: "deduction_contradictions"
  defp determine_topic(%{event_type: :deduction_gap}), do: "deduction_gaps"
  defp determine_topic(%{event_type: :deduction_graph_state}), do: "deduction_graphs"
  defp determine_topic(_), do: "deduction_findings"

  @spec handle_blackboard_event(String.t(), map()) :: :ok
  defp handle_blackboard_event(topic, event_data) do
    Logger.debug("[BlackboardAdapter] Processing event from #{topic}: #{inspect(event_data)}")
    :ok
  end

  # ===========================================================================
  # Private: History Management
  # ===========================================================================

  @spec add_to_history(state(), [blackboard_event()]) :: state()
  defp add_to_history(state, events) do
    history_entries =
      Enum.map(events, fn event ->
        %{
          timestamp: DateTime.utc_now(),
          event: event,
          action: :published,
          result: :success
        }
      end)

    new_history =
      (history_entries ++ state.history)
      |> Enum.take(state.configuration.buffer_size)

    %{state | history: new_history}
  end

  @spec filter_history([map()], keyword()) :: [map()]
  defp filter_history(history, opts) do
    time_window = Keyword.get(opts, :time_window, 3600)
    event_types = Keyword.get(opts, :event_types, :all)
    severity_filter = Keyword.get(opts, :severity, :all)

    cutoff_time = DateTime.add(DateTime.utc_now(), -time_window, :second)

    history
    |> Enum.filter(fn entry ->
      DateTime.compare(entry.timestamp, cutoff_time) != :lt
    end)
    |> Enum.filter(fn entry ->
      event_types == :all or entry.event.event_type in event_types
    end)
    |> Enum.filter(fn entry ->
      severity_filter == :all or entry.event.severity == severity_filter
    end)
  end

  @spec cleanup_history(state()) :: state()
  defp cleanup_history(state) do
    retention = state.configuration.history_retention
    cutoff_time = DateTime.add(DateTime.utc_now(), -retention, :second)

    cleaned_history =
      Enum.filter(state.history, fn entry ->
        DateTime.compare(entry.timestamp, cutoff_time) != :lt
      end)

    %{state | history: cleaned_history}
  end

  # ===========================================================================
  # Private: Scheduling
  # ===========================================================================

  @spec schedule_auto_subscribe() :: reference()
  defp schedule_auto_subscribe do
    Process.send_after(self(), :auto_subscribe, 1000)
  end

  @spec schedule_cleanup() :: reference()
  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, 300_000)
  end

  # ===========================================================================
  # Private: Utility Functions
  # ===========================================================================

  @spec determine_overall_severity(Findings.t()) :: atom()
  defp determine_overall_severity(%Findings{} = findings) do
    max_severity = Findings.max_severity(findings)

    cond do
      max_severity >= 0.8 -> :critical
      max_severity >= 0.5 -> :warning
      max_severity >= 0.3 -> :info
      true -> :debug
    end
  end

  @spec count_relations_by_type(Graph.t()) :: map()
  defp count_relations_by_type(graph) do
    graph
    |> Graph.all_relations()
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, rels} -> {type, length(rels)} end)
    |> Enum.into(%{})
  end

  @spec generate_correlation_id() :: String.t()
  defp generate_correlation_id do
    "ded_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  @spec generate_session_id() :: String.t()
  defp generate_session_id do
    "ses_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  @spec get_platform_version() :: String.t()
  defp get_platform_version do
    case Application.spec(:prismatic_deduction, :vsn) do
      nil -> "development"
      version when is_list(version) -> List.to_string(version)
      version -> to_string(version)
    end
  end
end
