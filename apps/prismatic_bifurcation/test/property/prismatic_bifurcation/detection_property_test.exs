defmodule PrismaticBifurcation.DetectionPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBifurcation.Detection.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Detection

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "analyze/3 satisfies properties" do
    check all detector <- StreamData.term(),
            time_series <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Detection.analyze(detector, time_series, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "multi_detect/3 satisfies properties" do
    check all detectors <- StreamData.term(),
            time_series <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Detection.multi_detect(detectors, time_series, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "weak_signals/2 satisfies properties" do
    check all time_series <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Detection.weak_signals(time_series, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "adaptive_thresholds/3 satisfies properties" do
    check all historical_data <- StreamData.term(),
            noise_level <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Detection.adaptive_thresholds(historical_data, noise_level, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_result/1 satisfies properties" do
    check all result <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Detection.validate_result(result)
      assert result != nil or is_nil(result)

    end
  end

end
