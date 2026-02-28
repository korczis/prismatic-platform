defmodule PrismaticTranscendence.QualityParadigmEvolverPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticTranscendence.QualityParadigmEvolver.

  Uses StreamData for property-based testing with properly structured
  paradigm maps matching the GenServer's expected input format.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticTranscendence.QualityParadigmEvolver

  # Generator for valid paradigm maps matching execute_paradigm_shift/1 expectations
  defp paradigm_generator do
    StreamData.fixed_map(%{
      version:
        StreamData.bind(
          StreamData.tuple({
            StreamData.integer(1..10),
            StreamData.integer(0..99),
            StreamData.integer(0..99)
          }),
          fn {major, minor, patch} ->
            StreamData.constant("#{major}.#{minor}.#{patch}")
          end
        ),
      dimensions:
        StreamData.map_of(
          StreamData.atom(:alphanumeric),
          StreamData.float(min: 0.0, max: 1.0),
          max_length: 5
        )
    })
  end

  @tag :property
  property "execute_paradigm_shift/1 satisfies properties" do
    check all(new_paradigm <- paradigm_generator()) do
      result = QualityParadigmEvolver.execute_paradigm_shift(new_paradigm)

      # Should return {:ok, _} or {:error, _} tuple
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
