defmodule PrismaticBifurcation.BlackboardAdapter do
  @moduledoc """
  Blackboard integration adapter for the Prismatic Platform.

  Provides seamless integration with the Prismatic Blackboard system,
  enabling bifurcation detection events to be published and consumed
  across the platform ecosystem.

  ## Integration Features

  - **Event Publishing**: Publish detection results to blackboard
  - **Data Ingestion**: Read system states from blackboard
  - **Audit Trail**: Full audit trail of all bifurcation events
  - **Cross-Domain Communication**: Interface with other platform components

  ## Usage

      # Publish a detection event
      :ok = PrismaticBifurcation.BlackboardAdapter.publish_detection(detection_result)

      # Subscribe to system state changes
      :ok = PrismaticBifurcation.BlackboardAdapter.subscribe_to_states()

  """

  use GenServer

  alias PrismaticBifurcation.Detection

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
    audit_trail: [map()],
    configuration: map()
  }

  # Configuration
  @blackboard_topics [
    "system_states",
    "bifurcation_detections",
    "early_warnings",
    "system_alerts"
  ]

  @severity_mapping %{
    :none => :info,
    :saddle_node => :warning,
    :hopf => :warning,
    :pitchfork => :warning,
    :crisis => :critical,
    :period_doubling => :warning,
    :unknown => :info
  }

  # Public API

  @doc """
  Start the blackboard adapter.

  ## Options

  - `:auto_subscribe` - Automatically subscribe to relevant topics (default: true)
  - `:buffer_size` - Event buffer size (default: 1000)
  - `:audit_retention` - Audit trail retention hours (default: 24)

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

iex> PrismaticBifurcation.BlackboardAdapter.start_link(arg_1)
    result

iex> PrismaticBifurcation.BlackboardAdapter.start_link(arg_2)
    result

iex> PrismaticBifurcation.BlackboardAdapter.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Publish a bifurcation detection result to the blackboard.

  Transforms the detection result into a blackboard-compatible event
  and publishes it to relevant topics.

  ## Examples

      detection_result = %{
        bifurcation_type: :hopf,
        confidence: 0.85,
        evidence: %{...}
      }

      :ok = PrismaticBifurcation.BlackboardAdapter.publish_detection(detection_result)

  """
  @spec publish_detection(Detection.result()) :: :ok | {:error, term()}
  @doc """
  Publishes detection given detection result.

iex> PrismaticBifurcation.BlackboardAdapter.publish_detection(arg_1)
    result

iex> PrismaticBifurcation.BlackboardAdapter.publish_detection(arg_2)
    result

iex> PrismaticBifurcation.BlackboardAdapter.publish_detection(arg_3)
    result
  """
  def publish_detection(detection_result) do
    if blackboard_available?() do
      GenServer.call(__MODULE__, {:publish_detection, detection_result})
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Publish a weak signal warning to the blackboard.

  ## Examples

      weak_signal = %{
        signal_type: :critical_slowing_down,
        strength: 0.7,
        confidence: 0.6
      }

      :ok = PrismaticBifurcation.BlackboardAdapter.publish_weak_signal(weak_signal)

  """
  @spec publish_weak_signal(Detection.weak_signal()) :: :ok | {:error, term()}
  @doc """
  Publishes weak signal given weak signal.

iex> PrismaticBifurcation.BlackboardAdapter.publish_weak_signal(arg_1)
    result

iex> PrismaticBifurcation.BlackboardAdapter.publish_weak_signal(arg_2)
    result

