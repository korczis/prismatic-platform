defmodule PrismaticCore.Ingest.Dispatcher do
  @moduledoc """
  GenServer that drains the `ingest_outbox` table into the fan-out pipeline —
  Phase 2B of the unified data triad.

  ## Responsibilities

  1. **LISTEN** on Postgres channel `ingest_outbox` via
     `Postgrex.Notifications` — the trigger installed by the Phase 2A
     migration fires `pg_notify('ingest_outbox', NEW.id::text)` on every
     INSERT, giving sub-second wake-up latency.

  2. **Poll** the outbox every `:poll_interval_ms` (default 5s) as a
     correctness fallback — NOTIFY is best-effort (Postgres may drop
     notifications under pressure) so the poll ensures eventual drain.

  3. **Claim** one pending row at a time via
     `SELECT ... WHERE dispatched_at IS NULL ORDER BY id LIMIT 1 FOR UPDATE
     SKIP LOCKED`, inside a `Repo.transaction/1`. Multiple Dispatcher
     instances (if scaled horizontally) never step on each other.

  4. **Fan out** the hydrated envelope via
     `PrismaticCore.Ingest.Fanout.process/2`.

  5. **Update** the outbox row in the same transaction — either
     `dispatched_at = NOW()` on success, or bump `retry_count`, set
     `last_error`, `last_attempt_at`, and `handler_results` on failure.

  ## Why one row per transaction, not a batch

  The transaction must wrap the fan-out so the lock is held until the
  outcome is written back. Holding a lock on 100 rows for the duration of
  100 fan-outs is high contention. Holding one row for one fan-out (~10-
  100ms) is fine and keeps the logic straightforward. A later phase can
  add batch + `claimed_by` uuid if throughput demands it.

  ## Repo injection (avoiding circular dep)

  `prismatic_core` does not depend on `prismatic`. The Dispatcher reads its
  repo from `Application.get_env(:prismatic_core, :repo, Prismatic.Repo)` —
  the same pattern used by `prismatic_osint_core/tool_run_store.ex` and
  `prismatic_dd/persistence.ex`. Host apps wire it in their config:

      config :prismatic_core, :repo, Prismatic.Repo

  ## Handlers

  The handler list is read once at init from
  `Application.get_env(:prismatic_core, __MODULE__, [])[:handlers]`. Phase
  2C introduces real handlers (DD entity → Kuzu, → Meilisearch, →
  Postgres-projection). For now the Dispatcher compiles and runs with an
  empty handler list (envelopes get marked dispatched with no side effects)
  so tests + boot succeed before the real handlers land.

  ## Not wired into supervision yet

  This module is intentionally NOT in the `prismatic_core` supervision tree
  until Phase 2C, so it never starts on app boot during Phase 2B review. It
  can be started explicitly for smoke tests:

      {:ok, pid} = PrismaticCore.Ingest.Dispatcher.start_link([])
      PrismaticCore.Ingest.Dispatcher.drain_now()
      PrismaticCore.Ingest.Dispatcher.stats()
  """

  use GenServer

  require Logger

  alias PrismaticCore.Ingest.Dlq
  alias PrismaticCore.Ingest.Envelope
  alias PrismaticCore.Ingest.Fanout
  alias PrismaticCore.Ingest.Hydrate
  alias PrismaticCore.Ingest.Outbox.Row

  @channel "ingest_outbox"
  @default_poll_interval_ms 5_000
  @default_reconnect_ms 5_000
  @max_reconnect_ms 30_000

  # --- Public API ---

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Force an immediate drain attempt — bypasses the poll interval.
  Useful after a large batch enqueue or in ops runbooks.
  """
  @spec drain_now() :: :ok
  def drain_now, do: GenServer.cast(__MODULE__, :drain_now)

  @spec stats() :: map()
  def stats, do: GenServer.call(__MODULE__, :stats, 10_000)

  # --- Pure helpers (unit-testable without live Postgres) ---

  @doc """
  Classify a fan-out report.

  * `:success` — the Dispatcher marks the row as dispatched.
  * `{:retry, reason}` — the Dispatcher bumps `retry_count` and records
    the reason as `last_error`. The poll loop will pick the row up again.
  """
  @spec classify_fanout(Fanout.fanout_report()) :: :success | {:retry, binary()}
  def classify_fanout(%{status: :ok}), do: :success

  def classify_fanout(%{status: :aborted, handlers: handlers}) do
    hard_failure =
      Enum.find(handlers, fn h ->
        h.criticality == :hard and not ok_result?(h.result)
      end)

    reason =
      case hard_failure do
        %{name: name, result: result} ->
          "hard handler #{inspect(name)} failed: #{inspect(result)}"

        nil ->
          "fan-out aborted with no identifiable hard failure"
      end

    {:retry, reason}
  end

  defp ok_result?(:ok), do: true
  defp ok_result?(:degraded), do: true
  defp ok_result?(_), do: false

  @doc """
  Build the attrs map used to UPDATE an outbox row after fan-out.

  Accepts the current `retry_count` from the row so the caller doesn't have
  to fetch the row again just to increment it.
  """
  @spec update_attrs(
          :success | {:retry, binary()},
          non_neg_integer(),
          Fanout.fanout_report(),
          DateTime.t()
        ) :: map()
  def update_attrs(:success, _current_retries, report, now) do
    %{
      dispatched_at: now,
      last_attempt_at: now,
      last_error: nil,
      handler_results: handler_results_as_jsonb(report)
    }
  end

  def update_attrs({:retry, reason}, current_retries, report, now) do
    %{
      retry_count: current_retries + 1,
      last_attempt_at: now,
      last_error: reason,
      handler_results: handler_results_as_jsonb(report)
    }
  end

  @doc """
  Serialize a fan-out report's handlers list into a JSONB-safe map for the
  `handler_results` column. Atom names and result tuples become strings so
  the outbox row can store them without reflection tricks on read-back.
  """
  @spec handler_results_as_jsonb(Fanout.fanout_report()) :: map()
  def handler_results_as_jsonb(%{handlers: handlers}) do
    %{
      "handlers" =>
        Enum.map(handlers, fn h ->
          %{
            "name" => to_string(h.name),
            "criticality" => to_string(h.criticality),
            "result" => inspect(h.result)
          }
        end)
    }
  end

  # --- GenServer callbacks ---

  @impl GenServer
  def init(opts) do
    config = build_config(opts)

    state = %{
      config: config,
      conn: nil,
      conn_ref: nil,
      reconnect_ms: @default_reconnect_ms,
      processed_count: 0,
      failed_count: 0,
      last_drained_at: nil
    }

    {:ok, state, {:continue, :connect}}
  end

  @impl GenServer
  def handle_continue(:connect, state) do
    state = do_connect(state)
    schedule_poll(state.config.poll_interval_ms)
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:poll, state) do
    state = drain(state)
    schedule_poll(state.config.poll_interval_ms)
    {:noreply, state}
  end

  @impl GenServer
  def handle_info({:notification, _conn_pid, _ref, @channel, _payload}, state) do
    # Fire-and-forget: the poll will catch stragglers, so a single drain
    # cycle is enough here. We don't read the payload id — claim semantics
    # handle "row already taken" transparently via FOR UPDATE SKIP LOCKED.
    {:noreply, drain(state)}
  end

  @impl GenServer
  def handle_info({:DOWN, ref, :process, _pid, reason}, %{conn_ref: ref} = state) do
    Logger.warning("Ingest Dispatcher notification connection lost: #{inspect(reason)}")
    Process.send_after(self(), :reconnect, state.reconnect_ms)
    {:noreply, %{state | conn: nil, conn_ref: nil}}
  end

  @impl GenServer
  def handle_info(:reconnect, state) do
    case connect_notifications(state.config) do
      {:ok, conn, conn_ref} ->
        Logger.info("Ingest Dispatcher reconnected to notifications")
        {:noreply, %{state | conn: conn, conn_ref: conn_ref, reconnect_ms: @default_reconnect_ms}}

      {:error, reason} ->
        next_ms = min(state.reconnect_ms * 2, @max_reconnect_ms)
        Logger.warning("Ingest Dispatcher reconnect failed (#{inspect(reason)}), retry in #{next_ms}ms")
        Process.send_after(self(), :reconnect, next_ms)
        {:noreply, %{state | reconnect_ms: next_ms}}
    end
  end

  @impl GenServer
  def handle_info(_msg, state), do: {:noreply, state}

  @impl GenServer
  def handle_cast(:drain_now, state), do: {:noreply, drain(state)}

  @impl GenServer
  def handle_call(:stats, _from, state) do
    stats = %{
      processed_count: state.processed_count,
      failed_count: state.failed_count,
      last_drained_at: state.last_drained_at,
      connected: is_pid(state.conn) and Process.alive?(state.conn)
    }

    {:reply, stats, state}
  end

  # --- internal drain machinery ---

  defp do_connect(state) do
    case connect_notifications(state.config) do
      {:ok, conn, conn_ref} ->
        Logger.info("Ingest Dispatcher listening on channel=#{@channel}")
        %{state | conn: conn, conn_ref: conn_ref}

      {:error, reason} ->
        Logger.warning("Ingest Dispatcher initial connect failed: #{inspect(reason)}")
        Process.send_after(self(), :reconnect, state.reconnect_ms)
        state
    end
  end

  defp connect_notifications(%{repo: repo}) do
    db_config = repo.config()

    opts =
      [
        hostname: Keyword.get(db_config, :hostname),
        database: Keyword.get(db_config, :database),
        username: Keyword.get(db_config, :username),
        password: Keyword.get(db_config, :password),
        port: Keyword.get(db_config, :port, 5432)
      ]
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)

    case Postgrex.Notifications.start_link(opts) do
      {:ok, conn} ->
        ref = Process.monitor(conn)
        Postgrex.Notifications.listen(conn, @channel)
        {:ok, conn, ref}

      error ->
        error
    end
  end

  # Drain loop: process rows one at a time until no more pending.
  defp drain(state) do
    case claim_and_dispatch_one(state.config) do
      :empty ->
        %{state | last_drained_at: now()}

      :ok ->
        drain(%{state | processed_count: state.processed_count + 1})

      :failed ->
        drain(%{state | failed_count: state.failed_count + 1})
    end
  end

  # Returns :empty | :ok | :failed.
  defp claim_and_dispatch_one(%{repo: repo, handlers: handlers, fanout_timeout_ms: timeout}) do
    repo.transaction(fn ->
      case claim_next_row(repo) do
        nil ->
          :empty

        row ->
          process_claimed_row(repo, row, handlers, timeout)
      end
    end)
    |> case do
      {:ok, result} -> result
      {:error, reason} -> log_and_fail(reason)
    end
  end

  defp claim_next_row(repo) do
    sql = """
    SELECT id, envelope, retry_count
    FROM ingest_outbox
    WHERE dispatched_at IS NULL
    ORDER BY id ASC
    LIMIT 1
    FOR UPDATE SKIP LOCKED
    """

    case Ecto.Adapters.SQL.query!(repo, sql, []) do
      %{rows: []} ->
        nil

      %{rows: [[id, envelope_jsonb, retry_count]]} ->
        %{id: id, envelope_jsonb: envelope_jsonb, retry_count: retry_count}
    end
  end

  defp process_claimed_row(repo, row, handlers, timeout) do
    with {:ok, envelope} <- Hydrate.from_jsonb(row.envelope_jsonb),
         {:ok, report} <- run_fanout(envelope, handlers, timeout) do
      verdict = classify_fanout(report)
      handle_verdict(verdict, repo, row, report)
    else
      {:error, hydrate_or_fanout_error} ->
        fake_report = %{
          envelope_id: envelope_id_from_jsonb(row.envelope_jsonb),
          status: :aborted,
          handlers: [],
          duration_us: 0
        }

        reason = "pre-fanout error: #{inspect(hydrate_or_fanout_error)}"
        handle_verdict({:retry, reason}, repo, row, fake_report)
    end
  end

  defp envelope_id_from_jsonb(%{"id" => id}) when is_binary(id), do: id
  defp envelope_id_from_jsonb(_), do: "unknown"

  # Route the verdict to success (mark dispatched), retry (bump counter), or
  # DLQ (when retry_count + 1 > max_retries). The DLQ branch runs a nested
  # transaction — Ecto implements this via savepoints, so the outer claim
  # transaction still sees the row-lock semantics it expects.
  defp handle_verdict(:success, repo, row, report) do
    attrs = update_attrs(:success, row.retry_count, report, now())
    apply_update(repo, row.id, attrs)
    :ok
  end

  defp handle_verdict({:retry, reason} = verdict, repo, row, report) do
    if dlq_exhausted?(row) do
      move_to_dlq(repo, row, reason, report)
    else
      attrs = update_attrs(verdict, row.retry_count, report, now())
      apply_update(repo, row.id, attrs)
      :failed
    end
  end

  defp dlq_exhausted?(%{retry_count: current}) do
    Dlq.exhausted?(%Row{retry_count: current})
  end

  # Load the full Outbox.Row struct so we can hand it to Dlq.move_to_dlq/3.
  # The row is already FOR UPDATE-locked by the outer claim transaction; this
  # is a safe read under the same lock.
  defp move_to_dlq(repo, claimed_row, reason, report) do
    case repo.get(Row, claimed_row.id) do
      nil ->
        # Row vanished mid-transaction — shouldn't happen under FOR UPDATE,
        # but fail loudly rather than silently.
        Logger.error("Ingest Dispatcher: outbox row #{claimed_row.id} vanished before DLQ move")
        :failed

      %Row{} = full_row ->
        # Attach the current fanout handler_results for audit.
        full_row = %{full_row | handler_results: handler_results_as_jsonb(report)}

        case Dlq.move_to_dlq(full_row, reason, repo: repo) do
          {:ok, _dlq_record} ->
            :failed

          {:error, step, err, _} ->
            Logger.error("Ingest Dispatcher DLQ move failed at #{inspect(step)}: #{inspect(err)}")
            :failed
        end
    end
  end

  defp run_fanout(%Envelope{} = envelope, handlers, timeout) do
    case handlers do
      [] ->
        # No handlers configured yet (Phase 2B boot state) — treat as
        # success so the envelope drains instead of spinning forever.
        {:ok,
         %{
           envelope_id: envelope.id,
           status: :ok,
           handlers: [],
           duration_us: 0
         }}

      real_handlers ->
        {_tag, report} = Fanout.process(envelope, handlers: real_handlers, timeout: timeout)
        {:ok, report}
    end
  end

  defp apply_update(repo, row_id, attrs) do
    # Build SET clause dynamically so we only touch the fields we set (keeps
    # partial updates clean in the audit log).
    {assignments, values, _idx} =
      Enum.reduce(attrs, {[], [], 1}, fn {k, v}, {as, vs, i} ->
        {[~s("#{k}" = $#{i}) | as], [v | vs], i + 1}
      end)

    set_clause = assignments |> Enum.reverse() |> Enum.join(", ")
    params = Enum.reverse(values) ++ [row_id]
    id_placeholder = "$#{length(params)}"

    sql = """
    UPDATE ingest_outbox
    SET #{set_clause}
    WHERE id = #{id_placeholder}
      AND dispatched_at IS NULL
    """

    Ecto.Adapters.SQL.query!(repo, sql, params)
    :ok
  end

  defp log_and_fail(reason) do
    Logger.error("Ingest Dispatcher transaction failed: #{inspect(reason)}")
    :failed
  end

  defp schedule_poll(interval_ms) do
    Process.send_after(self(), :poll, interval_ms)
  end

  defp now, do: DateTime.utc_now() |> DateTime.truncate(:microsecond)

  # --- config ---

  defp build_config(opts) do
    repo =
      Keyword.get(opts, :repo) ||
        Application.get_env(:prismatic_core, :repo) ||
        default_repo()

    app_config = Application.get_env(:prismatic_core, __MODULE__, [])

    %{
      repo: repo,
      handlers: Keyword.get(opts, :handlers, Keyword.get(app_config, :handlers, [])),
      poll_interval_ms:
        Keyword.get(opts, :poll_interval_ms, Keyword.get(app_config, :poll_interval_ms, @default_poll_interval_ms)),
      fanout_timeout_ms:
        Keyword.get(opts, :fanout_timeout_ms, Keyword.get(app_config, :fanout_timeout_ms, :timer.seconds(30)))
    }
  end

  # Fall back to Prismatic.Repo lazily so prismatic_core doesn't have a
  # compile-time reference to an app it must not depend on. Host apps
  # always wire `:repo` via config; this only fires in tests that pass it
  # explicitly via opts.
  defp default_repo do
    case Code.ensure_loaded(Prismatic.Repo) do
      {:module, mod} -> mod
      _ -> nil
    end
  end
end
