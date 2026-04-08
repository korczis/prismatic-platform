defmodule PrismaticDd.Core.CalibrationEventTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Core.CalibrationEvent

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(CalibrationEvent)
    end

    test "uses Ecto.Schema" do
      assert function_exported?(CalibrationEvent, :__schema__, 1)
    end

    test "has expected schema fields" do
      fields = CalibrationEvent.__schema__(:fields)
      assert :predicted_confidence in fields
      assert :observed_success in fields
      assert :calibration_delta in fields
      assert :absolute_error in fields
      assert :bucket in fields
    end
  end
end
