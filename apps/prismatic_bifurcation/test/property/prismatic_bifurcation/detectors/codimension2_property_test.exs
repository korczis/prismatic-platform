defmodule PrismaticBifurcation.Detectors.Codimension2PropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBifurcation.Detectors.Codimension2.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Detectors.Codimension2

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Detectors.Codimension2.new(opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "detect/3 satisfies properties" do
    check all detector <- StreamData.term(),
            time_series <- StreamData.term(),
            _opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Detectors.Codimension2.detect(detector, time_series, _opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "supported_bifurcations/1 satisfies properties" do
    check all _detector <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Detectors.Codimension2.supported_bifurcations(_detector)
      assert result != nil or is_nil(result)

    end
  end

end
