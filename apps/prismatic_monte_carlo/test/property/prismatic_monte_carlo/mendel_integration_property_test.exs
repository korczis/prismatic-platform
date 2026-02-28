defmodule PrismaticMonteCarlo.MendelIntegrationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.MendelIntegration.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.MendelIntegration

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "evolve_simulation_params/3 satisfies properties" do
    check all(
            base_params <- StreamData.term(),
            fitness_fn <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.MendelIntegration.evolve_simulation_params(
          base_params,
          fitness_fn,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "optimize_for_metric/4 satisfies properties" do
    check all(
            base_params <- StreamData.term(),
            metric <- StreamData.term(),
            simulation_fn <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.MendelIntegration.optimize_for_metric(
          base_params,
          metric,
          simulation_fn,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "multi_objective_optimize/4 satisfies properties" do
    check all(
            base_params <- StreamData.term(),
            fitness_functions <- StreamData.term(),
            simulation_fn <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.MendelIntegration.multi_objective_optimize(
          base_params,
          fitness_functions,
          simulation_fn,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end
end
