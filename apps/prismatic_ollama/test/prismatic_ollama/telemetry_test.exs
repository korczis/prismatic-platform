defmodule PrismaticOllama.TelemetryTest do
  use ExUnit.Case, async: false

  alias PrismaticOllama.Telemetry

  # ── span/3 ───────────────────────────────────────────────────────────

  describe "span/3" do
    test "executes the function and returns its result" do
      result = Telemetry.span([:test, :span], %{}, fn -> {:ok, "hello"} end)
      assert result == {:ok, "hello"}
    end

    test "emits start event" do
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-span-start-#{inspect(ref)}",
        [:test, :span_start, :start],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      Telemetry.span([:test, :span_start], %{test: true}, fn -> :ok end)

      assert_receive {:telemetry_event, [:test, :span_start, :start], measurements, metadata},
                     1_000

      assert is_integer(measurements.system_time)
      assert metadata.test == true

      :telemetry.detach("test-span-start-#{inspect(ref)}")
    end

    test "emits stop event on success" do
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-span-stop-#{inspect(ref)}",
        [:test, :span_stop, :stop],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      Telemetry.span([:test, :span_stop], %{op: "test"}, fn -> :ok end)

      assert_receive {:telemetry_event, [:test, :span_stop, :stop], measurements, metadata},
                     1_000

      assert is_integer(measurements.duration)
      assert metadata.result == :ok
      assert metadata.op == "test"

      :telemetry.detach("test-span-stop-#{inspect(ref)}")
    end

    test "emits error event and reraises on exception" do
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-span-error-#{inspect(ref)}",
        [:test, :span_error, :error],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      assert_raise RuntimeError, "boom", fn ->
        Telemetry.span([:test, :span_error], %{op: "fail"}, fn ->
          raise "boom"
        end)
      end

      assert_receive {:telemetry_event, [:test, :span_error, :error], measurements, metadata},
                     1_000

      assert is_integer(measurements.duration)
      assert metadata.error == "boom"
      assert metadata.op == "fail"

      :telemetry.detach("test-span-error-#{inspect(ref)}")
    end

    test "preserves the return value type" do
      assert Telemetry.span([:test, :ret], %{}, fn -> 42 end) == 42
      assert Telemetry.span([:test, :ret], %{}, fn -> {:ok, %{a: 1}} end) == {:ok, %{a: 1}}
      assert Telemetry.span([:test, :ret], %{}, fn -> [1, 2, 3] end) == [1, 2, 3]
    end
  end

  # ── emit/3 ───────────────────────────────────────────────────────────

  describe "emit/3" do
    test "emits telemetry event with provided measurements and metadata" do
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-emit-#{inspect(ref)}",
        [:test, :emit, :event],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      Telemetry.emit([:test, :emit, :event], %{count: 5}, %{source: "test"})

      assert_receive {:telemetry_event, [:test, :emit, :event], %{count: 5}, %{source: "test"}},
                     1_000

      :telemetry.detach("test-emit-#{inspect(ref)}")
    end

    test "emits event with default empty maps" do
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-emit-defaults-#{inspect(ref)}",
        [:test, :emit, :defaults],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      Telemetry.emit([:test, :emit, :defaults])

      assert_receive {:telemetry_event, [:test, :emit, :defaults], %{}, %{}}, 1_000

      :telemetry.detach("test-emit-defaults-#{inspect(ref)}")
    end

    test "returns :ok" do
      assert Telemetry.emit([:test, :emit, :return_val]) == :ok
    end
  end
end
