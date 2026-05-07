defmodule Prismatic3NL.Telemetry do
  @moduledoc """
  Telemetry integration for the Prismatic 3NL system.

  Collects and reports metrics for:
  - NLP Engine processing times
  - Intent classification accuracy
  - Response generation performance
  - Context management operations
  - System health and resource usage

  ## Events

  ### NLP Engine Events
  - `[:prismatic_3nl, :nlp_engine, :process]` - Full NLP pipeline processing
  - `[:prismatic_3nl, :nlp_engine, :tokenize]` - Tokenization operations
  - `[:prismatic_3nl, :nlp_engine, :ner]` - Named entity recognition

  ### Intent Classifier Events
  - `[:prismatic_3nl, :intent_classifier, :classify]` - Intent classification

  ### Response Generator Events
  - `[:prismatic_3nl, :response_generator, :generate]` - Response generation

  ### Context Manager Events
  - `[:prismatic_3nl, :context_manager, :create]` - Context creation
  - `[:prismatic_3nl, :context_manager, :update]` - Context updates

  ### Application Events
  - `[:prismatic_3nl, :application, :start]` - Application startup
  """

  use GenServer

  require Logger

  @events [
    [:prismatic_3nl, :nlp_engine, :process],
    [:prismatic_3nl, :nlp_engine, :tokenize],
    [:prismatic_3nl, :nlp_engine, :ner],
    [:prismatic_3nl, :intent_classifier, :classify],
    [:prismatic_3nl, :response_generator, :generate],
    [:prismatic_3nl, :context_manager, :create],
    [:prismatic_3nl, :context_manager, :update],
    [:prismatic_3nl, :application, :start]
  ]

  # Client API

  @doc """
  Starts the Telemetry GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current metrics.
  """
  @spec metrics() :: map()
  def metrics do
    GenServer.call(__MODULE__, :metrics, 5_000)
  end

  @doc """
  Get metrics for a specific component.
  """
  @spec component_metrics(atom()) :: map()
  def component_metrics(component) do
    GenServer.call(__MODULE__, {:component_metrics, component}, 5_000)
  end

  @doc """
  Reset all metrics.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.cast(__MODULE__, :reset)
  end

  @doc """
  Execute a telemetry event with measurements.
  """
  @spec execute(list(atom()), map()) :: :ok
  def execute(event_name, measurements) when is_list(event_name) and is_map(measurements) do
    :telemetry.execute([:prismatic_3nl | event_name], measurements, %{})
  end

  @doc """
  Execute a telemetry event with measurements and metadata.
  """
  @spec execute(list(atom()), map(), map()) :: :ok
  def execute(event_name, measurements, metadata) when is_list(event_name) and is_map(measurements) and is_map(metadata) do
    :telemetry.execute([:prismatic_3nl | event_name], measurements, metadata)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Attach telemetry handlers
    attach_handlers()

    state = %{
      started_at: System.system_time(:millisecond),
      metrics: initial_metrics()
    }

    Logger.info("[Prismatic3NL.Telemetry] Initialized and attached handlers")

    {:ok, state}
  end

  @impl true
  def handle_call(:metrics, _from, state) do
    {:reply, state.metrics, state}
  end

  @impl true
  def handle_call({:component_metrics, component}, _from, state) do
    component_metrics = Map.get(state.metrics, component, %{})
    {:reply, component_metrics, state}
  end

  @impl true
  def handle_cast(:reset, state) do
    {:noreply, %{state | metrics: initial_metrics()}}
  end

  @impl true
  def handle_cast({:update_metrics, event, measurements, metadata}, state) do
    new_metrics = update_metrics(state.metrics, event, measurements, metadata)
    {:noreply, %{state | metrics: new_metrics}}
  end

  @impl true
  def terminate(_reason, _state) do
    # Detach handlers on shutdown
    detach_handlers()
    :ok
  end

  # Private Implementation

  defp attach_handlers do
    Enum.each(@events, fn event ->
      handler_id = "prismatic_3nl_#{Enum.join(event, "_")}"

      :telemetry.attach(
        handler_id,
        event,
        &__MODULE__.handle_event/4,
        nil
      )
    end)
  end

  defp detach_handlers do
    Enum.each(@events, fn event ->
      handler_id = "prismatic_3nl_#{Enum.join(event, "_")}"
      :telemetry.detach(handler_id)
    end)
  end

  @doc false
  def handle_event(event, measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:update_metrics, event, measurements, metadata})
  end

  defp initial_metrics do
    %{
      nlp_engine: %{
        process: %{count: 0, total_duration_ms: 0, avg_duration_ms: 0.0, max_duration_ms: 0, min_duration_ms: nil},
        tokenize: %{count: 0, total_duration_ms: 0, avg_duration_ms: 0.0},
        ner: %{count: 0, total_duration_ms: 0, avg_duration_ms: 0.0}
      },
      intent_classifier: %{
        classify: %{count: 0, total_duration_us: 0, avg_duration_us: 0.0, intent_distribution: %{}}
      },
      response_generator: %{
        generate: %{count: 0, total_duration_ms: 0, avg_duration_ms: 0.0, cache_hits: 0, total_tokens: 0}
      },
      context_manager: %{
        create: %{count: 0},
        update: %{count: 0}
      },
      application: %{
        start_time: nil,
        version: nil
      }
    }
  end

  defp update_metrics(metrics, [:prismatic_3nl, :nlp_engine, :process], measurements, _metadata) do
    duration = Map.get(measurements, :duration_ms, 0)

    update_in(metrics, [:nlp_engine, :process], fn stats ->
      new_count = stats.count + 1
      new_total = stats.total_duration_ms + duration

      %{stats |
        count: new_count,
        total_duration_ms: new_total,
        avg_duration_ms: new_total / new_count,
        max_duration_ms: max(stats.max_duration_ms, duration),
        min_duration_ms: min_or_default(stats.min_duration_ms, duration)
      }
    end)
  end

  defp update_metrics(metrics, [:prismatic_3nl, :intent_classifier, :classify], measurements, metadata) do
    duration = Map.get(measurements, :duration_us, 0)
    intent = Map.get(metadata, :intent, :unknown)

    update_in(metrics, [:intent_classifier, :classify], fn stats ->
      new_count = stats.count + 1
      new_total = stats.total_duration_us + duration

      new_distribution = Map.update(
        stats.intent_distribution,
        intent,
        1,
        &(&1 + 1)
      )

      %{stats |
        count: new_count,
        total_duration_us: new_total,
        avg_duration_us: new_total / new_count,
        intent_distribution: new_distribution
      }
    end)
  end

  defp update_metrics(metrics, [:prismatic_3nl, :response_generator, :generate], measurements, metadata) do
    duration = Map.get(measurements, :duration_ms, 0)
    cached = Map.get(metadata, :cached, false)
    tokens = Map.get(metadata, :tokens, 0)

    update_in(metrics, [:response_generator, :generate], fn stats ->
      new_count = stats.count + 1
      new_total = stats.total_duration_ms + duration

      %{stats |
        count: new_count,
        total_duration_ms: new_total,
        avg_duration_ms: new_total / new_count,
        cache_hits: stats.cache_hits + if(cached, do: 1, else: 0),
        total_tokens: stats.total_tokens + tokens
      }
    end)
  end

  defp update_metrics(metrics, [:prismatic_3nl, :context_manager, operation], _measurements, _metadata)
       when operation in [:create, :update] do
    update_in(metrics, [:context_manager, operation, :count], &(&1 + 1))
  end

  defp update_metrics(metrics, [:prismatic_3nl, :application, :start], measurements, metadata) do
    put_in(metrics, [:application], %{
      start_time: Map.get(measurements, :system_time),
      version: Map.get(metadata, :version)
    })
  end

  defp update_metrics(metrics, _event, _measurements, _metadata) do
    # Unknown event - no update
    metrics
  end

  defp min_or_default(nil, value), do: value
  defp min_or_default(current, value), do: min(current, value)
end
