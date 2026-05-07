defmodule Prismatic.Observability.Retention do
  @moduledoc """
  Periodic cleanup of `observability_events` rows past their per-level
  retention.

  Runs as a hand-rolled GenServer with a daily timer (default
  03:00 UTC). Avoids Oban dependency to keep the observability
  substrate self-contained.

  ## Per-level retention

      debug:    1 day
      info:     7 days
      notice:   7 days
      warning:  30 days
      error:    90 days
      critical: never deleted
      alert:    never deleted
      emergency: never deleted

  `autoheal_candidate = TRUE` rows are kept for the longer of their
  level retention or `autoheal_retention_days` (default 90).

  ## Chunking

  Deletes happen in `chunk_size` rows at a time (default 5 000) with
  `chunk_pause_ms` (default 100) between batches to keep table locks
  short. `max_runtime_ms` (default 30 minutes) hard-aborts a runaway
  cleanup.

  ## Configuration

      config :prismatic, Prismatic.Observability.Retention,
        enabled: true,
        schedule: :daily_at_03_00_utc,
        chunk_size: 5_000,
        chunk_pause_ms: 100,
        max_runtime_ms: :timer.minutes(30),
        retention_days: %{debug: 1, info: 7, ...},
        autoheal_retention_days: 90
  """

  use GenServer

  import Ecto.Query, only: [from: 2]

  @default_retention %{
    debug: 1,
    info: 7,
    notice: 7,
    warning: 30,
    error: 90,
    critical: nil,
    alert: nil,
    emergency: nil
  }

  @default_chunk_size 5_000
  @default_chunk_pause_ms 100
  @default_max_runtime_ms 30 * 60 * 1_000
  @default_autoheal_days 90

  defstruct enabled: true,
            schedule: :daily_at_03_00_utc,
            retention_days: @default_retention,
            autoheal_retention_days: @default_autoheal_days,
            chunk_size: @default_chunk_size,
            chunk_pause_ms: @default_chunk_pause_ms,
            max_runtime_ms: @default_max_runtime_ms,
            repo: nil,
            last_run_at: nil,
            last_deleted: 0,
            total_deleted: 0,
            errors: 0

  # ---- public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Run the cleanup synchronously now. Used by the mix task and tests."
  @spec run_now(keyword()) :: {:ok, map()}
  def run_now(opts \\ []) do
    GenServer.call(__MODULE__, {:run_now, opts}, :infinity)
  rescue
    _ -> {:error, :not_running}
  end

  @doc "Compute what `run_now/1` WOULD delete without actually deleting."
  @spec dry_run(keyword()) :: {:ok, map()}
  def dry_run(opts \\ []) do
    GenServer.call(__MODULE__, {:dry_run, opts}, :infinity)
  rescue
    _ -> {:error, :not_running}
  end

  @spec stats() :: map()
  def stats do
    case :erlang.whereis(__MODULE__) do
      :undefined -> %{alive: false}
      _ -> GenServer.call(__MODULE__, :stats, 5_000)
    end
  end

  # ---- GenServer

  @impl true
  def init(opts) do
    state = build_state(opts)

    if state.enabled and state.schedule != :disabled do
      schedule_next_run(state.schedule)
    end

    {:ok, state}
  end

  @impl true
  def handle_call({:run_now, opts}, _from, state) do
    {result, new_state} = execute(state, opts, false)
    {:reply, {:ok, result}, new_state}
  end

  def handle_call({:dry_run, opts}, _from, state) do
    {result, _} = execute(state, opts, true)
    {:reply, {:ok, result}, state}
  end

  def handle_call(:stats, _from, state) do
    {:reply,
     %{
       alive: true,
       last_run_at: state.last_run_at,
       last_deleted: state.last_deleted,
       total_deleted: state.total_deleted,
       errors: state.errors
     }, state}
  end

  @impl true
  def handle_info(:run_scheduled, state) do
    {_result, new_state} = execute(state, [], false)
    schedule_next_run(state.schedule)
    {:noreply, new_state}
  end

  def handle_info(_other, state), do: {:noreply, state}

  # ---- execution

  defp execute(state, opts, dry_run?) do
    started = System.monotonic_time(:millisecond)
    levels = Keyword.get(opts, :levels, Map.keys(state.retention_days))

    :telemetry.execute(
      [:prismatic, :observability, :retention, :start],
      %{system_time: System.system_time()},
      %{mode: if(dry_run?, do: :dry_run, else: :auto)}
    )

    {per_level, total} =
      Enum.reduce(levels, {%{}, 0}, fn level, {acc, sum} ->
        case Map.get(state.retention_days, level) do
          nil ->
            {Map.put(acc, level, %{deleted: 0, skipped: :keep_forever}), sum}

          days ->
            n = process_level(state, level, days, dry_run?, started)
            {Map.put(acc, level, %{deleted: n}), sum + n}
        end
      end)

    duration_ms = System.monotonic_time(:millisecond) - started

    :telemetry.execute(
      [:prismatic, :observability, :retention, :stop],
      %{duration_ms: duration_ms, deleted: total},
      %{per_level: per_level}
    )

    new_state =
      if dry_run? do
        state
      else
        %{
          state
          | last_run_at: DateTime.utc_now(),
            last_deleted: total,
            total_deleted: state.total_deleted + total
        }
      end

    {%{deleted: total, per_level: per_level, duration_ms: duration_ms}, new_state}
  end

  defp process_level(state, level, days, dry_run?, started_at) do
    cutoff = DateTime.utc_now() |> DateTime.add(-days * 86_400, :second)
    do_chunked_delete(state, level, cutoff, 0, dry_run?, started_at)
  end

  defp do_chunked_delete(state, level, cutoff, deleted_so_far, dry_run?, started_at) do
    if runtime_exceeded?(state, started_at) do
      log_runtime_abort(state.max_runtime_ms, level)
      deleted_so_far
    else
      handle_chunk_result(
        delete_chunk(state, level, cutoff, dry_run?),
        state,
        level,
        cutoff,
        deleted_so_far,
        dry_run?,
        started_at
      )
    end
  end

  defp runtime_exceeded?(state, started_at) do
    System.monotonic_time(:millisecond) - started_at > state.max_runtime_ms
  end

  defp log_runtime_abort(max_runtime_ms, level) do
    :logger.warning(
      "[observability.retention] hit max_runtime_ms=~p (level=~p), stopping early",
      [max_runtime_ms, level]
    )
  end

  defp handle_chunk_result(
         {:ok, 0},
         _state,
         _level,
         _cutoff,
         deleted_so_far,
         _dry_run?,
         _started_at
       ),
       do: deleted_so_far

  defp handle_chunk_result(
         {:ok, n},
         %{chunk_size: chunk_size},
         _level,
         _cutoff,
         deleted_so_far,
         _dry_run?,
         _started_at
       )
       when n < chunk_size,
       do: deleted_so_far + n

  defp handle_chunk_result({:ok, n}, state, level, cutoff, deleted_so_far, dry_run?, started_at) do
    if state.chunk_pause_ms > 0, do: Process.sleep(state.chunk_pause_ms)
    do_chunked_delete(state, level, cutoff, deleted_so_far + n, dry_run?, started_at)
  end

  defp handle_chunk_result(
         :error,
         _state,
         _level,
         _cutoff,
         deleted_so_far,
         _dry_run?,
         _started_at
       ),
       do: deleted_so_far

  defp delete_chunk(state, level, cutoff, dry_run?) do
    repo = state.repo
    level_str = Atom.to_string(level)
    chunk = state.chunk_size

    if dry_run? do
      n =
        repo.aggregate(
          from(e in "observability_events",
            where:
              e.level == ^level_str and e.timestamp < ^cutoff and e.autoheal_candidate == false
          ),
          :count
        )

      {:ok, min(n || 0, chunk)}
    else
      # Subquery on `id` (the indexed UUID PK) instead of `ctid`. Was
      # using `ctid IN (SELECT ctid FROM ... LIMIT N)` originally, but
      # `ctid` is the PG physical row locator — non-stable across
      # VACUUM and not portable. The `id` btree index handles the
      # `IN` lookup efficiently and survives concurrent writers /
      # autovacuum cleanly.
      query =
        from(e in "observability_events",
          where:
            e.level == ^level_str and
              e.timestamp < ^cutoff and
              e.autoheal_candidate == false and
              fragment(
                "id IN (SELECT id FROM observability_events WHERE level = ? AND timestamp < ? AND autoheal_candidate = FALSE LIMIT ?)",
                ^level_str,
                ^cutoff,
                ^chunk
              )
        )

      case repo.delete_all(query, timeout: 60_000) do
        {n, _} -> {:ok, n}
      end
    end
  rescue
    e ->
      :logger.error("[observability.retention] delete_chunk crashed for ~p: ~p", [
        level,
        Exception.message(e)
      ])

      :error
  end

  # ---- helpers

  defp build_state(opts) do
    cfg = Application.get_env(:prismatic, __MODULE__, [])

    %__MODULE__{
      enabled: Keyword.get(opts, :enabled, Keyword.get(cfg, :enabled, true)),
      schedule: Keyword.get(opts, :schedule, Keyword.get(cfg, :schedule, :daily_at_03_00_utc)),
      retention_days:
        Keyword.get(opts, :retention_days, Keyword.get(cfg, :retention_days, @default_retention)),
      autoheal_retention_days:
        Keyword.get(
          opts,
          :autoheal_retention_days,
          Keyword.get(cfg, :autoheal_retention_days, @default_autoheal_days)
        ),
      chunk_size:
        Keyword.get(opts, :chunk_size, Keyword.get(cfg, :chunk_size, @default_chunk_size)),
      chunk_pause_ms:
        Keyword.get(
          opts,
          :chunk_pause_ms,
          Keyword.get(cfg, :chunk_pause_ms, @default_chunk_pause_ms)
        ),
      max_runtime_ms:
        Keyword.get(
          opts,
          :max_runtime_ms,
          Keyword.get(cfg, :max_runtime_ms, @default_max_runtime_ms)
        ),
      repo: Keyword.get(opts, :repo, Keyword.get(cfg, :repo, Prismatic.Repo))
    }
  end

  defp schedule_next_run(:daily_at_03_00_utc) do
    Process.send_after(self(), :run_scheduled, ms_until_next_03_utc())
  end

  defp schedule_next_run(:hourly), do: Process.send_after(self(), :run_scheduled, 60 * 60 * 1_000)
  defp schedule_next_run(:disabled), do: :ok

  defp schedule_next_run({:every_ms, n}) when is_integer(n),
    do: Process.send_after(self(), :run_scheduled, n)

  defp schedule_next_run(_), do: :ok

  defp ms_until_next_03_utc do
    now = DateTime.utc_now()
    target = %{now | hour: 3, minute: 0, second: 0, microsecond: {0, 0}}

    target =
      if DateTime.compare(target, now) == :gt do
        target
      else
        DateTime.add(target, 86_400, :second)
      end

    DateTime.diff(target, now, :millisecond)
  end
end
