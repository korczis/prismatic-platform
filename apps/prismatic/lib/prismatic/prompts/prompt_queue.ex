defmodule Prismatic.Prompts.PromptQueue do
  @moduledoc """
  Durable prompt queue with Postgres backend and ETS cache.

  Provides a persistent FIFO queue for prompt execution requests with
  database durability and in-memory caching for performance. Supports
  at-least-once delivery, automatic retry, and horizontal scaling.
  """

  use GenServer
  import Ecto.Query, warn: false
  require Logger

  alias Prismatic.Prompts.{QueueItem, QueueRun, Scorer}
  alias Prismatic.Repo
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  @table :prompt_queue_cache
  @dequeue_batch_size 25

  @type t :: %__MODULE__{
          cache_table: atom(),
          warm: boolean(),
          stats: map()
        }

  defstruct cache_table: @table,
            warm: false,
            stats: %{}

  ## Public API

  @doc """
  Start the durable prompt queue GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Enqueue a prompt for execution.

  ## Parameters
    - attrs: Map with required keys: :payload, :source, :client
    - Optional keys: :uuid, :priority

  ## Returns
    - {:ok, uuid} on success
    - {:error, reason} on failure

  ## Examples

      iex> PromptQueue.enqueue(%{
      ...>   source: "prompt_ide",
      ...>   client: "default",
      ...>   payload: %{"prompt" => "ping"}
      ...> })
      {:ok, "550e8400-e29b-41d4-a716-446655440000"}

  """
  @spec enqueue(map()) :: {:ok, String.t()} | {:error, term()}
  def enqueue(attrs) when is_map(attrs) do
    uuid = Map.get(attrs, :uuid) || Ecto.UUID.generate()
    now_us = System.system_time(:microsecond)

    attrs_with_uuid =
      attrs
      |> Map.put(:uuid, uuid)
      |> Map.put_new(:source, "prompt_ide")
      |> Map.put_new(:client, "default")
      |> Map.put_new(:priority, 100)

    case QueueItem.create_changeset(attrs_with_uuid) |> Repo.insert() do
      {:ok, item} ->
        # Update ETS cache
        :ets.insert(@table, {item.uuid, item})

        # Emit mycelial event
        emit_item_enqueued(item)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :prompt_queue, :enqueue],
          %{count: 1},
          %{uuid: uuid, source: item.source, client: item.client, timestamp: now_us}
        )

        {:ok, uuid}

      {:error, changeset} ->
        Logger.error("Failed to enqueue prompt: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  @doc """
  Dequeue the next prompt item for execution.

  Uses FOR UPDATE SKIP LOCKED for safe concurrent access.
  Returns nil if no items available.

  ## Parameters
    - worker_id: String identifier for the worker (defaults to node+pid)

  ## Returns
    - QueueItem struct if available
    - nil if queue is empty

  """
  @spec dequeue(String.t()) :: QueueItem.t() | nil
  def dequeue(worker_id \\ default_worker_id()) do
    Repo.transaction(fn ->
      # Find next available item with SKIP LOCKED for concurrency
      query =
        from(q in QueueItem,
          where: q.status == "queued",
          order_by: [asc: q.priority, asc: q.inserted_at],
          limit: 1,
          lock: "FOR UPDATE SKIP LOCKED"
        )

      case Repo.one(query) do
        nil ->
          nil

        item ->
          # Lock item and mark as running
          {:ok, locked_item} =
            item
            |> QueueItem.lock_changeset(worker_id)
            |> Repo.update()

          # Create audit run record
          {:ok, _run} =
            %{
              queue_item_uuid: locked_item.uuid,
              status: "running",
              started_at: DateTime.utc_now() |> DateTime.truncate(:second),
              metrics: %{"worker_id" => to_string(worker_id)},
              log: %{}
            }
            |> QueueRun.start_changeset()
            |> Repo.insert()

          # Update cache
          :ets.insert(@table, {locked_item.uuid, locked_item})

          # Emit mycelial event
          emit_item_started(locked_item, worker_id)

          # Emit telemetry
          :telemetry.execute(
            [:prismatic, :prompt_queue, :dequeue],
            %{count: 1},
            %{uuid: locked_item.uuid, worker_id: worker_id}
          )

          locked_item
      end
    end)
  end

  @doc """
  Mark a queue item as successfully completed with quality scoring.

  ## Parameters
    - uuid: The queue item UUID
    - result: The execution result (map)
    - metrics: Optional execution metrics (map) with keys:
      - latency_ms: Execution latency in milliseconds
      - tokens_used: Actual tokens consumed
      - tokens_requested: Requested token limit
      - cost_cents: Execution cost in cents
      - provider: LLM provider name

  ## Examples

      iex> PromptQueue.mark_succeeded("uuid-123", %{response: "..."}, %{
      ...>   latency_ms: 350,
      ...>   tokens_used: 480,
      ...>   tokens_requested: 500,
      ...>   cost_cents: 0.14,
      ...>   provider: "claude"
      ...> })
      :ok

  """
  @spec mark_succeeded(String.t(), map(), map()) :: :ok | {:error, term()}
  def mark_succeeded(uuid, result, metrics \\ %{}) do
    Repo.transaction(fn ->
      # Update queue item
      item = Repo.get_by!(QueueItem, uuid: uuid)

      {:ok, updated_item} =
        item
        |> QueueItem.succeed_changeset(result)
        |> Repo.update()

      # Calculate quality score (A2: Scoring System)
      metrics_with_score = calculate_and_add_score(metrics, item, true)

      # Finish the current run with score
      finish_current_run(uuid, "succeeded", metrics_with_score)

      # Update cache
      :ets.insert(@table, {uuid, updated_item})

      # Emit mycelial event
      emit_item_finished(item, metrics_with_score)

      # Emit telemetry with score
      :telemetry.execute(
        [:prismatic, :prompt_queue, :finish],
        %{count: 1, score: Map.get(metrics_with_score, :score, 0)},
        %{uuid: uuid, status: :success}
      )

      :ok
    end)
  end

  @doc """
  Mark a queue item as failed with scoring (failure = 0 score).

  ## Parameters
    - uuid: The queue item UUID
    - error: The error details (map)
    - metrics: Optional execution metrics (map)

  """
  @spec mark_failed(String.t(), map(), map()) :: :ok | {:error, term()}
  def mark_failed(uuid, error, metrics \\ %{}) do
    Repo.transaction(fn ->
      # Update queue item
      item = Repo.get_by!(QueueItem, uuid: uuid)

      {:ok, updated_item} =
        item
        |> QueueItem.fail_changeset(error)
        |> Repo.update()

      # Calculate score (failure = 0)
      metrics_with_score = calculate_and_add_score(metrics, item, false)

      # Finish the current run with score
      finish_current_run(uuid, "failed", metrics_with_score, error)

      # Update cache
      :ets.insert(@table, {uuid, updated_item})

      # Emit mycelial event
      emit_item_failed(item, error, metrics_with_score)

      # Emit telemetry with score
      :telemetry.execute(
        [:prismatic, :prompt_queue, :finish],
        %{count: 1, score: 0},
        %{uuid: uuid, status: :error}
      )

      :ok
    end)
  end

  @doc """
  Requeue a failed item with optional priority adjustment.

  ## Parameters
    - uuid: The queue item UUID
    - priority: Optional new priority (defaults to current)

  """
  @spec requeue(String.t(), integer()) :: :ok | {:error, term()}
  def requeue(uuid, priority \\ nil) do
    Repo.transaction(fn ->
      item = Repo.get_by!(QueueItem, uuid: uuid)

      {:ok, updated_item} =
        item
        |> QueueItem.requeue_changeset(priority)
        |> Repo.update()

      # Update cache
      :ets.insert(@table, {uuid, updated_item})

      # Emit mycelial event
      emit_item_retry(item, updated_item)

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :prompt_queue, :requeue],
        %{count: 1},
        %{uuid: uuid}
      )

      :ok
    end)
  end

  @doc """
  Get queue statistics.
  """
  @spec stats() :: map()
  def stats do
    query =
      from(q in QueueItem,
        group_by: q.status,
        select: {q.status, count(q.id)},
        limit: 1000
      )

    Repo.all(query)
    |> Map.new()
    |> Map.put(:cache_size, :ets.info(@table, :size))
  end

  @doc """
  Get execution history with latest items first.

  ## Parameters
    - limit: Maximum number of items to return (default: 50)
    - offset: Number of items to skip (default: 0)

  ## Returns
    List of QueueItem structs with associated QueueRun data.

  ## Examples

      iex> PromptQueue.history(limit: 10)
      [%QueueItem{uuid: "...", status: "succeeded", ...}, ...]

  """
  @spec history(keyword()) :: [QueueItem.t()]
  def history(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)

    query =
      from(q in QueueItem,
        order_by: [desc: q.inserted_at],
        limit: ^limit,
        offset: ^offset,
        preload: [:runs]
      )

    Repo.all(query)
  end

  @doc """
  Take the next available queue item for processing.

  Compatibility function for PromptExecutor. Maps to dequeue/1.

  ## Returns
    - {:ok, uuid} if item available
    - :empty if no items available
  """
  @spec take() :: {:ok, String.t()} | :empty
  def take do
    case dequeue() do
      {:ok, %QueueItem{uuid: uuid}} -> {:ok, uuid}
      {:ok, nil} -> :empty
      {:error, _reason} -> :empty
    end
  end

  @doc """
  Mark a queue item as completed.

  Compatibility function for PromptExecutor. Maps to mark_succeeded/3.

  ## Parameters
    - uuid: The queue item UUID
  """
  @spec complete(String.t()) :: :ok
  def complete(uuid) do
    case mark_succeeded(uuid, %{}, %{}) do
      :ok -> :ok
      # Log error but don't crash executor
      {:error, _} -> :ok
    end
  end

  @doc """
  Mark a queue item as failed with retry logic.

  Compatibility function for PromptExecutor. Maps to mark_failed/3 with retry handling.

  ## Parameters
    - uuid: The queue item UUID
    - error: Error message or details

  ## Returns
    - {:retry, attempt_count} if item will be retried
    - :ok if item permanently failed (max retries reached)
  """
  @spec fail(String.t(), term()) :: {:retry, integer()} | :ok
  def fail(uuid, error) do
    case Repo.get_by(QueueItem, uuid: uuid) do
      nil ->
        Logger.warning("Queue item #{uuid} not found for failure handling")
        :ok

      item ->
        attempt = item.attempt + 1
        # Configuration could be moved to config
        max_retries = 3

        if attempt <= max_retries do
          # Mark failed and requeue for retry
          case mark_failed(uuid, %{error: error}, %{}) do
            :ok ->
              case requeue(uuid) do
                :ok -> {:retry, attempt}
                {:error, _} -> :ok
              end

            {:error, _} ->
              :ok
          end
        else
          # Permanently failed - mark as failed without requeue
          case mark_failed(uuid, %{error: error, max_retries_reached: true}, %{}) do
            :ok -> :ok
            {:error, _} -> :ok
          end
        end
    end
  end

  @doc """
  Get detailed execution metrics for a specific queue item.

  ## Parameters
    - uuid: The queue item UUID

  ## Returns
    Map with execution details including all runs, metrics, and timing.

  """
  @spec get_execution_details(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_execution_details(uuid) do
    case Repo.get_by(QueueItem, uuid: uuid) |> Repo.preload(:runs) do
      nil ->
        {:error, :not_found}

      item ->
        metrics = calculate_execution_metrics(item)

        {:ok,
         %{
           item: item,
           runs: item.runs,
           metrics: metrics,
           total_attempts: length(item.runs),
           last_attempt_at: get_last_attempt_time(item.runs)
         }}
    end
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    # Create ETS cache table (public for test access)
    :ets.new(@table, [:named_table, :set, :public, read_concurrency: true])

    Logger.info("DurablePromptQueue starting with Postgres backend + ETS cache")

    {:ok, %__MODULE__{}, {:continue, :warm_cache}}
  end

  @impl GenServer
  @spec handle_continue(term(), term()) :: term()
  def handle_continue(:warm_cache, state) do
    # Load pending and running items into cache
    query =
      from(q in QueueItem,
        where: q.status in ["queued", "running"],
        order_by: [asc: q.priority, asc: q.inserted_at],
        limit: @dequeue_batch_size
      )

    items = Repo.all(query)

    Enum.each(items, fn item ->
      :ets.insert(@table, {item.uuid, item})
    end)

    Logger.info("DurablePromptQueue cache warmed with #{length(items)} items")

    {:noreply, %{state | warm: true}}
  end

  ## Private Functions

  defp finish_current_run(uuid, status, metrics, log \\ %{}) do
    # Find the most recent running audit record for this item
    query =
      from(r in QueueRun,
        where: r.queue_item_uuid == ^uuid and r.status == "running",
        order_by: [desc: r.inserted_at],
        limit: 1
      )

    case Repo.one(query) do
      nil ->
        Logger.warning("No running audit record found for queue item #{uuid}")
        :ok

      run ->
        # Merge new metrics with existing (preserves worker_id from dequeue)
        merged_metrics = Map.merge(run.metrics || %{}, metrics)

        {:ok, _} =
          run
          |> QueueRun.finish_changeset(%{
            status: status,
            finished_at: DateTime.utc_now() |> DateTime.truncate(:second),
            metrics: merged_metrics,
            log: log
          })
          |> Repo.update()

        :ok
    end
  end

  defp default_worker_id do
    "#{node()}-#{inspect(self())}"
  end

  defp calculate_execution_metrics(item) do
    runs = item.runs || []

    %{
      total_duration_ms: calculate_total_duration(runs),
      average_duration_ms: calculate_average_duration(runs),
      success_rate: calculate_success_rate(runs),
      retry_count: length(runs) - 1
    }
  end

  defp calculate_total_duration(runs) do
    Enum.reduce(runs, 0, fn run, acc ->
      if run.started_at && run.finished_at do
        duration_ms = DateTime.diff(run.finished_at, run.started_at, :millisecond)
        acc + duration_ms
      else
        acc
      end
    end)
  end

  defp calculate_average_duration(runs) do
    case length(runs) do
      0 -> 0
      count -> calculate_total_duration(runs) / count
    end
  end

  defp calculate_success_rate(runs) do
    case length(runs) do
      0 ->
        0.0

      count ->
        succeeded = Enum.count(runs, fn run -> run.status == "succeeded" end)
        succeeded / count * 100
    end
  end

  defp get_last_attempt_time(runs) do
    runs
    |> Enum.map(& &1.started_at)
    |> Enum.reject(&is_nil/1)
    |> Enum.max(DateTime, fn -> nil end)
  end

  defp calculate_and_add_score(metrics, item, success) do
    # Prepare execution data for scoring
    execution_data = %{
      latency_ms: Map.get(metrics, :latency_ms) || Map.get(metrics, "latency_ms") || 0,
      tokens_used: Map.get(metrics, :tokens_used) || Map.get(metrics, "tokens_used"),
      tokens_requested:
        Map.get(metrics, :tokens_requested) || Map.get(metrics, "tokens_requested"),
      cost_cents: Map.get(metrics, :cost_cents) || Map.get(metrics, "cost_cents"),
      attempt: item.attempt + 1,
      success: success,
      provider: Map.get(metrics, :provider) || Map.get(metrics, "provider") || item.client
    }

    # Calculate score
    case Scorer.calculate_score(execution_data) do
      {:ok, score_result} ->
        metrics
        |> Map.put(:score, score_result.overall_score)
        |> Map.put(:score_breakdown, score_result)

      {:error, reason} ->
        Logger.warning("Failed to calculate score for #{item.uuid}: #{inspect(reason)}")
        Map.put(metrics, :score, 0.0)
    end
  end

  ## Mycelial Event Emission Functions

  defp emit_item_enqueued(item) do
    RuntimeAdapter.step_enqueued(
      item.uuid,
      item.uuid,
      %{
        source: item.source,
        client: item.client,
        priority: item.priority,
        payload_size: byte_size(inspect(item.payload))
      },
      :prompt_queue_orchestrator,
      "prompt-queue"
    )

    :ok
  end

  defp emit_item_started(item, worker_id) do
    RuntimeAdapter.step_started(
      item.uuid,
      item.uuid,
      %{
        worker_id: to_string(worker_id),
        attempt: item.attempt,
        source: item.source,
        client: item.client
      },
      :prompt_queue_orchestrator,
      "prompt-queue"
    )

    :ok
  end

  defp emit_item_finished(item, metrics) do
    RuntimeAdapter.step_finished(
      item.uuid,
      item.uuid,
      :success,
      %{
        source: item.source,
        client: item.client,
        latency_ms: Map.get(metrics, :latency_ms) || 0,
        tokens_used: Map.get(metrics, :tokens_used),
        cost_cents: Map.get(metrics, :cost_cents),
        score: Map.get(metrics, :score) || 0.0,
        attempt: item.attempt
      },
      Map.get(metrics, :latency_ms) || 0,
      :prompt_queue_orchestrator,
      "prompt-queue"
    )

    :ok
  end

  defp emit_item_failed(item, error, metrics) do
    RuntimeAdapter.step_failed(
      item.uuid,
      item.uuid,
      inspect(error),
      %{
        source: item.source,
        client: item.client,
        attempt: item.attempt,
        latency_ms: Map.get(metrics, :latency_ms) || 0,
        score: 0.0
      },
      :prompt_queue_orchestrator,
      "prompt-queue"
    )

    :ok
  end

  defp emit_item_retry(original_item, updated_item) do
    RuntimeAdapter.step_retry(
      updated_item.uuid,
      updated_item.uuid,
      original_item.uuid,
      updated_item.attempt,
      %{
        source: updated_item.source,
        client: updated_item.client,
        priority: updated_item.priority,
        reason: "automatic_retry"
      },
      :prompt_queue_orchestrator,
      "prompt-queue"
    )

    :ok
  end
end
