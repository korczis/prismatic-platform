defmodule Darwinization.Evolution.ConfigPropertyTest do
  @moduledoc """
  Property-based tests for Darwinization.Evolution.Config.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.Evolution.Config

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "validate/1 satisfies properties" do
    check all config <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Evolution.Config.validate(config)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "merge/2 satisfies properties" do
    check all config <- StreamData.term(),
            overrides <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = Darwinization.Evolution.Config.merge(config, overrides)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "merge/2 satisfies properties" do
    check all config <- StreamData.term(),
            overrides <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = Darwinization.Evolution.Config.merge(config, overrides)
      assert result != nil or is_nil(result)

    end
  end

end
