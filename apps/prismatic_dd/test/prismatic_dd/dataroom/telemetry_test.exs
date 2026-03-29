defmodule PrismaticDd.Dataroom.TelemetryTest do
  @moduledoc """
  Tests for DD Dataroom telemetry instrumentation.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Dataroom.Telemetry

  describe "span/3" do
    test "wraps a function and returns its result" do
      result = Telemetry.span(:test_operation, %{test: true}, fn -> {:ok, 42} end)
      assert result == {:ok, 42}
    end

    test "propagates exceptions" do
      assert_raise RuntimeError, "boom", fn ->
        Telemetry.span(:test_operation, %{}, fn -> raise "boom" end)
      end
    end
  end

  describe "emit/3" do
    test "emits telemetry event without error" do
      assert :ok = Telemetry.emit(:test_event, %{count: 1}, %{deal_id: "abc"})
    end
  end
end
