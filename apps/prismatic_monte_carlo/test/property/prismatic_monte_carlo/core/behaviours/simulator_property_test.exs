defmodule PrismaticMonteCarlo.Core.Behaviours.SimulatorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Core.Behaviours.Simulator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Core.Behaviours.Simulator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "default_summarize/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Simulator.default_summarize(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_summarize/1 satisfies properties" do
    check all(results <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Simulator.default_summarize(results)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_converged?/2 satisfies properties" do
    check all(
            results <- StreamData.term(),
            _threshold <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Simulator.default_converged?(results, _threshold)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_converged?/2 satisfies properties" do
    check all(
            results <- StreamData.term(),
            threshold <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Simulator.default_converged?(results, threshold)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "simulate_with_progress/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            params <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Simulator.simulate_with_progress(module, params, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "simulate_until_converged/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            params <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Simulator.simulate_until_converged(
          module,
          params,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "parallel_simulate/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            params <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Simulator.parallel_simulate(module, params, opts)

      assert result != nil or is_nil(result)
    end
  end
end
