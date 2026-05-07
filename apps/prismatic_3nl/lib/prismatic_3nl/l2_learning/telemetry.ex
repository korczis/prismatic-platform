defmodule Prismatic3NL.L2Learning.Telemetry do
  @moduledoc """
  Telemetry handler for L2 Learning Layer.

  Captures and reports metrics for:
  - Model training (epochs, loss, accuracy)
  - Inference (latency, throughput)
  - Memory network (access patterns, cache hits)
  - Pattern recognition (confidence, matches)

  ## Metrics

  ### Training Metrics
  - `prismatic_3nl.l2_learning.training.epoch` - Per-epoch metrics
  - `prismatic_3nl.l2_learning.training.complete` - Training completion
  - `prismatic_3nl.l2_learning.training.loss` - Loss values

  ### Inference Metrics
  - `prismatic_3nl.l2_learning.inference.latency` - Prediction latency
  - `prismatic_3nl.l2_learning.inference.batch` - Batch prediction metrics

  ### Memory Metrics
  - `prismatic_3nl.l2_learning.memory.access` - Memory access patterns
  - `prismatic_3nl.l2_learning.memory.recall` - Recall with attention

  ## Usage

      # Metrics are automatically collected when L2 components are used

      # Manual metric emission
      L2Learning.Telemetry.emit(:training_epoch, %{
        epoch: 10,
        loss: 0.05,
        accuracy: 0.98
      })

  """

  use GenServer

  require Logger

  @type state :: %{
          metrics: map(),
          handlers: [reference()],
          config: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the telemetry handler.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Emit a telemetry event.

  ## Examples

      Telemetry.emit(:training_epoch, %{epoch: 1, loss: 0.5})
      Telemetry.emit(:inference_complete, %{latency_ms: 1.5, model_id: "model_123"})

  """
  @spec emit(atom(), map()) :: :ok
  def emit(event, measurements) do
    GenServer.cast(__MODULE__, {:emit, event, measurements})
  end

  @doc """
  Get aggregated metrics.
  """
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  @doc """
  Reset metrics.
  """
  @spec reset_metrics() :: :ok
  def reset_metrics do
    GenServer.call(__MODULE__, :reset_metrics, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    # Attach telemetry handlers
    handlers = attach_handlers()

    state = %{
      metrics: initial_metrics(),
      handlers: handlers,
      config: %{
        report_interval: Keyword.get(opts, :report_interval, 60_000),
        enable_logging: Keyword.get(opts, :enable_logging, true)
      }
    }

    # Schedule periodic reporting
    if state.config.report_interval > 0 do
      schedule_report(state.config.report_interval)
    end

    Logger.info("[L2Learning.Telemetry] Started")

    {:ok, state}
  end

  @impl true
  def handle_cast({:emit, event, measurements}, state) do
    new_metrics = update_metrics(state.metrics, event, measurements)

    # Emit to telemetry system
    emit_telemetry(event, measurements)

    {:noreply, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    {:reply, state.metrics, state}
  end

  @impl true
  def handle_call(:reset_metrics, _from, state) do
    {:reply, :ok, %{state | metrics: initial_metrics()}}
  end

  @impl true
  def handle_info(:report, state) do
    if state.config.enable_logging do
      log_metrics_summary(state.metrics)
    end

    schedule_report(state.config.report_interval)
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    # Detach handlers
    Enum.each(state.handlers, fn handler_id ->
      :telemetry.detach(handler_id)
    end)

    :ok
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp initial_metrics do
    %{
      training: %{
        epochs_completed: 0,
        total_training_time_ms: 0,
        models_trained: 0,
        avg_final_loss: 0.0,
        avg_final_accuracy: 0.0
      },
      inference: %{
        total_predictions: 0,
        total_latency_ms: 0,
        avg_latency_ms: 0.0,
        min_latency_ms: nil,
        max_latency_ms: nil
      },
      memory: %{
        total_stores: 0,
        total_recalls: 0,
        cache_hits: 0,
        cache_misses: 0
      },
      patterns: %{
        patterns_recognized: 0,
        avg_confidence: 0.0,
        classifications: 0
      }
    }
  end

  defp attach_handlers do
    handlers = [
      # Neural Engine handlers
      {:l2_neural_engine_train,
       [:prismatic_3nl, :l2_learning, :neural_engine, :train_complete],
       &__MODULE__.handle_training_complete/4},

      {:l2_neural_engine_predict,
       [:prismatic_3nl, :l2_learning, :neural_engine, :predict],
       &__MODULE__.handle_prediction/4},

      # Model Registry handlers
      {:l2_model_registry_register,
       [:prismatic_3nl, :l2_learning, :model_registry, :register],
       &__MODULE__.handle_model_register/4},

      {:l2_model_registry_hot_swap,
       [:prismatic_3nl, :l2_learning, :model_registry, :hot_swap],
       &__MODULE__.handle_hot_swap/4},

      # Pattern Recognizer handlers
      {:l2_pattern_recognize,
       [:prismatic_3nl, :l2_learning, :pattern_recognizer, :recognize],
       &__MODULE__.handle_pattern_recognize/4},

      # Memory Network handlers
      {:l2_memory_remember,
       [:prismatic_3nl, :l2_learning, :memory_network, :remember],
       &__MODULE__.handle_memory_remember/4},

      {:l2_memory_recall,
       [:prismatic_3nl, :l2_learning, :memory_network, :recall],
       &__MODULE__.handle_memory_recall/4}
    ]

    Enum.map(handlers, fn {id, event, handler} ->
      :telemetry.attach(id, event, handler, %{})
      id
    end)
  end

  @doc false
  def handle_training_complete(_event, measurements, metadata, _config) do
    emit(:training_complete, Map.merge(measurements, metadata))
  end

  @doc false
  def handle_prediction(_event, measurements, metadata, _config) do
    emit(:prediction, Map.merge(measurements, metadata))
  end

  @doc false
  def handle_model_register(_event, measurements, metadata, _config) do
    emit(:model_registered, Map.merge(measurements, metadata))
  end

  @doc false
  def handle_hot_swap(_event, measurements, metadata, _config) do
    emit(:model_hot_swap, Map.merge(measurements, metadata))
  end

  @doc false
  def handle_pattern_recognize(_event, measurements, metadata, _config) do
    emit(:pattern_recognized, Map.merge(measurements, metadata))
  end

  @doc false
  def handle_memory_remember(_event, measurements, metadata, _config) do
    emit(:memory_store, Map.merge(measurements, metadata))
  end

  @doc false
  def handle_memory_recall(_event, measurements, metadata, _config) do
    emit(:memory_recall, Map.merge(measurements, metadata))
  end

  defp update_metrics(metrics, event, measurements) do
    case event do
      :training_complete ->
        update_training_metrics(metrics, measurements)

      :training_epoch ->
        update_in(metrics, [:training, :epochs_completed], &(&1 + 1))

      :prediction ->
        update_inference_metrics(metrics, measurements)

      :model_registered ->
        update_in(metrics, [:training, :models_trained], &(&1 + 1))

      :memory_store ->
        update_in(metrics, [:memory, :total_stores], &(&1 + 1))

      :memory_recall ->
        update_memory_recall_metrics(metrics, measurements)

      :pattern_recognized ->
        update_pattern_metrics(metrics, measurements)

      _ ->
        metrics
    end
  end

  defp update_training_metrics(metrics, measurements) do
    training_time = Map.get(measurements, :training_time_ms, 0)

    metrics
    |> update_in([:training, :models_trained], &(&1 + 1))
    |> update_in([:training, :total_training_time_ms], &(&1 + training_time))
  end

  defp update_inference_metrics(metrics, measurements) do
    latency = Map.get(measurements, :latency_ms, 0)
    current = metrics.inference

    new_total = current.total_predictions + 1
    new_latency = current.total_latency_ms + latency
    new_avg = new_latency / new_total

    min_lat = if current.min_latency_ms, do: min(current.min_latency_ms, latency), else: latency
    max_lat = if current.max_latency_ms, do: max(current.max_latency_ms, latency), else: latency

    put_in(metrics, [:inference], %{
      current
      | total_predictions: new_total,
        total_latency_ms: new_latency,
        avg_latency_ms: new_avg,
        min_latency_ms: min_lat,
        max_latency_ms: max_lat
    })
  end

  defp update_memory_recall_metrics(metrics, measurements) do
    cache_hit = Map.get(measurements, :cache_hit, false)

    metrics
    |> update_in([:memory, :total_recalls], &(&1 + 1))
    |> update_in([:memory, if(cache_hit, do: :cache_hits, else: :cache_misses)], &(&1 + 1))
  end

  defp update_pattern_metrics(metrics, measurements) do
    confidence = Map.get(measurements, :confidence, 0.0)
    current = metrics.patterns

    new_count = current.patterns_recognized + 1
    new_avg = (current.avg_confidence * current.patterns_recognized + confidence) / new_count

    put_in(metrics, [:patterns], %{
      current
      | patterns_recognized: new_count,
        avg_confidence: new_avg
    })
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic_3nl, :l2_learning, event],
      measurements,
      %{timestamp: System.system_time(:millisecond)}
    )
  end

  defp schedule_report(interval) do
    Process.send_after(self(), :report, interval)
  end

  defp log_metrics_summary(metrics) do
    Logger.debug("""
    [L2Learning.Telemetry] Metrics Summary:
      Training: #{metrics.training.models_trained} models, #{metrics.training.epochs_completed} epochs
      Inference: #{metrics.inference.total_predictions} predictions, avg #{Float.round(metrics.inference.avg_latency_ms, 2)}ms
      Memory: #{metrics.memory.total_stores} stores, #{metrics.memory.total_recalls} recalls
      Patterns: #{metrics.patterns.patterns_recognized} recognized, avg confidence #{Float.round(metrics.patterns.avg_confidence, 2)}
    """)
  end
end
