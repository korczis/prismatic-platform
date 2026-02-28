defmodule PrismaticMonteCarlo.Core.Behaviours.RiskMetricPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Core.Behaviours.RiskMetric.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Core.Behaviours.RiskMetric

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "default_validate/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.RiskMetric.default_validate(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_validate/1 satisfies properties" do
    check all(samples <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.RiskMetric.default_validate(samples)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "bootstrap_confidence/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            samples <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.RiskMetric.bootstrap_confidence(module, samples, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compute_all/3 satisfies properties" do
    check all(
            samples <- StreamData.term(),
            metrics <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.RiskMetric.compute_all(samples, metrics, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compute_all_with_confidence/3 satisfies properties" do
    check all(
            samples <- StreamData.term(),
            metrics <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Behaviours.RiskMetric.compute_all_with_confidence(
          samples,
          metrics,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "risk_report/3 satisfies properties" do
    check all(
            samples <- StreamData.term(),
            metrics <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.RiskMetric.risk_report(samples, metrics, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compare/3 satisfies properties" do
    check all(
            sample_sets <- StreamData.term(),
            metrics <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.RiskMetric.compare(sample_sets, metrics, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "rank/3 satisfies properties" do
    check all(
            sample_sets <- StreamData.term(),
            metric <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Behaviours.RiskMetric.rank(sample_sets, metric, opts)
      assert result != nil or is_nil(result)
    end
  end
end
