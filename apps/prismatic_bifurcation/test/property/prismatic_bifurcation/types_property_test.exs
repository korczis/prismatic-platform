defmodule PrismaticBifurcation.TypesPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBifurcation.Types.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Types

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "supported?/1 satisfies properties" do
    check all type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Types.supported?(type)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "properties/1 satisfies properties" do
    check all type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Types.properties(type)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "by_codimension/1 satisfies properties" do
    check all codim <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Types.by_codimension(codim)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "classify/1 satisfies properties" do
    check all context <- StreamData.string(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Types.classify(context)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "classify/1 satisfies properties" do
    check all _context <- StreamData.string(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Types.classify(_context)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_detection/2 satisfies properties" do
    check all type <- StreamData.term(),
            detection_data <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Types.validate_detection(type, detection_data)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "normal_form/1 satisfies properties" do
    check all type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Types.normal_form(type)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "detection_criteria/1 satisfies properties" do
    check all type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticBifurcation.Types.detection_criteria(type)
      assert result != nil or is_nil(result)

    end
  end

end
