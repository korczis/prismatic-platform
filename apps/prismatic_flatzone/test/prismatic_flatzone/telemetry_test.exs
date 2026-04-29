defmodule PrismaticFlatzone.TelemetryTest do
  use ExUnit.Case, async: true

  alias PrismaticFlatzone.Telemetry

  setup do
    test_pid = self()

    handler_id = "telemetry-test-#{System.unique_integer([:positive])}"

    :telemetry.attach_many(
      handler_id,
      [
        [:flatzone_test, :op, :start],
        [:flatzone_test, :op, :stop],
        [:flatzone_test, :op, :error]
      ],
      fn event, measurements, metadata, _ ->
        send(test_pid, {:telemetry, event, measurements, metadata})
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler_id) end)
    :ok
  end

  describe "span/3" do
    test "emits :start and :stop on success" do
      result = Telemetry.span([:flatzone_test, :op], %{tag: "ok"}, fn -> :hello end)
      assert result == :hello

      assert_receive {:telemetry, [:flatzone_test, :op, :start], %{system_time: _}, %{tag: "ok"}}

      assert_receive {:telemetry, [:flatzone_test, :op, :stop], %{duration: dur},
                      %{tag: "ok", result: :ok}}

      assert is_integer(dur) and dur >= 0
    end

    test "emits :error and reraises on RuntimeError" do
      assert_raise RuntimeError, "boom", fn ->
        Telemetry.span([:flatzone_test, :op], %{tag: "fail"}, fn -> raise "boom" end)
      end

      assert_receive {:telemetry, [:flatzone_test, :op, :start], _, _}
      assert_receive {:telemetry, [:flatzone_test, :op, :error], %{duration: _}, %{error: "boom"}}
    end
  end

  describe "emit/3" do
    test "fires telemetry event with measurements and metadata" do
      Telemetry.emit([:flatzone_test, :op, :start], %{custom: 42}, %{tag: "emit"})
      assert_receive {:telemetry, [:flatzone_test, :op, :start], %{custom: 42}, %{tag: "emit"}}
    end
  end
end
