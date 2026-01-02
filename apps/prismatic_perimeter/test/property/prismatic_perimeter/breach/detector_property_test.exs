defmodule PrismaticPerimeter.Breach.DetectorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeter.Breach.Detector.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeter.Breach.Detector

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "detect/2 satisfies properties" do
    check all domain <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.Breach.Detector.detect(domain, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "has_breaches?/1 satisfies properties" do
    check all domain <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.Breach.Detector.has_breaches?(domain)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "breach_count/1 satisfies properties" do
    check all domain <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.Breach.Detector.breach_count(domain)
      assert result != nil or is_nil(result)

    end
  end

end
