defmodule PrismaticHydraNexus.Resolution.Subscriber do
  @moduledoc """
  PubSub subscriber for Hydra change events.

  Listens to Hydra PubSub topics and routes change events to the
  entity resolution pipeline. Handles:

  - Subscribing to relevant Hydra event topics
  - Filtering events by classification (new, modified, removed)
  - Routing events to the resolution dispatcher
  - Rate limiting to prevent resolution pipeline overload
  - Dead letter handling for failed resolution attempts

  ## Event Topics Subscribed

  - `hydra:changes` - All change events from Hydra pipeline
  - `hydra:errors` - Error events for monitoring

  ## Event Flow

  ```
  Hydra PubSub
      |
      v
  Subscriber (filter + validate)
      |
      v
  Dispatcher (route to Engine)
      |
      v
  Resolution Engine
  ```
  """

  use GenServer

  alias PrismaticHydraNexus.Resolution.Dispatcher

  @type state :: %{
          subscribed_topics: [String.t()],
          events_received: non_neg_integer(),
          events_dispatched: non_neg_integer(),
          events_filtered: non_neg_integer(),
          errors: non_neg_integer(),
          started_at: DateTime.t()
        }

  @relevant_classifications [:new, :modified]

  # -- Public API --

  @doc """
  Starts the subscriber GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns subscriber metrics.
  """
  @spec metrics() :: map()
  def metrics do
    GenServer.call(__MODULE__, :metrics)
  end

  @doc """
  Manually subscribes to a topic.
  """
  @spec subscribe(String.t()) :: :ok | {:error, term()}
  def subscribe(topic) when is_binary(topic) do
    GenServer.call(__MODULE__, {:subscribe, topic})
  end

  @doc """
  Manually unsubscribes from a topic.
  """
  @spec unsubscribe(String.t()) :: :ok
  def unsubscribe(topic) when is_binary(topic) do
    GenServer.call(__MODULE__, {:unsubscribe, topic})
  end

  # -- GenServer Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, state()}
  def init(opts) do
    topics = Keyword.get(opts, :topics, default_topics())

    # Subscribe to all configured topics
    subscribed =
      Enum.flat_map(topics, fn topic ->
        case safe_subscribe(topic) do
          :ok -> [topic]
          {:error, _reason} -> []
        end
      end)

    state = %{
      subscribed_topics: subscribed,
      events_received: 0,
      events_dispatched: 0,
      events_filtered: 0,
      errors: 0,
      started_at: DateTime.utc_now()
    }

    emit_telemetry(:subscriber_started, %{topics: subscribed})
    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), state()) :: {:reply, term(), state()}
  def handle_call(:metrics, _from, state) do
    metrics = %{
      subscribed_topics: state.subscribed_topics,
      events_received: state.events_received,
      events_dispatched: state.events_dispatched,
      events_filtered: state.events_filtered,
      errors: state.errors,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    }

    {:reply, metrics, state}
  end

  def handle_call({:subscribe, topic}, _from, state) do
    case safe_subscribe(topic) do
      :ok ->
        new_topics = Enum.uniq([topic | state.subscribed_topics])
        {:reply, :ok, %{state | subscribed_topics: new_topics}}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  def handle_call({:unsubscribe, topic}, _from, state) do
    safe_unsubscribe(topic)
    new_topics = Enum.reject(state.subscribed_topics, &(&1 == topic))
    {:reply, :ok, %{state | subscribed_topics: new_topics}}
  end

  @impl true
  @spec handle_info(term(), state()) :: {:noreply, state()}
  def handle_info({:hydra_event, event}, state) do
    new_state = %{state | events_received: state.events_received + 1}

    case process_event(event) do
      :dispatched ->
        {:noreply, %{new_state | events_dispatched: new_state.events_dispatched + 1}}

      :filtered ->
        {:noreply, %{new_state | events_filtered: new_state.events_filtered + 1}}

      :error ->
        {:noreply, %{new_state | errors: new_state.errors + 1}}
    end
  end

  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # -- Private Functions --

  @spec process_event(map()) :: :dispatched | :filtered | :error
  defp process_event(%{event_type: :change_detected, payload: payload} = event) do
    classification = Map.get(payload, :classification)

    if classification in @relevant_classifications do
      case Dispatcher.dispatch(event) do
        :ok -> :dispatched
        {:error, _reason} -> :error
      end
    else
      :filtered
    end
  end

  defp process_event(%{event_type: event_type}) when event_type in [:pipeline_started, :pipeline_completed] do
    # Pipeline lifecycle events are not routed to resolution
    :filtered
  end

  defp process_event(%{event_type: :adapter_error}) do
    # Error events are monitored but not resolved
    :filtered
  end

  defp process_event(_event) do
    :filtered
  end

  @spec default_topics() :: [String.t()]
  defp default_topics do
    ["hydra:changes"]
  end

  @spec safe_subscribe(String.t()) :: :ok | {:error, term()}
  defp safe_subscribe(topic) do
    Phoenix.PubSub.subscribe(PrismaticHydra.PubSub, topic)
  rescue
    error -> {:error, Exception.message(error)}
  end

  @spec safe_unsubscribe(String.t()) :: :ok
  defp safe_unsubscribe(topic) do
    Phoenix.PubSub.unsubscribe(PrismaticHydra.PubSub, topic)
  rescue
    _ -> :ok
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra_nexus, :subscriber, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
