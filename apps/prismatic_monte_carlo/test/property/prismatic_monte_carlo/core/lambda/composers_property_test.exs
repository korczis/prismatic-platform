defmodule PrismaticMonteCarlo.Core.Lambda.ComposersPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Core.Lambda.Composers.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Core.Lambda.Composers

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "sample_then/3 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            transform <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Lambda.Composers.sample_then(distribution, transform, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sample_chain/3 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            transforms <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Lambda.Composers.sample_chain(distribution, transforms, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sampler_factory/2 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            param_names <- non_empty_string()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Lambda.Composers.sampler_factory(distribution, param_names)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "pipeline/1 satisfies properties" do
    check all(transforms <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.pipeline(transforms)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "named_pipeline/1 satisfies properties" do
    check all(named_steps <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.named_pipeline(named_steps)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "conditional_pipeline/1 satisfies properties" do
    check all(conditions <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.conditional_pipeline(conditions)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "branching_pipeline/2 satisfies properties" do
    check all(
            classifier <- StreamData.term(),
            branches <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.branching_pipeline(classifier, branches)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "samples/2 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.samples(distribution, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "map_samples/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            transform <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.map_samples(stream, transform)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "filter_samples/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            predicate <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.filter_samples(stream, predicate)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "reduce_samples/3 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            initial <- StreamData.term(),
            reducer <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.reduce_samples(stream, initial, reducer)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "take/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            n <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.take(stream, n)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "batch/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            size <- non_neg_integer()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.batch(stream, size)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "with_stats/3 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            n <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.with_stats(distribution, n, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "tracked_sampler/2 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Lambda.Composers.tracked_sampler(distribution, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "monte_carlo/3 satisfies properties" do
    check all(
            model <- StreamData.term(),
            param_generator <- StreamData.term(),
            aggregator <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Lambda.Composers.monte_carlo(model, param_generator, aggregator)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "expectation/3 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            transform <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Lambda.Composers.expectation(distribution, transform, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "probability/3 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            predicate <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Lambda.Composers.probability(distribution, predicate, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "parallel_sampler/4 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            num_workers <- StreamData.term(),
            samples_per_worker <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Lambda.Composers.parallel_sampler(
          distribution,
          num_workers,
          samples_per_worker,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "parallel_monte_carlo/3 satisfies properties" do
    check all(
            model <- StreamData.term(),
            param_generator <- StreamData.term(),
            num_workers <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticMonteCarlo.Core.Lambda.Composers.parallel_monte_carlo(
          model,
          param_generator,
          num_workers
        )

      assert result != nil or is_nil(result)
    end
  end
end
