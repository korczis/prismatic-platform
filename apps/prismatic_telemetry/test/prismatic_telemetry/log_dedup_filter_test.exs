defmodule PrismaticTelemetry.LogDedupFilterTest do
  @moduledoc """
  Regression tests for the recursive logger flood guard.

  Verifies that `PrismaticTelemetry.LogDedupFilter` drops repeated
  occurrences of `logger_std_h.erl`'s IO failure messages while letting
  unrelated log events pass through unchanged.
  """
  use ExUnit.Case, async: false

  alias PrismaticTelemetry.LogDedupFilter

  setup do
    LogDedupFilter.install(window_ms: 1_000)
    LogDedupFilter.reset()
    on_exit(fn -> LogDedupFilter.uninstall() end)
    :ok
  end

  describe "filter/2 — flood patterns" do
    test "first stdout-failure event passes through" do
      event = stdout_failure_event()
      assert ^event = LogDedupFilter.filter(event, %{window_ms: 1_000})
    end

    test "second identical stdout-failure event within window is :stop" do
      event = stdout_failure_event()
      assert ^event = LogDedupFilter.filter(event, %{window_ms: 1_000})
      assert :stop = LogDedupFilter.filter(event, %{window_ms: 1_000})
      assert :stop = LogDedupFilter.filter(event, %{window_ms: 1_000})
    end

    test "stderr-failure pattern is also deduped" do
      event = %{
        level: :error,
        msg: {:string, "Failed to write log message to stderr"},
        meta: %{}
      }

      assert ^event = LogDedupFilter.filter(event, %{window_ms: 1_000})
      assert :stop = LogDedupFilter.filter(event, %{window_ms: 1_000})
    end

    test "format/args style messages are matched on format charlist" do
      event = %{
        level: :error,
        msg: {~c"Failed to write log message to stdout, trying stderr~nError: ~p",
              [{:einval, "bad_device"}]},
        meta: %{}
      }

      assert ^event = LogDedupFilter.filter(event, %{window_ms: 1_000})
      assert :stop = LogDedupFilter.filter(event, %{window_ms: 1_000})
    end

    test "100 rapid duplicates yield exactly 1 emission" do
      event = stdout_failure_event()

      passes =
        for _ <- 1..100 do
          LogDedupFilter.filter(event, %{window_ms: 1_000})
        end

      passes_count = Enum.count(passes, fn r -> r != :stop end)
      assert passes_count == 1
    end
  end

  describe "filter/2 — non-flood patterns" do
    test "regular info message passes through unchanged" do
      event = %{
        level: :info,
        msg: {:string, "Application started successfully"},
        meta: %{}
      }

      assert ^event = LogDedupFilter.filter(event, %{window_ms: 1_000})
    end

    test "repeated regular messages all pass through" do
      event = %{level: :info, msg: {:string, "heartbeat"}, meta: %{}}

      for _ <- 1..10 do
        assert ^event = LogDedupFilter.filter(event, %{window_ms: 1_000})
      end
    end

    test "report-style log events pass through" do
      event = %{
        level: :error,
        msg: {:report, %{reason: :something_else, description: "an error"}},
        meta: %{}
      }

      assert ^event = LogDedupFilter.filter(event, %{window_ms: 1_000})
    end
  end

  describe "filter/2 — window expiration" do
    test "after window elapses, flood pattern emits again" do
      event = stdout_failure_event()
      assert ^event = LogDedupFilter.filter(event, %{window_ms: 50})
      assert :stop = LogDedupFilter.filter(event, %{window_ms: 50})

      Process.sleep(75)

      assert ^event = LogDedupFilter.filter(event, %{window_ms: 50})
    end
  end

  describe "install/uninstall lifecycle" do
    test "install/0 is idempotent" do
      assert :ok = LogDedupFilter.install()
      assert :ok = LogDedupFilter.install()
    end

    test "uninstall/0 is idempotent" do
      assert :ok = LogDedupFilter.uninstall()
      assert :ok = LogDedupFilter.uninstall()
      LogDedupFilter.install(window_ms: 1_000)
    end
  end

  defp stdout_failure_event do
    %{
      level: :error,
      msg: {:string, "Failed to write log message to stdout, trying stderr"},
      meta: %{}
    }
  end
end
