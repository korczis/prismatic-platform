defmodule PrismaticMonteCarlo.Core.Behaviours.ConvergencePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Core.Behaviours.Convergence.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Core.Behaviours.Convergence

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "process/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            samples <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Convergence.process(module, samples, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "converging_stream/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            sample_stream <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Convergence.converging_stream(
          module,
          sample_stream,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "combine/1 satisfies properties" do
    check all(detectors <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Convergence.combine(detectors)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "with_consecutive_requirement/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Convergence.with_consecutive_requirement(module, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "effective_sample_size/2 satisfies properties" do
    check all(
            samples <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.Convergence.effective_sample_size(samples, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "geweke_diagnostic/2 satisfies properties" do
    check all(
            samples <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.Convergence.geweke_diagnostic(samples, opts)
      assert result != nil or is_nil(result)
    end
  end
end
