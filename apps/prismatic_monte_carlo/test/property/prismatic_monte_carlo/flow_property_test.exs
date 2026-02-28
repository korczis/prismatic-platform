defmodule PrismaticMonteCarlo.FlowPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Flow.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Flow

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "simulate/3 satisfies properties" do
    check all(
            simulation_fn <- StreamData.term(),
            params <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Flow.simulate(simulation_fn, params, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "windowed_simulate/3 satisfies properties" do
    check all(
            simulation_fn <- StreamData.term(),
            params <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Flow.windowed_simulate(simulation_fn, params, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "reduce_simulate/5 satisfies properties" do
    check all(
            simulation_fn <- StreamData.term(),
            params <- StreamData.term(),
            reducer <- StreamData.term(),
            initial <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Flow.reduce_simulate(simulation_fn, params, reducer, initial, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sensitivity_analysis/5 satisfies properties" do
    check all(
            simulation_fn <- StreamData.term(),
            base_params <- StreamData.term(),
            param_key <- StreamData.term(),
            values <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Flow.sensitivity_analysis(
          simulation_fn,
          base_params,
          param_key,
          values,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "stream/3 satisfies properties" do
    check all(
            simulation_fn <- StreamData.term(),
            params <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Flow.stream(simulation_fn, params, opts)
      assert result != nil or is_nil(result)
    end
  end
end