iex> PrismaticBifurcation.BlackboardAdapter.publish_weak_signal(arg_3)
    result
  """
  def publish_weak_signal(weak_signal) do
    if blackboard_available?() do
      GenServer.call(__MODULE__, {:publish_weak_signal, weak_signal})
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Read system states from the blackboard.

  Retrieves current system states that can be used for bifurcation analysis.

  ## Options

  - `:time_window` - Time window for state retrieval (seconds, default: 300)
  - `:filter` - Filter criteria for state selection
  - `:format` - Output format (default: :bifurcation_state)

  ## Examples

      {:ok, states} = PrismaticBifurcation.BlackboardAdapter.read_system_states(
        time_window: 600,
        filter: %{domain: "financial_markets"}
      )

  """
  @spec read_system_states(keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Reads system states.

iex> PrismaticBifurcation.BlackboardAdapter.read_system_states(arg_1)
    result

iex> PrismaticBifurcation.BlackboardAdapter.read_system_states(arg_2)
    result

iex> PrismaticBifurcation.BlackboardAdapter.read_system_states(arg_3)
    result
  """
  def read_system_states(opts \\ []) do
    if blackboard_available?() do
      GenServer.call(__MODULE__, {:read_system_states, opts})
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Subscribe to system state changes.

  Sets up subscriptions to receive real-time system state updates
  that can trigger bifurcation analysis.

  ## Examples

      :ok = PrismaticBifurcation.BlackboardAdapter.subscribe_to_states()

  """
  @spec subscribe_to_states() :: :ok | {:error, term()}
  def subscribe_to_states do
    if blackboard_available?() do
      GenServer.call(__MODULE__, :subscribe_to_states)
    else
      {:error, :blackboard_not_available}
    end
  end

  @doc """
  Get audit trail of bifurcation events.

  ## Options

  - `:time_window` - Time window in hours (default: 24)
  - `:event_types` - Filter by event types
  - `:severity` - Filter by severity level

  ## Examples

      {:ok, trail} = PrismaticBifurcation.BlackboardAdapter.audit_trail(
        time_window: 48,
        event_types: [:detection, :weak_signal]
      )

  """
  @spec audit_trail(keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes audit trail.

iex> PrismaticBifurcation.BlackboardAdapter.audit_trail(arg_1)
    result

iex> PrismaticBifurcation.BlackboardAdapter.audit_trail(arg_2)
    result

iex> PrismaticBifurcation.BlackboardAdapter.audit_trail(arg_3)
    result
  """
  def audit_trail(opts \\ []) do
    GenServer.call(__MODULE__, {:audit_trail, opts})
  end

  @doc """
  Check if blackboard integration is available.

  ## Examples

      if PrismaticBifurcation.BlackboardAdapter.blackboard_available?() do
        # Use blackboard features
      else
        # Fallback to local operation
      end

  """
  @spec blackboard_available?() :: boolean()
  def blackboard_available? do
    Code.ensure_loaded?(PrismaticBlackboard) and
      Process.whereis(PrismaticBlackboard.Server) != nil
  end

  # GenServer implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticBifurcation.BlackboardAdapter.init([])
    result

iex> PrismaticBifurcation.BlackboardAdapter.init([])
    result

iex> PrismaticBifurcation.BlackboardAdapter.init([])
    result
  """
  def init(opts) do
    state = %{
      blackboard_available: blackboard_available?(),
      subscriptions: [],
      event_buffer: [],
      audit_trail: [],
      configuration: build_configuration(opts)
    }

    # Auto-subscribe if enabled
    if state.configuration.auto_subscribe and state.blackboard_available do
      schedule_auto_subscribe()
    end

    # Schedule periodic cleanup
    schedule_cleanup()

    {:ok, state}
  end

  @impl true
  def handle_call({:publish_detection, detection_result}, _from, state) do
    try do
      event = build_detection_event(detection_result)

      case publish_to_blackboard(event) do
        :ok ->
          new_state = add_to_audit_trail(state, event)
          {:reply, :ok, new_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    rescue
      error -> {:reply, {:error, {:event_build_failed, error}}, state}
    end
  end

  @impl true
  def handle_call({:publish_weak_signal, weak_signal}, _from, state) do
    try do
      event = build_weak_signal_event(weak_signal)

      case publish_to_blackboard(event) do
        :ok ->
          new_state = add_to_audit_trail(state, event)
          {:reply, :ok, new_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    rescue
      error -> {:reply, {:error, {:weak_signal_publish_failed, error}}, state}
    end
  end

  @impl true
  def handle_call({:read_system_states, opts}, _from, state) do
    case read_states_from_blackboard(opts) do
      {:ok, states} ->
        formatted_states = format_states_for_bifurcation(states, opts)
        {:reply, {:ok, formatted_states}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

iex> PrismaticBifurcation.BlackboardAdapter.handle_call(arg_1, arg_1, %{})
    result

iex> PrismaticBifurcation.BlackboardAdapter.handle_call(arg_2, arg_2, %{})
    result

iex> PrismaticBifurcation.BlackboardAdapter.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:subscribe_to_states, _from, state) do
    case setup_subscriptions() do
      {:ok, subscriptions} ->
        new_state = %{state | subscriptions: subscriptions}
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:audit_trail, opts}, _from, state) do
    filtered_trail = filter_audit_trail(state.audit_trail, opts)
    {:reply, {:ok, filtered_trail}, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticBifurcation.BlackboardAdapter.handle_info(:value, %{})
    result

iex> PrismaticBifurcation.BlackboardAdapter.handle_info(:value, %{})
    result

iex> PrismaticBifurcation.BlackboardAdapter.handle_info(:value, %{})
    result
  """
  def handle_info(:auto_subscribe, state) do
    if state.blackboard_available do
      case setup_subscriptions() do
        {:ok, subscriptions} ->
          new_state = %{state | subscriptions: subscriptions}
          {:noreply, new_state}

        {:error, _reason} ->
          # Retry later
          schedule_auto_subscribe()
          {:noreply, state}
      end
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:cleanup, state) do
    new_state = state
                |> cleanup_event_buffer()
                |> cleanup_audit_trail()

    schedule_cleanup()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:blackboard_event, topic, event_data}, state) do
    # Handle incoming blackboard events
    case topic do
      "system_states" ->
        handle_system_state_event(event_data)
        {:noreply, state}

      "system_alerts" ->
        handle_system_alert_event(event_data)
        {:noreply, state}

      _ ->
        {:noreply, state}
    end
  end

  # Private helper functions

  @spec build_configuration(keyword()) :: map()
  defp build_configuration(opts) do
    %{
      auto_subscribe: Keyword.get(opts, :auto_subscribe, true),
      buffer_size: Keyword.get(opts, :buffer_size, 1000),
      audit_retention_hours: Keyword.get(opts, :audit_retention, 24),
      cleanup_interval: Keyword.get(opts, :cleanup_interval, 300_000)  # 5 minutes
    }
  end

  @spec schedule_auto_subscribe() :: reference()
  defp schedule_auto_subscribe do
    Process.send_after(self(), :auto_subscribe, 1000)
  end

  @spec schedule_cleanup() :: reference()
  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, 300_000)  # 5 minutes
  end

  @spec build_detection_event(Detection.result()) :: blackboard_event()
  defp build_detection_event(detection_result) do
    severity = Map.get(@severity_mapping, detection_result.bifurcation_type, :info)

    %{
      event_type: :bifurcation_detection,
      source: "prismatic_bifurcation",
      timestamp: detection_result.analysis_timestamp || DateTime.utc_now(),
      data: %{
        bifurcation_type: detection_result.bifurcation_type,
        confidence: detection_result.confidence,
        critical_parameter: detection_result.critical_parameter,
        evidence: detection_result.evidence,
        weak_signals: detection_result.weak_signals
      },
      correlation_id: generate_correlation_id(),
      severity: severity,
      metadata: %{
        detector_info: detection_result.detector_info,
        analysis_duration_ms: compute_analysis_duration(detection_result),
        platform_version: get_platform_version()
      }
    }
  end

  @spec build_weak_signal_event(Detection.weak_signal()) :: blackboard_event()
  defp build_weak_signal_event(weak_signal) do
    %{
      event_type: :weak_signal_warning,
      source: "prismatic_bifurcation",
      timestamp: DateTime.utc_now(),
      data: %{
        signal_type: weak_signal.signal_type,
        strength: weak_signal.strength,
        temporal_pattern: weak_signal.temporal_pattern,
        confidence: weak_signal.confidence,
        description: weak_signal.description
      },
      correlation_id: generate_correlation_id(),
      severity: determine_weak_signal_severity(weak_signal),
      metadata: %{
        early_warning: true,
        platform_version: get_platform_version()
      }
    }
  end

  @spec publish_to_blackboard(blackboard_event()) :: :ok | {:error, term()}
  defp publish_to_blackboard(event) do
    if Code.ensure_loaded?(PrismaticBlackboard) and function_exported?(PrismaticBlackboard, :publish, 2) do
      try do
        topic = determine_topic(event)
        apply(PrismaticBlackboard, :publish, [topic, event])
      rescue
        error -> {:error, {:blackboard_publish_failed, error}}
      end
    else
      # Blackboard not available, log and continue
      :ok
    end
  end

  @spec determine_topic(blackboard_event()) :: String.t()
  defp determine_topic(%{event_type: :bifurcation_detection}), do: "bifurcation_detections"
  defp determine_topic(%{event_type: :weak_signal_warning}), do: "early_warnings"
  defp determine_topic(%{severity: :critical}), do: "system_alerts"
  defp determine_topic(_), do: "system_states"

  @spec add_to_audit_trail(state(), blackboard_event()) :: state()
  defp add_to_audit_trail(state, event) do
    audit_entry = %{
      timestamp: DateTime.utc_now(),
      event: event,
      action: :published,
      result: :success
    }

    new_trail = [audit_entry | state.audit_trail]
                |> Enum.take(state.configuration.buffer_size)

    %{state | audit_trail: new_trail}
  end

  @spec read_states_from_blackboard(keyword()) :: {:ok, [map()]} | {:error, term()}
  defp read_states_from_blackboard(opts) do
    if Code.ensure_loaded?(PrismaticBlackboard) do
      try do
        time_window = Keyword.get(opts, :time_window, 300)
        filter = Keyword.get(opts, :filter, %{})

        case PrismaticBlackboard.query("system_states", time_window, filter) do
          {:ok, states} -> {:ok, states}
          {:error, reason} -> {:error, reason}
        end
      rescue
        error -> {:error, {:blackboard_read_failed, error}}
      end
    else
      {:error, :blackboard_not_loaded}
    end
  end

  @spec format_states_for_bifurcation([map()], keyword()) :: [map()]
  defp format_states_for_bifurcation(states, opts) do
    format = Keyword.get(opts, :format, :bifurcation_state)

    case format do
      :bifurcation_state ->
        Enum.map(states, &convert_to_bifurcation_state/1)

      :raw ->
        states

      _ ->
        states
    end
  end

  @spec convert_to_bifurcation_state(map()) :: map()
  defp convert_to_bifurcation_state(blackboard_state) do
    %{
      variables: extract_variables(blackboard_state),
      parameters: extract_parameters(blackboard_state),
      timestamp: Map.get(blackboard_state, :timestamp, DateTime.utc_now()),
      metadata: Map.get(blackboard_state, :metadata, %{})
    }
  end

  @spec extract_variables(map()) :: map()
  defp extract_variables(state) do
    # Extract numeric variables that represent system state
    state
    |> Map.get(:data, %{})
    |> Enum.filter(fn {_key, value} -> is_number(value) end)
    |> Enum.into(%{})
  end

  @spec extract_parameters(map()) :: map()
  defp extract_parameters(state) do
    # Extract control parameters
    Map.get(state, :parameters, %{})
  end

  @spec setup_subscriptions() :: {:ok, [atom()]} | {:error, term()}
  defp setup_subscriptions do
    if Code.ensure_loaded?(PrismaticBlackboard) and function_exported?(PrismaticBlackboard, :subscribe, 2) do
      try do
        subscriptions = Enum.map(@blackboard_topics, fn topic ->
          :ok = apply(PrismaticBlackboard, :subscribe, [topic, self()])
          String.to_atom(topic)
        end)

        {:ok, subscriptions}
      rescue
        error -> {:error, {:subscription_failed, error}}
      end
    else
      # Blackboard not available
      {:ok, []}
    end
  end

  @spec filter_audit_trail([map()], keyword()) :: [map()]
  defp filter_audit_trail(trail, opts) do
    time_window_hours = Keyword.get(opts, :time_window, 24)
    event_types = Keyword.get(opts, :event_types, :all)
    severity_filter = Keyword.get(opts, :severity, :all)

    cutoff_time = DateTime.add(DateTime.utc_now(), -time_window_hours * 3600, :second)

    trail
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

  @spec cleanup_event_buffer(state()) :: state()
  defp cleanup_event_buffer(state) do
    # Remove old events from buffer
    state
  end

  @spec cleanup_audit_trail(state()) :: state()
  defp cleanup_audit_trail(state) do
    retention_hours = state.configuration.audit_retention_hours
    cutoff_time = DateTime.add(DateTime.utc_now(), -retention_hours * 3600, :second)

    cleaned_trail = Enum.filter(state.audit_trail, fn entry ->
      DateTime.compare(entry.timestamp, cutoff_time) != :lt
    end)

    %{state | audit_trail: cleaned_trail}
  end

  @spec handle_system_state_event(map()) :: :ok
  defp handle_system_state_event(_event_data) do
    # Could trigger automatic bifurcation analysis on state changes
    :ok
  end

  @spec handle_system_alert_event(map()) :: :ok
  defp handle_system_alert_event(_event_data) do
    # Could adjust detection sensitivity based on alerts
    :ok
  end

  # Utility functions

  @spec generate_correlation_id() :: String.t()
  defp generate_correlation_id do
    "bif_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  @spec compute_analysis_duration(Detection.result()) :: non_neg_integer()
  defp compute_analysis_duration(_result) do
    # Placeholder - would track actual analysis time
    100
  end

  @spec get_platform_version() :: String.t()
  defp get_platform_version do
    case Application.spec(:prismatic_bifurcation, :vsn) do
      nil -> "development"
      version when is_list(version) -> List.to_string(version)
      version -> to_string(version)
    end
  end

  @spec determine_weak_signal_severity(Detection.weak_signal()) :: atom()
  defp determine_weak_signal_severity(weak_signal) do
    cond do
      weak_signal.strength > 0.8 -> :warning
      weak_signal.strength > 0.5 -> :info
      true -> :debug
    end
  end
end