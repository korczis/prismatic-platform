# Why: ZERO/OTEL — silent crash loops degrade beam scheduler before any single
# crash looks fatal. PatternTracker (in prismatic core) tracks per-fingerprint
# error history but does not enforce a velocity gate. CrashLoopDetector adds
# the missing layer: when the same fingerprint exceeds `:threshold` occurrences
# inside `:window_ms`, fire a throttled alert (telemetry + log + PubSub) so the
# /admin/error-feed and AlertManager pipeline can react before cascade failure.
defmodule PrismaticTelemetry.CrashLoopDetector do
  @moduledoc """
  Detects high-velocity crash patterns by sliding-window counting per fingerprint.

  Subscribes to the platform `"errors"` PubSub topic (same source the
  /admin/error-feed LiveView consumes). Each event yields a fingerprint
  `{module, reason_prefix}`; counts within the rolling `:window_ms` are kept
  in-memory. When count ≥ `:threshold`, an alert is emitted at most once per
  `:cooldown_ms` per fingerprint.

  ## Configuration

      config :prismatic_telemetry, PrismaticTelemetry.CrashLoopDetector,
        threshold: 10,            # events per window
        window_ms: 60_000,        # 60s rolling window
        cooldown_ms: 60_000,      # alert at most once per minute / fingerprint
        max_fingerprints: 1024,   # bounded memory footprint
        pubsub: Prismatic.PubSub  # PubSub server name

  ## Telemetry event

      [:prismatic, :crash_loop, :detected]
        measurements: %{count: integer}
        metadata: %{module, reason, count, window_ms, threshold, severity}

  ## PubSub broadcast

      topic: "crash_loops"
      message: {:crash_loop, metadata_map}
  """

  use GenServer
  require Logger

  @type fingerprint :: {module :: String.t(), reason :: term()}

  @pubsub_topic "errors"
  @broadcast_topic "crash_loops"
  @telemetry_event [:prismatic, :crash_loop, :detected]

  @default_threshold 10
  @default_window_ms 60_000
  @default_cooldown_ms 60_000
  @default_max_fingerprints 1024
  @default_pubsub Prismatic.PubSub

  # ── Client API ──────────────────────────────────────────────────────

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc "Returns current detector state: thresholds + hottest fingerprints."
  @spec summary(GenServer.server()) :: map()
  def summary(server \\ __MODULE__), do: GenServer.call(server, :summary)

  @doc "Manually feed an event (mostly for tests)."
  @spec record(GenServer.server(), map()) :: :ok
  def record(server \\ __MODULE__, payload) when is_map(payload),
    do: GenServer.cast(server, {:record, payload})

  @doc "Drop all tracked state. Mostly for tests."
  @spec reset(GenServer.server()) :: :ok
  def reset(server \\ __MODULE__), do: GenServer.call(server, :reset)

  # ── GenServer ───────────────────────────────────────────────────────

  @impl true
  def init(opts) do
    cfg = Application.get_env(:prismatic_telemetry, __MODULE__, [])

    state = %{
      threshold: opt(opts, cfg, :threshold, @default_threshold),
      window_ms: opt(opts, cfg, :window_ms, @default_window_ms),
      cooldown_ms: opt(opts, cfg, :cooldown_ms, @default_cooldown_ms),
      max_fingerprints: opt(opts, cfg, :max_fingerprints, @default_max_fingerprints),
      pubsub: opt(opts, cfg, :pubsub, @default_pubsub),
      timestamps: %{},
      last_alerts: %{}
    }

    safe_subscribe(state.pubsub)

    {:ok, state}
  end

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{event: "new_error", payload: payload}, state)
      when is_map(payload) do
    {:noreply, ingest(state, payload)}
  end

  def handle_info({:errors, payload}, state) when is_map(payload) do
    {:noreply, ingest(state, payload)}
  end

  def handle_info(_other, state), do: {:noreply, state}

  @impl true
  def handle_cast({:record, payload}, state), do: {:noreply, ingest(state, payload)}

  @impl true
  def handle_call(:summary, _from, state) do
    summary = %{
      threshold: state.threshold,
      window_ms: state.window_ms,
      cooldown_ms: state.cooldown_ms,
      tracked_fingerprints: map_size(state.timestamps),
      cooled_down: map_size(state.last_alerts),
      hot_fingerprints: hot_fingerprints(state, 10)
    }

    {:reply, summary, state}
  end

  def handle_call(:reset, _from, state) do
    {:reply, :ok, %{state | timestamps: %{}, last_alerts: %{}}}
  end

  # ── Internals ───────────────────────────────────────────────────────

  defp ingest(state, payload) do
    case fingerprint(payload) do
      nil -> state
      fp -> track(state, fp)
    end
  end

  defp fingerprint(payload) do
    module = Map.get(payload, :module) || Map.get(payload, "module")
    reason =
      Map.get(payload, :reason) ||
        Map.get(payload, "reason") ||
        Map.get(payload, :message) ||
        Map.get(payload, "message")

    case {to_safe_string(module), reason_prefix(reason)} do
      {"", ""} -> nil
      {"", reason_p} -> {"<unknown>", reason_p}
      {mod, reason_p} -> {mod, reason_p}
    end
  end

  defp track(state, fp) do
    now = System.monotonic_time(:millisecond)
    cutoff = now - state.window_ms

    existing = Map.get(state.timestamps, fp, :queue.new())
    queue = drop_older(:queue.in(now, existing), cutoff)

    state = %{state | timestamps: state.timestamps |> Map.put(fp, queue) |> evict(state.max_fingerprints)}

    case :queue.len(queue) do
      count when count >= state.threshold -> maybe_alert(state, fp, count, now)
      _ -> state
    end
  end

  defp drop_older(queue, cutoff) do
    case :queue.peek(queue) do
      {:value, ts} when ts < cutoff ->
        {_, rest} = :queue.out(queue)
        drop_older(rest, cutoff)

      _ ->
        queue
    end
  end

  defp maybe_alert(state, fp, count, now) do
    # Why: System.monotonic_time/1 may return negative values on some BEAM
    # builds, so a `now - 0 < cooldown_ms` comparison would always silence
    # the very first alert. Use a `nil` sentinel for "never alerted yet".
    case Map.get(state.last_alerts, fp) do
      nil ->
        emit_alert(state, fp, count)
        %{state | last_alerts: Map.put(state.last_alerts, fp, now)}

      last_at when now - last_at >= state.cooldown_ms ->
        emit_alert(state, fp, count)
        %{state | last_alerts: Map.put(state.last_alerts, fp, now)}

      _last_at ->
        state
    end
  end

  defp emit_alert(state, {mod, reason} = fp, count) do
    severity = if count >= state.threshold * 2, do: :critical, else: :warning

    metadata = %{
      fingerprint: fp,
      module: mod,
      reason: reason,
      count: count,
      window_ms: state.window_ms,
      threshold: state.threshold,
      severity: severity
    }

    # Logger metadata must be JSON-encodable for the platform formatter — pass
    # only flat scalars (the tuple `fingerprint` lives on the telemetry event).
    Logger.warning(
      "[CrashLoopDetector] #{severity} loop: #{mod} #{count}× in #{div(state.window_ms, 1000)}s reason=#{inspect(reason)}",
      crash_loop_module: mod,
      crash_loop_count: count,
      crash_loop_severity: severity,
      crash_loop_window_ms: state.window_ms
    )

    :telemetry.execute(@telemetry_event, %{count: count}, metadata)
    safe_broadcast(state.pubsub, {:crash_loop, metadata})
    :ok
  end

  defp hot_fingerprints(state, n) do
    state.timestamps
    |> Enum.map(fn {fp, q} -> %{fingerprint: fp, count: :queue.len(q)} end)
    |> Enum.sort_by(& &1.count, :desc)
    |> Enum.take(n)
  end

  # Bounded-memory eviction: when over capacity, drop fingerprints with the
  # oldest most-recent event (least likely to fire again soon).
  defp evict(timestamps, max) when map_size(timestamps) > max do
    timestamps
    |> Enum.sort_by(fn {_fp, q} ->
      case :queue.peek_r(q) do
        {:value, ts} -> ts
        :empty -> 0
      end
    end)
    |> Enum.drop(map_size(timestamps) - max)
    |> Map.new()
  end

  defp evict(timestamps, _max), do: timestamps

  # ── Helpers ─────────────────────────────────────────────────────────

  defp opt(opts, cfg, key, default) do
    Keyword.get(opts, key, Keyword.get(cfg, key, default))
  end

  defp to_safe_string(nil), do: ""
  defp to_safe_string(s) when is_binary(s), do: s
  defp to_safe_string(other), do: inspect(other, limit: 5)

  defp reason_prefix(nil), do: ""
  defp reason_prefix(s) when is_binary(s), do: String.slice(s, 0, 80)
  defp reason_prefix(other), do: other |> inspect(limit: 5) |> String.slice(0, 80)

  defp safe_subscribe(pubsub) do
    if Process.whereis(pubsub) do
      # ZERO:RESCUE_OK - Telemetry subscribe must never crash the detector
      try do
        Phoenix.PubSub.subscribe(pubsub, @pubsub_topic)
      rescue
        _ -> :ok
      catch
        _, _ -> :ok
      end
    else
      :ok
    end
  end

  defp safe_broadcast(pubsub, msg) do
    if Process.whereis(pubsub) do
      # ZERO:RESCUE_OK - Telemetry broadcast must never crash the detector
      try do
        Phoenix.PubSub.broadcast(pubsub, @broadcast_topic, msg)
      rescue
        _ -> :ok
      catch
        _, _ -> :ok
      end
    else
      :ok
    end
  end
end
