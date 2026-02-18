defmodule PrismaticHydra.Pipeline.Processor do
  @moduledoc """
  Adapter invocation processor with error handling and change detection.

  Processes individual adapter execution messages produced by the Producer.
  Each message triggers an adapter call, the result is fingerprinted for
  change detection, and appropriate events are emitted.

  ## Processing Flow

  1. Receive message with adapter_key, entity_key, params
  2. Check backpressure/circuit breaker state
  3. Invoke adapter module with rate limit awareness
  4. Fingerprint result for change detection
  5. Classify change (new/modified/confirmed/error)
  6. Emit change event via EventBus
  7. Record success/failure for backpressure tracking
  8. On failure: enqueue to dead letter if max attempts exceeded

  ## Error Handling

  - Adapter timeout: record failure, backpressure adjustment
  - Adapter error: record failure, dead letter if retries exhausted
  - Rate limit: exponential backoff via Schedule.Policy
  """

  alias PrismaticHydra.Change.Detector
  alias PrismaticHydra.Emit.EventBus
  alias PrismaticHydra.Flow.Backpressure
  alias PrismaticHydra.Flow.DeadLetter
  alias PrismaticHydra.Schedule.Policy

  require Logger

  @adapter_timeout_ms 30_000

  @type process_result ::
          {:ok, map()}
          | {:error, :circuit_open}
          | {:error, :adapter_error, term()}
          | {:error, :dead_lettered, String.t()}

  @doc """
  Processes a single adapter invocation message.

  Returns the processing result including change classification.
  """
  @spec process(map()) :: process_result()
  def process(message) when is_map(message) do
    adapter_key = Map.fetch!(message, :adapter_key)
    adapter_module = Map.fetch!(message, :adapter_module)
    category = Map.fetch!(message, :category)
    entity_key = Map.fetch!(message, :entity_key)
    operation = Map.get(message, :operation, :search)
    params = Map.get(message, :params, %{})
    attempt = Map.get(message, :attempt, 1)
    max_attempts = Map.get(message, :max_attempts, 3)

    start_time = System.monotonic_time(:millisecond)

    # Check circuit breaker
    case Backpressure.compute_demand(category, requested: 1) do
      {:error, :circuit_open} ->
        Logger.warning("[Hydra.Processor] Circuit open for #{category}, skipping #{adapter_key}")
        emit_telemetry(:skipped_circuit_open, %{adapter_key: adapter_key, category: category})
        {:error, :circuit_open}

      {:ok, _demand} ->
        result = invoke_adapter(adapter_module, operation, params)
        duration_ms = System.monotonic_time(:millisecond) - start_time

        handle_result(result, %{
          adapter_key: adapter_key,
          adapter_module: adapter_module,
          category: category,
          entity_key: entity_key,
          operation: operation,
          params: params,
          attempt: attempt,
          max_attempts: max_attempts,
          duration_ms: duration_ms
        })
    end
  end

  # -- Private Functions --

  @spec invoke_adapter(module(), atom(), map()) :: {:ok, term()} | {:error, term()}
  defp invoke_adapter(adapter_module, operation, params) do
    task =
      Task.async(fn ->
        try do
          call_adapter(adapter_module, operation, params)
        rescue
          error -> {:error, {:exception, Exception.message(error)}}
        end
      end)

    case Task.yield(task, @adapter_timeout_ms) || Task.shutdown(task) do
      {:ok, result} -> result
      nil -> {:error, :timeout}
    end
  end

  @spec call_adapter(module(), atom(), map()) :: {:ok, term()} | {:error, term()}
  defp call_adapter(adapter_module, :search, params) do
    query = Map.get(params, :query, "")
    opts = Map.get(params, :opts, [])

    if function_exported?(adapter_module, :search, 2) do
      adapter_module.search(query, opts)
    else
      if function_exported?(adapter_module, :run, 2) do
        adapter_module.run(query, opts)
      else
        {:error, {:unsupported_operation, :search, adapter_module}}
      end
    end
  end

  defp call_adapter(adapter_module, :details, params) do
    id = Map.get(params, :id, "")
    opts = Map.get(params, :opts, [])

    if function_exported?(adapter_module, :get_details, 2) do
      adapter_module.get_details(id, opts)
    else
      {:error, {:unsupported_operation, :details, adapter_module}}
    end
  end

  defp call_adapter(_adapter_module, operation, _params) do
    {:error, {:unknown_operation, operation}}
  end

  @spec handle_result({:ok, term()} | {:error, term()}, map()) :: process_result()
  defp handle_result({:ok, data}, context) do
    %{adapter_key: adapter_key, entity_key: entity_key, category: category, duration_ms: duration_ms} = context

    # Record success
    Backpressure.record_success(category)

    # Detect changes
    {:ok, change} = Detector.detect(adapter_key, entity_key, data)

    # Emit change event
    EventBus.emit_change(%{
      adapter_key: adapter_key,
      entity_key: entity_key,
      classification: change.classification,
      data: data,
      fingerprint: change.current_fingerprint
    })

    emit_telemetry(:adapter_success, %{
      adapter_key: adapter_key,
      entity_key: entity_key,
      category: category,
      classification: change.classification,
      duration_ms: duration_ms
    })

    {:ok,
     %{
       adapter_key: adapter_key,
       entity_key: entity_key,
       classification: change.classification,
       data: data,
       fingerprint: change.current_fingerprint,
       duration_ms: duration_ms
     }}
  end

  defp handle_result({:error, reason}, context) do
    %{
      adapter_key: adapter_key,
      entity_key: entity_key,
      category: category,
      operation: operation,
      params: params,
      attempt: attempt,
      max_attempts: max_attempts,
      duration_ms: duration_ms
    } = context

    # Record failure
    Backpressure.record_failure(category, reason)

    # Record error in change detector
    Detector.record_error(adapter_key, entity_key, %{reason: reason, attempt: attempt})

    # Emit error event
    EventBus.emit_error(%{
      adapter_key: adapter_key,
      entity_key: entity_key,
      error: reason,
      attempt: attempt,
      duration_ms: duration_ms
    })

    # Dead letter if max attempts exceeded
    if attempt >= max_attempts do
      {:ok, dl_id} =
        DeadLetter.enqueue(%{
          adapter_key: adapter_key,
          entity_key: entity_key,
          operation: operation,
          error: reason,
          attempt: attempt,
          max_attempts: max_attempts,
          original_params: params,
          metadata: %{category: category, duration_ms: duration_ms}
        })

      emit_telemetry(:dead_lettered, %{
        adapter_key: adapter_key,
        entity_key: entity_key,
        error: reason,
        dead_letter_id: dl_id
      })

      {:error, :dead_lettered, dl_id}
    else
      # Compute backoff for retry
      policy = Policy.for_category(category)
      backoff_ms = Policy.compute_backoff(policy, attempt)

      emit_telemetry(:adapter_failure, %{
        adapter_key: adapter_key,
        entity_key: entity_key,
        category: category,
        error: reason,
        attempt: attempt,
        backoff_ms: backoff_ms,
        duration_ms: duration_ms
      })

      {:error, :adapter_error, reason}
    end
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra, :processor, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
