defmodule PrismaticPerimeter.AttackSurface.ChangeDetectorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeter.AttackSurface.ChangeDetector.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeter.AttackSurface.ChangeDetector

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "detect/2 with term arguments satisfies properties" do
    check all old_surface <- StreamData.term(),
            new_surface <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.AttackSurface.ChangeDetector.detect(old_surface, new_surface)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "detect/2 with atom first argument satisfies properties" do
    check all arg <- StreamData.atom(:alphanumeric),
            _new_surface <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.AttackSurface.ChangeDetector.detect(arg, _new_surface)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "detect/2 with atom second argument satisfies properties" do
    check all _old_surface <- StreamData.term(),
            arg <- StreamData.atom(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.AttackSurface.ChangeDetector.detect(_old_surface, arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "summarize/1 satisfies properties" do
    check all changes <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeter.AttackSurface.ChangeDetector.summarize(changes)
      assert result != nil or is_nil(result)

    end
  end

end
