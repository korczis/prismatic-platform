defmodule Prismatic.Observability.Sampler do
  @moduledoc """
  Per-fingerprint rate limiter for the observability event stream.

  Inserted in `LoggerHandler.log/2` between `EventNormalizer.normalize/4`
  and `Writer.enqueue/1`. Pure ETS read on the hot path — never a
  GenServer.call — so it never serializes the log pipeline.

  ## Strategy

    * Track each `fingerprint` in an ETS table with a count + window
      timestamp.
    * Allow the **first `sample_after`** occurrences in the window
      unconditionally.
    * **Sample 1-in-`sample_rate`** thereafter.
    * **Hard cap** at `max_per_window` — beyond which we drop everything.
    * **Never sample** `:critical | :alert | :emergency`.
    * **Never drop** events without a fingerprint.

  Defaults are tuned so genuinely-new errors are never suppressed —
  the first 100 of any error-level fingerprint pass at full rate.

  ## Configuration

      config :prismatic, Prismatic.Observability.Sampler,
        enabled: true,
        window_ms: 60_000,
        eviction_ms: 3_600_000,
        max_tracked_fingerprints: 50_000,
        levels: %{
          warning: %{sample_after: 100, sample_rate: 10, max_per_window: 1_000_000},
          error:   %{sample_after: 100, sample_rate: 10, max_per_window: 1_000_000},
          critical: :never_sample, alert: :never_sample, emergency: :never_sample
        }
  """

  use GenServer

  alias Prismatic.Observability.LogEvent
  alias PrismaticCore.Utils.EtsInfo

  @table :prismatic_observability_sampler
  @default_window_ms 60_000
  @default_eviction_ms 3_600_000
  @default_max_tracked 50_000
  @broom_interval_ms 60_000

  @default_levels %{
    debug: %{sample_after: 10, sample_rate: 100, max_per_window: 1_000_000},
    info: %{sample_after: 50, sample_rate: 50, max_per_window: 1_000_000},
    notice: %{sample_after: 50, sample_rate: 25, max_per_window: 1_000_000},
    warning: %{sample_after: 100, sample_rate: 10, max_per_window: 1_000_000},
    error: %{sample_after: 100, sample_rate: 10, max_per_window: 1_000_000},
    critical: :never_sample,
    alert: :never_sample,
    emergency: :never_sample
  }

  defstruct enabled: true,
            window_ms: @default_window_ms,
            eviction_ms: @default_eviction_ms,
            max_tracked: @default_max_tracked,
            levels: @default_levels,
            dropped_total: 0,
            evicted_total: 0

  # ---- public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Hot-path decision: should this `LogEvent` be persisted?

  Pure ETS read + atomic counter increment. Returns `true` if the
  Sampler is disabled, the table is missing, or the level is
  exempted — fail-open to never lose real signal.
  """
  @spec should_persist?(LogEvent.t()) :: boolean()
  def should_persist?(%LogEvent{} = event) do
    config = read_runtime_config()

    cond do
      not config.enabled -> true
      level_exempt?(event.level, config.levels) -> true
      is_nil(event.fingerprint) -> true
      true -> sample_decision(event, config)
    end
  rescue
    _ -> true
  catch
    _, _ -> true
  end

  def should_persist?(_), do: true

  @doc """
  Stats for monitoring — count of tracked fingerprints, total drops/evictions.

  `tracked_fingerprints` is `nil` when the tracking table does not exist (the
  sampler is disabled, or not running): nothing was counted, so no count is
  reported. When the sampler is not running, `dropped_total` and `evicted_total`
  are `nil` for the same reason (they live in its state). Before #2110 these
  cases answered a fabricated `0` (or `:undefined` on a race). Only tests call
  this function; a consumer must match `nil` before comparing (`nil >= n` is
  true in term order).
  """
  @spec stats() :: map()
  def stats do
    case :erlang.whereis(__MODULE__) do
      :undefined ->
        # Not running: nothing was counted, so no count (and no totals) is reported.
        %{tracked_fingerprints: nil, dropped_total: nil, evicted_total: nil, alive: false}

      _pid ->
        GenServer.call(__MODULE__, :stats, 5_000)
    end
  end

  @doc "Reset all tracked fingerprints. Test helper."
  @spec reset() :: :ok
  def reset do
    case :erlang.whereis(__MODULE__) do
      :undefined -> :ok
      _ -> GenServer.call(__MODULE__, :reset, 5_000)
    end
  end

  # ---- GenServer

  @impl true
  def init(opts) do
    config = build_state(opts)

    if config.enabled do
      ensure_table()
      schedule_broom()
    end

    {:ok, config}
  end

  @impl true
  def handle_info(:broom, %__MODULE__{enabled: true} = state) do
    evicted = run_broom(state)
    schedule_broom()
    {:noreply, %{state | evicted_total: state.evicted_total + evicted}}
  end

  def handle_info(_other, state), do: {:noreply, state}

  @impl true
  def handle_call(:stats, _from, state) do
    # A disabled sampler never creates the table. That used to read as 0 tracked
    # fingerprints (and a table vanishing mid-call as :undefined); both are
    # "not measured", which is nil.
    tracked = EtsInfo.size_or(@table, nil)

    {:reply,
     %{
       tracked_fingerprints: tracked,
       dropped_total: state.dropped_total,
       evicted_total: state.evicted_total,
       alive: true
     }, state}
  end

  def handle_call(:reset, _from, state) do
    if :ets.whereis(@table) != :undefined do
      :ets.delete_all_objects(@table)
    end

    {:reply, :ok, %{state | dropped_total: 0, evicted_total: 0}}
  end

  # ---- private

  defp build_state(opts) do
    cfg = Application.get_env(:prismatic, __MODULE__, [])

    %__MODULE__{
      enabled: Keyword.get(opts, :enabled, Keyword.get(cfg, :enabled, true)),
      window_ms: Keyword.get(opts, :window_ms, Keyword.get(cfg, :window_ms, @default_window_ms)),
      eviction_ms:
        Keyword.get(opts, :eviction_ms, Keyword.get(cfg, :eviction_ms, @default_eviction_ms)),
      max_tracked:
        Keyword.get(
          opts,
          :max_tracked_fingerprints,
          Keyword.get(cfg, :max_tracked_fingerprints, @default_max_tracked)
        ),
      levels: Keyword.get(opts, :levels, Keyword.get(cfg, :levels, @default_levels))
    }
  end

  defp ensure_table do
    case :ets.whereis(@table) do
      :undefined ->
        :ets.new(@table, [
          :set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true,
          decentralized_counters: true
        ])

      _ ->
        :ok
    end
  end

  defp schedule_broom do
    Process.send_after(self(), :broom, @broom_interval_ms)
  end

  defp run_broom(state) do
    case :ets.whereis(@table) do
      :undefined ->
        0

      _ ->
        cutoff = System.system_time(:millisecond) - state.eviction_ms

        evicted_ttl = evict_by_ttl(cutoff)
        evicted_overflow = evict_overflow(state.max_tracked)
        evicted_ttl + evicted_overflow
    end
  rescue
    _ -> 0
  end

  defp evict_by_ttl(cutoff) do
    match_spec = [{{:_, :_, :_, :"$1"}, [{:<, :"$1", cutoff}], [true]}]
    :ets.select_delete(@table, match_spec)
  rescue
    _ -> 0
  end

  defp evict_overflow(max_tracked) do
    # No table means nothing to evict. :undefined compared greater than any limit
    # and went on to `size - max_tracked`.
    size = EtsInfo.size_or(@table, 0)

    if size > max_tracked do
      excess = size - max_tracked

      sorted =
        @table
        |> :ets.tab2list()
        |> Enum.sort_by(fn {_k, _c, _ws, last} -> last end)
        |> Enum.take(excess)

      Enum.each(sorted, fn {k, _, _, _} -> :ets.delete(@table, k) end)
      length(sorted)
    else
      0
    end
  rescue
    _ -> 0
  end

  defp read_runtime_config do
    cfg = Application.get_env(:prismatic, __MODULE__, [])

    %{
      enabled: Keyword.get(cfg, :enabled, true),
      levels: Keyword.get(cfg, :levels, @default_levels),
      window_ms: Keyword.get(cfg, :window_ms, @default_window_ms)
    }
  end

  defp level_exempt?(level, levels) do
    case Map.get(levels, level) do
      :never_sample -> true
      _ -> false
    end
  end

  defp sample_decision(%LogEvent{fingerprint: fp, level: level}, config) do
    case Map.get(config.levels, level) do
      nil ->
        true

      %{sample_after: after_n, sample_rate: rate, max_per_window: max_n} ->
        now_ms = System.system_time(:millisecond)
        window_start = now_ms - config.window_ms

        case :ets.whereis(@table) do
          :undefined ->
            true

          _ ->
            count = increment_count(fp, now_ms, window_start)
            decide(count, after_n, rate, max_n)
        end

      _ ->
        true
    end
  end

  defp increment_count(fp, now_ms, window_start) do
    # Atomic upsert path: `:ets.update_counter/4` with a default
    # tuple atomically inserts-if-missing AND increments. Replaces a
    # racy lookup→insert_new→return 1 pattern that under-counted on
    # first-burst (all concurrent first callers saw `[]`, both ran
    # `insert_new` (one lost), both returned 1 — sampler never
    # tripped). Code review 2026-05-07.
    #
    # Window expiry is detected first via a non-mutating peek; if the
    # entry is older than the window we reset to 1 in a separate
    # `:ets.insert/2` (which IS atomic per-key, just not part of the
    # increment).
    case :ets.lookup(@table, fp) do
      [{^fp, _count, ws, _last}] when ws < window_start ->
        :ets.insert(@table, {fp, 1, now_ms, now_ms})
        1

      _ ->
        atomic_counter_with_default(fp, now_ms)
    end
  rescue
    _ -> 1
  end

  # `update_counter/4` with a `{key, default}` tuple form atomically
  # inserts the default if the key is absent, then applies the
  # `update_op` list. Position 2 is the count (incremented by 1);
  # position 4 is `last_seen_ms` (replaced with `now_ms` via
  # `{pos, increment, threshold, set_value}` — increment by 0,
  # threshold 0, then SET to `now_ms`). The default tuple is also
  # `{fp, 0, now_ms, now_ms}` so the immediate increment yields a
  # final count of 1 for a fresh fingerprint.
  defp atomic_counter_with_default(fp, now_ms) do
    default = {fp, 0, now_ms, now_ms}
    update_ops = [{2, 1}, {4, 0, 0, now_ms}]

    case :ets.update_counter(@table, fp, update_ops, default) do
      [count, _last] -> count
      count when is_integer(count) -> count
    end
  end

  defp decide(count, after_n, _rate, _max_n) when count <= after_n, do: true
  defp decide(count, _after_n, _rate, max_n) when count > max_n, do: false
  defp decide(count, _after_n, rate, _max_n), do: rem(count, rate) == 0
end
