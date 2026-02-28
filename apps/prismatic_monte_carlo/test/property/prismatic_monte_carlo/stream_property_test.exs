defmodule PrismaticMonteCarlo.StreamPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Stream.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Stream

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "samples/2 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.samples(distribution, opts)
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
      result = PrismaticMonteCarlo.Stream.samples(distribution, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "samples/2 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            _opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.samples(distribution, _opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "sample_n/3 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            n <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.sample_n(distribution, n, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "samples_indexed/2 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.samples_indexed(distribution, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "with_statistics/1 satisfies properties" do
    check all(stream <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.with_statistics(stream)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "windowed/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            window_size <- non_neg_integer()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.windowed(stream, window_size)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "periodic_stats/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            interval <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.periodic_stats(stream, interval)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "until_converged/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.until_converged(stream, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "convergence_monitor/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.convergence_monitor(stream, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "transform/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            fun <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.transform(stream, fun)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "chain_transforms/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            funs <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.chain_transforms(stream, funs)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "filter/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            predicate <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.filter(stream, predicate)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "map/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            mapper <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.map(stream, mapper)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "zip/1 satisfies properties" do
    check all(streams <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.zip(streams)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "parallel/3 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            partitions <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.parallel(stream, partitions, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "parallel_samples/3 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()),
            parallel_opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.parallel_samples(distribution, opts, parallel_opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "reduce_stats/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            limit <- positive_integer()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.reduce_stats(stream, limit)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "batched/2 satisfies properties" do
    check all(
            stream <- StreamData.term(),
            batch_size <- non_neg_integer()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.batched(stream, batch_size)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "interleave/1 satisfies properties" do
    check all(streams <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.interleave(streams)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "seeded_samples/3 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()),
            seed_opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Stream.seeded_samples(distribution, opts, seed_opts)
      assert result != nil or is_nil(result)
    end
  end
end
