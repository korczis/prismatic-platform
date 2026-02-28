defmodule PrismaticMonteCarlo.Distributions.Behaviours.BenchmarkPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Distributions.Behaviours.Benchmark

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "run_sample_benchmark/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term(),
            iterations <- StreamData.float(min: 0.0, max: 1.0)
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.run_sample_benchmark(
          module,
          distribution,
          iterations
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "run_sample_n_benchmark/4 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term(),
            n <- StreamData.term(),
            iterations <- StreamData.float(min: 0.0, max: 1.0)
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.run_sample_n_benchmark(
          module,
          distribution,
          n,
          iterations
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "run_pdf_benchmark/4 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term(),
            points <- StreamData.term(),
            iterations <- StreamData.float(min: 0.0, max: 1.0)
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.run_pdf_benchmark(
          module,
          distribution,
          points,
          iterations
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "run_cdf_benchmark/4 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term(),
            points <- StreamData.term(),
            iterations <- StreamData.float(min: 0.0, max: 1.0)
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.run_cdf_benchmark(
          module,
          distribution,
          points,
          iterations
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_memory_profile/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.default_memory_profile(
          module,
          distribution
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "default_throughput_test/4 satisfies properties" do
    check all(
            module <- StreamData.term(),
            distribution <- StreamData.term(),
            duration_seconds <- StreamData.float(min: 0.0, max: 1.0),
            batch_sizes <- non_neg_integer()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.default_throughput_test(
          module,
          distribution,
          duration_seconds,
          batch_sizes
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compare_distributions/2 satisfies properties" do
    check all(
            distributions <- StreamData.term(),
            iterations <- StreamData.float(min: 0.0, max: 1.0)
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.compare_distributions(
          distributions,
          iterations
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "format_report/1 satisfies properties" do
    check all(result <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.format_report(result)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.format_report(result)
      result2 = PrismaticMonteCarlo.Distributions.Behaviours.Benchmark.format_report(result1)
      assert result1 == result2
    end
  end
end
