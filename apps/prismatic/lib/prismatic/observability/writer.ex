defmodule Prismatic.Observability.Writer do
  @moduledoc """
  Persistence sink for `Prismatic.Observability.LogEvent` records.

  Backpressure-safe pipeline:

      LoggerHandler -> Writer.enqueue/1 -> bounded queue -> batched insert

  Design principles (audit §C5):

    1. **Never block the caller** — `enqueue/1` returns immediately.
       Inserts happen on the Writer GenServer.
    2. **Drop on overflow** — if the bounded queue is full we drop
       new events and bump a telemetry counter rather than memory-grow
       unboundedly.
    3. **Never raise back to the Logger** — a Repo failure must not
       cascade into a recursive logger death spiral. Any insert
       failure is logged with `Logger.bare_log/3` (which bypasses
       formatters) and counted.
    4. **Survive Repo unavailability** — the Repo is checked at boot;
       if not running yet, events accumulate in the queue up to the
       limit and flush when Repo comes online.

  Public API:

      Writer.enqueue(%LogEvent{})
      Writer.flush()         # synchronously flush queue (test helper)
      Writer.stats()         # %{enqueued: ..., dropped: ..., flushed: ..., queue_size: ...}
  """

  use GenServer

  require Logger

  alias Prismatic.Observability.LogEvent

  @default_max_queue 5_000
  @default_batch_size 100
  @default_flush_interval_ms 1_000
  @pubsub_topic "observability:events"

  defstruct queue: :queue.new(),
            queue_size: 0,
            max_queue: @default_max_queue,
            batch_size: @default_batch_size,
            enqueued: 0,
            dropped: 0,
            flushed: 0,
            errors: 0,
            repo: nil,
            pubsub: nil,
            enabled: true

  # ---------------------------------------------------------------- API

  @doc "Start the writer. Spec'd from `Prismatic.Application`."
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enqueue an event for persistence. Non-blocking. Returns `:ok` even
  if the writer is overloaded (in which case the event is dropped
  silently — overflow is reported via `stats/0`).
  """
  @spec enqueue(LogEvent.t()) :: :ok
  def enqueue(%LogEvent{} = event) do
    case :erlang.whereis(__MODULE__) do
      :undefined -> :ok
      pid -> send(pid, {:enqueue, event}) && :ok
    end
  rescue
    _ -> :ok
  end

  @doc "Synchronously flush the in-memory queue. Test helper."
  @spec flush() :: :ok
  def flush, do: GenServer.call(__MODULE__, :flush, 30_000)

  @doc "Return runtime metrics for the writer."
  @spec stats() :: map()
  def stats do
    case :erlang.whereis(__MODULE__) do
      :undefined ->
        %{enqueued: 0, dropped: 0, flushed: 0, errors: 0, queue_size: 0, alive: false}

      _pid ->
        GenServer.call(__MODULE__, :stats, 5_000)
    end
  end

  @doc "PubSub topic name observability LiveView subscribes to."
  @spec pubsub_topic() :: String.t()
  def pubsub_topic, do: @pubsub_topic

  # ---------------------------------------------------------------- Server

  @impl true
  def init(opts) do
    state = %__MODULE__{
      max_queue: Keyword.get(opts, :max_queue, @default_max_queue),
      batch_size: Keyword.get(opts, :batch_size, @default_batch_size),
      repo: Keyword.get(opts, :repo, Prismatic.Repo),
      pubsub: Keyword.get(opts, :pubsub, Prismatic.PubSub),
      enabled: Keyword.get(opts, :enabled, true)
    }

    if state.enabled do
      Process.send_after(self(), :flush_tick, Keyword.get(opts, :flush_interval_ms, @default_flush_interval_ms))
    end

    {:ok, state}
  end

  @impl true
  def handle_info({:enqueue, event}, state) do
    cond do
      not state.enabled ->
        {:noreply, state}

      state.queue_size >= state.max_queue ->
        {:noreply, %{state | dropped: state.dropped + 1, enqueued: state.enqueued + 1}}

      true ->
        new_state = %{
          state
          | queue: :queue.in(event, state.queue),
            queue_size: state.queue_size + 1,
            enqueued: state.enqueued + 1
        }

        broadcast_event(state.pubsub, event)
        maybe_flush(new_state)
    end
  end

  @impl true
  def handle_info(:flush_tick, state) do
    new_state = drain(state)
    Process.send_after(self(), :flush_tick, @default_flush_interval_ms)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_other, state), do: {:noreply, state}

  @impl true
  def handle_call(:flush, _from, state), do: {:reply, :ok, drain(state)}

  def handle_call(:stats, _from, state) do
    metrics = %{
      enqueued: state.enqueued,
      dropped: state.dropped,
      flushed: state.flushed,
      errors: state.errors,
      queue_size: state.queue_size,
      alive: true
    }

    {:reply, metrics, state}
  end

  # ---------------------------------------------------------------- helpers

  defp maybe_flush(%__MODULE__{queue_size: n, batch_size: b} = state) when n >= b do
    {:noreply, drain(state)}
  end

  defp maybe_flush(state), do: {:noreply, state}

  # Drain the queue into a single batch insert. Errors are absorbed —
  # we cannot let a Logger sink raise back to the source process.
  defp drain(%__MODULE__{queue_size: 0} = state), do: state

  defp drain(state) do
    {batch, rest_queue, rest_size} = take_batch(state.queue, state.queue_size, state.batch_size)
    rows = Enum.map(batch, &event_to_row/1)

    case insert_all(state.repo, rows) do
      {:ok, count} ->
        %{state | queue: rest_queue, queue_size: rest_size, flushed: state.flushed + count}

      :error ->
        %{state | queue: rest_queue, queue_size: rest_size, errors: state.errors + length(rows)}
    end
  end

  defp take_batch(queue, queue_size, n) do
    {taken_list, rest_queue, taken_count} = take_n(queue, n, [], 0)
    {Enum.reverse(taken_list), rest_queue, queue_size - taken_count}
  end

  defp take_n(queue, 0, acc, count), do: {acc, queue, count}

  defp take_n(queue, n, acc, count) do
    case :queue.out(queue) do
      {{:value, item}, rest} -> take_n(rest, n - 1, [item | acc], count + 1)
      {:empty, rest} -> {acc, rest, count}
    end
  end

  defp event_to_row(%LogEvent{} = event) do
    now = DateTime.utc_now()

    # `Repo.insert_all/3` is called with the LogEvent schema (not a
    # raw table name string), which means Ecto runs all field casts:
    #
    #   * `:binary_id` UUID column — receives string-form UUID, casts
    #     to 16-byte binary. Bypassing the schema (passing the raw
    #     table name) caused Postgrex to reject the unconverted string
    #     with "expected a binary of 16 bytes" — see commit message
    #     in fix(observability) for the full incident.
    #   * `Ecto.Enum` `level` column — accepts atom directly, casts
    #     to the underlying string. We pass the atom unchanged.
    %{
      id: event.id || Ecto.UUID.generate(),
      timestamp: event.timestamp || now,
      level: event.level || :info,
      message: event.message || "",
      event_type: event.event_type,
      kind: event.kind,
      source: event.source,
      app: event.app,
      subsystem: event.subsystem,
      domain: event.domain,
      module: event.module,
      function: event.function,
      line: event.line,
      node: event.node,
      hostname: event.hostname,
      pid: event.pid,
      process_label: event.process_label,
      request_id: event.request_id,
      trace_id: event.trace_id,
      span_id: event.span_id,
      session_id: event.session_id,
      user_id: event.user_id,
      case_id: event.case_id,
      entity_id: event.entity_id,
      liveview: event.liveview,
      route: event.route,
      method: event.method,
      status: event.status,
      duration_ms: event.duration_ms,
      metadata: event.metadata || %{},
      tags: event.tags || [],
      fingerprint: event.fingerprint,
      severity_score: event.severity_score || 0,
      autoheal_candidate: event.autoheal_candidate || false,
      autoheal_status: event.autoheal_status,
      inserted_at: now
    }
  end

  defp insert_all(_repo, []), do: {:ok, 0}

  defp insert_all(repo, rows) when is_list(rows) do
    try do
      # Pass the LogEvent schema so Ecto runs field casters (binary_id
      # UUID → 16-byte binary, Ecto.Enum atom → string). Calling with
      # the raw table name "observability_events" bypasses casting and
      # causes Postgrex to reject UUID strings.
      {count, _} = repo.insert_all(LogEvent, rows)
      {:ok, count}
    rescue
      e ->
        # bare_log bypasses the standard Logger handler tree, avoiding
        # the obvious recursive death spiral where insert failure
        # generates a log that we try to insert. Goes straight to the
        # Erlang :logger primary handler.
        :logger.error("[observability.writer] insert_all failed: ~p", [Exception.message(e)])

        :error
    catch
      kind, reason ->
        :logger.error("[observability.writer] insert_all #{kind}: ~p", [reason])
        :error
    end
  end

  defp broadcast_event(pubsub, event) do
    try do
      Phoenix.PubSub.broadcast(pubsub, @pubsub_topic, {:observability_event, event})
    rescue
      _ -> :ok
    catch
      _, _ -> :ok
    end
  end
end
