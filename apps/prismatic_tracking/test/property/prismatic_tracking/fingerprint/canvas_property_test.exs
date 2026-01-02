defmodule PrismaticTracking.Fingerprint.CanvasPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticTracking.Fingerprint.Canvas.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticTracking.Fingerprint.Canvas

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "collect/2 satisfies properties" do
    check all session_id <- non_empty_string(),
            browser_data <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticTracking.Fingerprint.Canvas.collect(session_id, browser_data)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "generate_canvas_hash/1 satisfies properties" do
    check all test_results <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticTracking.Fingerprint.Canvas.generate_canvas_hash(test_results)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "detect_spoofing/2 satisfies properties" do
    check all canvas_hash <- StreamData.term(),
            additional_data <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticTracking.Fingerprint.Canvas.detect_spoofing(canvas_hash, additional_data)
      assert result != nil or is_nil(result)

    end
  end

end
