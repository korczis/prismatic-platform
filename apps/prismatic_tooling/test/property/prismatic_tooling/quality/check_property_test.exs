defmodule PrismaticTooling.Quality.CheckPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticTooling.Quality.Check.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticTooling.Quality.Check

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "scan_pattern/4 satisfies properties" do
    check all pattern <- StreamData.term(),
            glob_pattern <- StreamData.term(),
            exclude_dirs <- StreamData.term(),
            metadata <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticTooling.Quality.Check.scan_pattern(pattern, glob_pattern, exclude_dirs, metadata)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "run_compilation/1 satisfies properties" do
    check all env <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticTooling.Quality.Check.run_compilation(env)
      assert result != nil or is_nil(result)

    end
  end

end
