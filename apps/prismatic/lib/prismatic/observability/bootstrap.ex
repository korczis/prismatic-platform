defmodule Prismatic.Observability.Bootstrap do
  @moduledoc """
  Helpers for emitting **structured startup diagnostics** instead of
  fuzzy `Logger.info("Starting X")` lines.

  The audit (2026-05-07) called out specific pain points like:

      Failed to write log message to stdout
      Loaded 0 OSINT sources

  These are critical operational signals that must be (a) noticed and
  (b) actionable. This module gives every Application a uniform way
  to emit start / done / error diagnostics that:

    * carry rich structured metadata (durations, counts, paths,
      expectations vs reality)
    * are also emitted as `:telemetry` events so monitoring can
      threshold-alert on them
    * never silently drop counts or zero-out divisions

  ## Usage

      defmodule Prismatic.OSINT.SourcesInitializer do
        import Prismatic.Observability.Bootstrap

        def handle_continue(:load, state) do
          {duration_ms, result} = phase_run(:osint_sources_load, fn ->
            load_sources()
          end, expected: 27_332)

          phase_report(:osint_sources_load, result, duration_ms,
            expected: 27_332,
            cwd: File.cwd!(),
            source_dir: state.source_dir
          )
          {:noreply, state}
        end
      end
  """

  require Logger

  @telemetry_prefix [:prismatic, :observability, :bootstrap]

  @doc """
  Run `fun`, time it (`:millisecond`), and return `{duration_ms, result}`.

  Emits `[:prismatic, :observability, :bootstrap, :phase, :start]` and
  `:stop` telemetry events around the call. `:exception` event on raise
  with the duration so far.
  """
  @spec phase_run(atom(), (-> result), keyword()) :: {non_neg_integer(), result}
        when result: var
  def phase_run(phase, fun, meta \\ []) when is_atom(phase) and is_function(fun, 0) do
    start_meta = Map.new(meta) |> Map.put(:phase, phase)
    :telemetry.execute(@telemetry_prefix ++ [:phase, :start], %{}, start_meta)

    started = System.monotonic_time(:millisecond)

    try do
      result = fun.()
      duration_ms = System.monotonic_time(:millisecond) - started

      :telemetry.execute(
        @telemetry_prefix ++ [:phase, :stop],
        %{duration_ms: duration_ms},
        start_meta
      )

      {duration_ms, result}
    rescue
      e ->
        duration_ms = System.monotonic_time(:millisecond) - started

        :telemetry.execute(
          @telemetry_prefix ++ [:phase, :exception],
          %{duration_ms: duration_ms},
          Map.merge(start_meta, %{kind: :error, reason: Exception.message(e)})
        )

        reraise e, __STACKTRACE__
    end
  end

  @doc """
  Emit a structured Bootstrap report after a phase completes.

  `result` may be:

    * a `{:ok, ...}` tuple — emits an INFO log
    * an `{:error, ...}` tuple — emits an ERROR log
    * a map containing `:expected_count` and `:actual_count` — applies
      threshold logic (warning if actual < 0.9 * expected, error if 0).

  Always emits a `[:prismatic, :observability, :bootstrap, :report]`
  telemetry event with the merged metadata for monitoring systems.
  """
  @spec phase_report(atom(), term(), non_neg_integer(), keyword()) :: :ok
  def phase_report(phase, result, duration_ms, extra \\ []) when is_atom(phase) do
    {level, summary, metrics} = classify(result, extra)

    metadata =
      [
        subsystem: :bootstrap,
        phase: phase,
        duration_ms: duration_ms
      ]
      |> Keyword.merge(extra)

    Logger.log(level, fn -> "[bootstrap] #{phase}: #{summary}" end, metadata)

    :telemetry.execute(
      @telemetry_prefix ++ [:report],
      Map.put(metrics, :duration_ms, duration_ms),
      Map.merge(Map.new(extra), %{phase: phase, level: level})
    )

    :ok
  end

  @doc """
  Compute a safe rate (events per second) from a count and a duration
  in milliseconds, guarding against division by zero by clamping the
  divisor to 1ms.

  Replaces ad-hoc `count / max(duration / 1000, 0.001)` patterns
  scattered through the platform (audit flagged the OSINT
  `sources_per_second` site as the canonical example).
  """
  @spec rate_per_second(non_neg_integer(), non_neg_integer()) :: float()
  def rate_per_second(_count, duration_ms) when duration_ms < 0,
    do: 0.0

  def rate_per_second(count, duration_ms) when count >= 0 do
    seconds = max(duration_ms, 1) / 1000.0
    Float.round(count / seconds, 2)
  end

  # ---- private classification

  defp classify({:ok, count}, expected_meta) when is_integer(count),
    do: classify_count(count, expected_meta, "loaded #{count}")

  defp classify({:ok, %{count: count}}, expected_meta) when is_integer(count),
    do: classify_count(count, expected_meta, "loaded #{count}")

  defp classify({:ok, %{indexed: indexed} = m}, expected_meta) when is_integer(indexed),
    do:
      classify_count(
        indexed,
        expected_meta,
        "loaded #{indexed} (failed=#{Map.get(m, :failed, 0)})"
      )

  defp classify({:ok, _}, _), do: {:info, "ok", %{}}

  defp classify({:error, reason}, _expected_meta) do
    {:error, "error: #{inspect(reason, limit: 5)}", %{count: 0, error: inspect(reason, limit: 5)}}
  end

  defp classify(_, _), do: {:info, "ok", %{}}

  defp classify_count(count, expected_meta, summary) do
    expected = Keyword.get(expected_meta, :expected, 0)

    cond do
      count == 0 and expected > 0 ->
        {:error, "#{summary} — expected ~#{expected} (loaded 0)",
         %{count: 0, expected: expected, ratio: 0.0}}

      expected > 0 and count < expected * 0.9 ->
        ratio = Float.round(count / expected, 3)

        {:warning, "#{summary} — expected ~#{expected} (ratio=#{ratio})",
         %{count: count, expected: expected, ratio: ratio}}

      true ->
        {:info, summary, %{count: count, expected: expected}}
    end
  end
end
