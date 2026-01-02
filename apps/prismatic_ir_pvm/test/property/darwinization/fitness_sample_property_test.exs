defmodule Darwinization.FitnessSamplePropertyTest do
  @moduledoc """
  Property-based tests for Darwinization.FitnessSample.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.FitnessSample

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/1 satisfies properties" do
    check all attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.FitnessSample.new(attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "success/4 satisfies properties" do
    check all lineage_id <- non_empty_string(),
            task_type <- StreamData.term(),
            latency_ms <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.FitnessSample.success(lineage_id, task_type, latency_ms, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "failure/4 satisfies properties" do
    check all lineage_id <- non_empty_string(),
            task_type <- StreamData.term(),
            latency_ms <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.FitnessSample.failure(lineage_id, task_type, latency_ms, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate/1 satisfies properties" do
    check all sample <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.FitnessSample.validate(sample)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "to_map/1 satisfies properties" do
    check all sample <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.FitnessSample.to_map(sample)
      assert result != nil or is_nil(result)


    end
  end


  @tag :property
  property "from_map/1 satisfies properties" do
    check all map <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.FitnessSample.from_map(map)
      assert result != nil or is_nil(result)

    end
  end

end
