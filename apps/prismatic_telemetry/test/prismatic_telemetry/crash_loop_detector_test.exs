defmodule PrismaticTelemetry.CrashLoopDetectorTest do
  use ExUnit.Case, async: false

  alias PrismaticTelemetry.CrashLoopDetector

  setup do
    pubsub_name = String.to_atom("clp_pubsub_#{System.unique_integer([:positive])}")
    detector_name = String.to_atom("clp_test_#{System.unique_integer([:positive])}")

    start_supervised!({Phoenix.PubSub, name: pubsub_name})

    pid =
      start_supervised!(
        Supervisor.child_spec(
          {CrashLoopDetector,
           [
             name: detector_name,
             threshold: 3,
             window_ms: 1_000,
             cooldown_ms: 5_000,
             pubsub: pubsub_name
           ]},
          id: :clp_under_test
        )
      )

    %{detector: pid, server: detector_name, pubsub: pubsub_name}
  end

  describe "summary/1" do
    test "exposes current configuration and empty state", %{server: s} do
      summary = CrashLoopDetector.summary(s)

      assert summary.threshold == 3
      assert summary.window_ms == 1_000
      assert summary.tracked_fingerprints == 0
      assert summary.hot_fingerprints == []
    end
  end

  describe "record/2 below threshold" do
    test "tracks fingerprints without alerting", %{server: s} do
      handler = "test-no-alert-#{:erlang.unique_integer([:positive])}"
      parent = self()

      :telemetry.attach(
        handler,
        [:prismatic, :crash_loop, :detected],
        fn _e, _m, _meta, _ -> send(parent, :unexpected_alert) end,
        nil
      )

      for _ <- 1..2,
          do: CrashLoopDetector.record(s, %{module: "Mod", reason: "boom"})

      # Cast is async — sync via a follow-up call.
      _ = CrashLoopDetector.summary(s)

      summary = CrashLoopDetector.summary(s)
      assert summary.tracked_fingerprints == 1
      assert summary.cooled_down == 0

      refute_received :unexpected_alert
    after
      :telemetry.detach("test-no-alert-#{:erlang.unique_integer([:positive])}")
    end
  end

  describe "record/2 alert behavior" do
    test "fires telemetry when threshold exceeded", %{server: s} do
      ref = make_ref()
      parent = self()
      handler = "test-fires-#{:erlang.unique_integer([:positive])}"

      :telemetry.attach(
        handler,
        [:prismatic, :crash_loop, :detected],
        fn _event, measurements, meta, _ ->
          send(parent, {ref, :alert, measurements, meta})
        end,
        nil
      )

      for _ <- 1..3,
          do: CrashLoopDetector.record(s, %{module: "DangerMod", reason: "kaboom"})

      assert_receive {^ref, :alert, %{count: count}, %{module: "DangerMod"}}, 500
      assert count >= 3

      summary = CrashLoopDetector.summary(s)
      assert summary.cooled_down == 1

      :telemetry.detach(handler)
    end

    test "respects cooldown — does not double-fire within cooldown_ms", %{server: s} do
      counter = :counters.new(1, [:atomics])
      handler = "test-cooldown-#{:erlang.unique_integer([:positive])}"

      :telemetry.attach(
        handler,
        [:prismatic, :crash_loop, :detected],
        fn _e, _m, _meta, _ -> :counters.add(counter, 1, 1) end,
        nil
      )

      for _ <- 1..6,
          do: CrashLoopDetector.record(s, %{module: "Hot", reason: "x"})

      # Sync via summary call; ensures all casts processed.
      _ = CrashLoopDetector.summary(s)
      Process.sleep(50)
      assert :counters.get(counter, 1) == 1

      :telemetry.detach(handler)
    end

    test "broadcasts on PubSub crash_loops topic", %{server: s, pubsub: name} do
      Phoenix.PubSub.subscribe(name, "crash_loops")

      for _ <- 1..3,
          do: CrashLoopDetector.record(s, %{module: "Broadcaster", reason: "fail"})

      assert_receive {:crash_loop, %{module: "Broadcaster"}}, 500
    end

    test "ignores payloads without identifiable module/reason", %{server: s} do
      CrashLoopDetector.record(s, %{})
      CrashLoopDetector.record(s, %{unrelated: "data"})

      summary = CrashLoopDetector.summary(s)
      assert summary.tracked_fingerprints == 0
    end

    test "drops events older than the window", %{server: s} do
      CrashLoopDetector.record(s, %{module: "Slow", reason: "z"})
      Process.sleep(1_100)
      CrashLoopDetector.record(s, %{module: "Slow", reason: "z"})

      summary = CrashLoopDetector.summary(s)
      hot = Enum.find(summary.hot_fingerprints, &(&1.fingerprint == {"Slow", "z"}))
      assert hot.count == 1
    end
  end

  describe "reset/1" do
    test "drops all tracked state", %{server: s} do
      CrashLoopDetector.record(s, %{module: "M", reason: "r"})
      _ = CrashLoopDetector.summary(s)
      assert :ok = CrashLoopDetector.reset(s)
      summary = CrashLoopDetector.summary(s)
      assert summary.tracked_fingerprints == 0
      assert summary.cooled_down == 0
    end
  end
end
