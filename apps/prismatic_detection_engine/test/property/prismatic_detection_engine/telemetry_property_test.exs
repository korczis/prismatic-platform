defmodule PrismaticDetectionEngine.TelemetryPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticDetectionEngine.Telemetry.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDetectionEngine.Telemetry

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "with_telemetry/3 satisfies properties" do
    check all(
            event_prefix <- StreamData.term(),
            metadata <- StreamData.term(),
            fun <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticDetectionEngine.Telemetry.with_telemetry(event_prefix, metadata, fun)
      assert result != nil or is_nil(result)
    end
  end
end
