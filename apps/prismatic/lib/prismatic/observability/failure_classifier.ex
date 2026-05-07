defmodule Prismatic.Observability.FailureClassifier do
  @moduledoc """
  Heuristic classifier mapping a `LogEvent` to a failure category.

  Categories are deliberately coarse — autoheal logic uses them to
  pick a remediation playbook, so over-fitting hurts. The classifier
  prefers `:unknown_error` over a wrong specific guess.

  ## Categories

    * `:startup_zero_load` — bootstrap loaded fewer items than expected
    * `:storage_lock` — DuckDB / Kuzu lock or busy
    * `:websocket_failure` — Phoenix channel / LiveView socket error
    * `:ecto_timeout` — connection pool / query timeout
    * `:repeated_warning` — non-error warning at scale
    * `:crash_loop` — same fingerprint count > 10 in 5 minutes
    * `:source_missing` — file / directory not found
    * `:rate_limited` — upstream 429 / throttle hit
    * `:unknown_error`
    * `:nil`
  """

  alias Prismatic.Observability.LogEvent

  @type category ::
          :startup_zero_load
          | :storage_lock
          | :websocket_failure
          | :ecto_timeout
          | :repeated_warning
          | :crash_loop
          | :source_missing
          | :rate_limited
          | :unknown_error
          | nil

  @spec classify(LogEvent.t() | nil) :: category()
  def classify(nil), do: nil

  def classify(%LogEvent{} = event) do
    msg = String.downcase(event.message || "")

    Enum.find_value(rules(), &apply_rule(&1, event, msg)) || fallback(event)
  end

  # Rule list — pattern fns matched in order. Each fn returns a
  # category atom on hit, `nil` on miss. Splitting the giant `cond`
  # into a list keeps cyclomatic complexity per function low (was 31,
  # now <5 each), and adding/removing categories becomes a one-line
  # change instead of editing a wall of clauses.
  defp rules do
    [
      &classify_startup/3,
      &classify_storage_lock/3,
      &classify_websocket/3,
      &classify_ecto_timeout/3,
      &classify_source_missing/3,
      &classify_rate_limited/3
    ]
  end

  defp apply_rule(rule, event, msg), do: rule.(event, msg, nil)

  defp classify_startup(event, msg, _) do
    cond do
      event.event_type =~ "bootstrap." and (event.severity_score || 0) >= 75 ->
        :startup_zero_load

      msg =~ "loaded 0" or msg =~ "expected ~" or msg =~ "ratio=0.0" ->
        :startup_zero_load

      true ->
        nil
    end
  end

  defp classify_storage_lock(_event, msg, _) do
    cond do
      msg =~ "duckdb" and (msg =~ "locked" or msg =~ "busy") -> :storage_lock
      msg =~ "kuzu" and msg =~ "lock" -> :storage_lock
      true -> nil
    end
  end

  defp classify_websocket(event, msg, _) do
    cond do
      msg =~ "websocket" and (msg =~ "fail" or msg =~ "disconnect") ->
        :websocket_failure

      event.subsystem == "channel" and event.level in [:error, :warning] ->
        :websocket_failure

      true ->
        nil
    end
  end

  defp classify_ecto_timeout(_event, msg, _) do
    cond do
      msg =~ "dbconnection" and msg =~ "timeout" -> :ecto_timeout
      msg =~ "ecto" and msg =~ "queue" and msg =~ "timeout" -> :ecto_timeout
      true -> nil
    end
  end

  defp classify_source_missing(_event, msg, _) do
    if msg =~ ~r/\b(no such file|enoent|file not found|directory not found)\b/ do
      :source_missing
    end
  end

  defp classify_rate_limited(_event, msg, _) do
    if msg =~ "429" or msg =~ "rate limit" or msg =~ "too many requests" do
      :rate_limited
    end
  end

  # Fallback when no specific rule fires — derived from kind + level.
  defp fallback(%LogEvent{kind: "crash"}), do: :unknown_error

  defp fallback(%LogEvent{level: level}) when level in [:warning, :notice],
    do: :repeated_warning

  defp fallback(%LogEvent{level: level})
       when level in [:error, :critical, :alert, :emergency],
       do: :unknown_error

  defp fallback(_), do: nil
end
