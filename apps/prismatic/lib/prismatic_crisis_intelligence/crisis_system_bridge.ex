defmodule PrismaticCrisisIntelligence.CrisisSystemBridge do
  @max_events 500

  @moduledoc """
  Bridges the Crisis Intelligence Pipeline with the existing PrismaticCrisis system.

  ## Purpose

  The CrisisSystemBridge is a stateful GenServer that provides bidirectional integration
  between the Crisis Intelligence Pipeline and the established PrismaticCrisis crisis
  management infrastructure. It acts as a message translation and routing layer, enabling
  intelligence-driven crisis response (intelligence -> crisis) and crisis-informed
  intelligence gathering (crisis -> intelligence).

  ## Architecture

  The bridge maintains an in-memory event log (bounded to `#{@max_events}` entries) that
  records every cross-system event with direction, type, payload, and timestamp. Events
  flow through Phoenix.PubSub on two dedicated topics:

    * `"crisis:intelligence"` -- intelligence events forwarded to the crisis system
    * `"intelligence:crisis"` -- crisis events received by the intelligence pipeline

  Each event is assigned a monotonically increasing event ID of the form `"evt-N"`,
  returned to the caller for correlation and audit trail purposes.

  ## Design Rationale

  Rather than coupling the two subsystems directly, the bridge pattern decouples them
  through PubSub broadcasting. This allows either system to evolve independently while
  maintaining a clean integration boundary. The bounded event log provides operational
  visibility without unbounded memory growth.

  ## Usage Examples

      # Forward an intelligence alert to the crisis system
      {:ok, event_id} = CrisisSystemBridge.forward_to_crisis(:threat_detected, %{
        threat_level: :high,
        source: "osint-pipeline",
        indicators: ["ip-blocklist-match", "anomalous-traffic"]
      })

      # Receive a crisis escalation into the intelligence pipeline
      {:ok, event_id} = CrisisSystemBridge.receive_from_crisis(:escalation, %{
        crisis_id: "crisis-42",
        severity: :critical,
        requires_intel: ["network-forensics", "threat-actor-profiling"]
      })

      # Check bridge operational status
      {:ok, status} = CrisisSystemBridge.get_status()
      # => %{total_events: 15, to_crisis: 10, from_crisis: 5, recent_events: [...], uptime_seconds: 3600}

  ## Configuration

  The bridge accepts the following options via `start_link/1`:

    * `:name` -- The registered name for the GenServer process. Defaults to `__MODULE__`.

  ## Telemetry Events

  The bridge emits the following telemetry events:

    * `[:prismatic, :crisis_intelligence, :crisis_system_bridge, :started]` -- emitted
      once when the bridge process initializes, with `%{system_time: integer()}` measurements.

  ## Performance Characteristics

    * Event recording is O(1) amortized (prepend + bounded take).
    * PubSub broadcast is asynchronous and non-blocking.
    * Status queries scan the bounded event list (max #{@max_events} entries).
    * Memory usage is bounded by `@max_events` (#{@max_events} events).

  ## Error Handling

  All client API functions use synchronous `GenServer.call/2`, so callers receive
  `{:ok, event_id}` on success or will see a process exit if the bridge is down.
  PubSub broadcast failures are silently ignored (fire-and-forget semantics).

  ## Related Modules

    * `PrismaticCrisisIntelligence` -- parent pipeline module
    * `PrismaticCrisisIntelligence.AcademyIntegration` -- academy training integration
    * `PrismaticCrisis` -- established crisis management system
    * `Phoenix.PubSub` -- underlying event broadcast mechanism
  """

  use GenServer

  require Logger

  @type bridge_event :: %{
          direction: :intelligence_to_crisis | :crisis_to_intelligence,
          event_type: atom(),
          payload: map(),
          timestamp: DateTime.t()
        }

  @type state :: %{
          events: list(bridge_event()),
          event_count: non_neg_integer(),
          max_events: non_neg_integer(),
          started_at: DateTime.t()
        }

  # Client API

  @doc """
  Starts the CrisisSystemBridge GenServer and links it to the calling process.

  ## Parameters

    * `opts` -- keyword list of options:
      * `:name` -- registered process name (default: `#{inspect(__MODULE__)}`)

  ## Returns

    * `{:ok, pid}` -- on successful start
    * `{:error, {:already_started, pid}}` -- if already running under the given name
    * `{:error, term}` -- on initialization failure

  ## Examples

      # Start with default name
      {:ok, pid} = CrisisSystemBridge.start_link()

      # Start with custom name for testing
      {:ok, pid} = CrisisSystemBridge.start_link(name: :test_bridge)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Forwards an intelligence event to the crisis management system.

  Records the event in the bridge's internal log with direction
  `:intelligence_to_crisis` and broadcasts it to the `"crisis:intelligence"`
  PubSub topic as `{:intelligence_event, event_type, payload}`.

  ## Parameters

    * `server` -- the bridge GenServer reference (default: `#{inspect(__MODULE__)}`)
    * `event_type` -- atom identifying the intelligence event (e.g., `:threat_detected`,
      `:anomaly_flagged`, `:intel_update`)
    * `payload` -- map containing the event data to forward

  ## Returns

    * `{:ok, event_id}` -- where `event_id` is a string like `"evt-1"` for correlation

  ## Examples

      {:ok, "evt-1"} = CrisisSystemBridge.forward_to_crisis(:threat_detected, %{
        threat_level: :high,
        source: "osint-pipeline"
      })
  """
  @spec forward_to_crisis(GenServer.server(), atom(), map()) :: {:ok, String.t()}
  def forward_to_crisis(server \\ __MODULE__, event_type, payload) do
    GenServer.call(server, {:forward_to_crisis, event_type, payload}, 15_000)
  end

  @doc """
  Receives a crisis event into the intelligence pipeline.

  Records the event in the bridge's internal log with direction
  `:crisis_to_intelligence` and broadcasts it to the `"intelligence:crisis"`
  PubSub topic as `{:crisis_event, event_type, payload}`.

  ## Parameters

    * `server` -- the bridge GenServer reference (default: `#{inspect(__MODULE__)}`)
    * `event_type` -- atom identifying the crisis event (e.g., `:escalation`,
      `:resolution`, `:status_change`)
    * `payload` -- map containing the crisis event data

  ## Returns

    * `{:ok, event_id}` -- where `event_id` is a string like `"evt-1"` for correlation

  ## Examples

      {:ok, "evt-1"} = CrisisSystemBridge.receive_from_crisis(:escalation, %{
        crisis_id: "crisis-42",
        severity: :critical
      })
  """
  @spec receive_from_crisis(GenServer.server(), atom(), map()) :: {:ok, String.t()}
  def receive_from_crisis(server \\ __MODULE__, event_type, payload) do
    GenServer.call(server, {:receive_from_crisis, event_type, payload}, 15_000)
  end

  @doc """
  Returns the current operational status of the bridge.

  Provides aggregate statistics about event flow through the bridge, including
  directional counts, recent events, and process uptime.

  ## Parameters

    * `server` -- the bridge GenServer reference (default: `#{inspect(__MODULE__)}`)

  ## Returns

    * `{:ok, status}` -- where `status` is a map containing:
      * `:total_events` -- total number of events processed since start
      * `:to_crisis` -- count of intelligence-to-crisis events in the buffer
      * `:from_crisis` -- count of crisis-to-intelligence events in the buffer
      * `:recent_events` -- the 5 most recent bridge events
      * `:uptime_seconds` -- seconds since the bridge started

  ## Examples

      {:ok, status} = CrisisSystemBridge.get_status()
      status.total_events
      # => 42
      status.uptime_seconds
      # => 3600
  """
  @spec get_status(GenServer.server()) :: {:ok, map()}
  def get_status(server \\ __MODULE__) do
    GenServer.call(server, :get_status, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("CrisisSystemBridge started")

    :telemetry.execute(
      [:prismatic, :crisis_intelligence, :crisis_system_bridge, :started],
      %{system_time: System.system_time()},
      %{}
    )

    state = %{
      events: [],
      event_count: 0,
      max_events: @max_events,
      started_at: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:forward_to_crisis, event_type, payload}, _from, state) do
    event = %{
      direction: :intelligence_to_crisis,
      event_type: event_type,
      payload: payload,
      timestamp: DateTime.utc_now()
    }

    new_state = record_event(state, event)

    # Broadcast to crisis system via PubSub
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "crisis:intelligence",
      {:intelligence_event, event_type, payload}
    )

    {:reply, {:ok, "evt-#{state.event_count + 1}"}, new_state}
  end

  def handle_call({:receive_from_crisis, event_type, payload}, _from, state) do
    event = %{
      direction: :crisis_to_intelligence,
      event_type: event_type,
      payload: payload,
      timestamp: DateTime.utc_now()
    }

    new_state = record_event(state, event)

    # Broadcast to intelligence pipeline
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "intelligence:crisis",
      {:crisis_event, event_type, payload}
    )

    {:reply, {:ok, "evt-#{state.event_count + 1}"}, new_state}
  end

  def handle_call(:get_status, _from, state) do
    to_crisis = Enum.count(state.events, fn e -> e.direction == :intelligence_to_crisis end)
    from_crisis = Enum.count(state.events, fn e -> e.direction == :crisis_to_intelligence end)

    status = %{
      total_events: state.event_count,
      to_crisis: to_crisis,
      from_crisis: from_crisis,
      recent_events: Enum.take(state.events, 5),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("CrisisSystemBridge received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp record_event(state, event) do
    new_events = Enum.take([event | state.events], state.max_events)

    %{state | events: new_events, event_count: state.event_count + 1}
  end
end
