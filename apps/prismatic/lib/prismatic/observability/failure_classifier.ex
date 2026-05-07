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

    cond do
      event.event_type =~ "bootstrap." and (event.severity_score || 0) >= 75 ->
        :startup_zero_load

      msg =~ "loaded 0" or msg =~ "expected ~" or msg =~ "ratio=0.0" ->
        :startup_zero_load

      msg =~ "duckdb" and (msg =~ "locked" or msg =~ "busy") ->
        :storage_lock

      msg =~ "kuzu" and msg =~ "lock" ->
        :storage_lock

      msg =~ "websocket" and (msg =~ "fail" or msg =~ "disconnect") ->
        :websocket_failure

      event.subsystem == "channel" and event.level in [:error, :warning] ->
        :websocket_failure

      msg =~ "dbconnection" and msg =~ "timeout" ->
        :ecto_timeout

      msg =~ "ecto" and msg =~ "queue" and msg =~ "timeout" ->
        :ecto_timeout

      msg =~ ~r/\b(no such file|enoent|file not found|directory not found)\b/ ->
        :source_missing

      msg =~ "429" or msg =~ "rate limit" or msg =~ "too many requests" ->
        :rate_limited

      event.kind == "crash" ->
        :unknown_error

      event.level in [:warning, :notice] ->
        :repeated_warning

      event.level in [:error, :critical, :alert, :emergency] ->
        :unknown_error

      true ->
        nil
    end
  end
end
