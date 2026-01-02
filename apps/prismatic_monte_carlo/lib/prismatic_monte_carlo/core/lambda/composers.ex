defmodule PrismaticMonteCarlo.Core.Lambda.Composers do
  @moduledoc """
  Composition utilities for building complex Monte Carlo transformations.

  This module provides higher-level composition patterns that connect
  sampling, transformation, and analysis into cohesive workflows.

  ## Overview

  Composers bridge the gap between:
  - Distribution sampling (PrismaticMonteCarlo)
  - Function composition (Lambda.Combinators)
  - Data transformation (Lambda.Transformers)
  - Stream processing (PrismaticMonteCarlo.Stream)

  ## Usage Patterns

  ### Sample-Transform Pattern

      alias PrismaticMonteCarlo.Core.Lambda.Composers, as: Comp
      alias PrismaticMonteCarlo.Core.Lambda.Transformers, as: T

      # Create a sampler that generates log-normal returns
      log_return_sampler = Comp.sample_then(:normal, T.exp_transform(), mean: 0, std: 0.1)

      # Generate 1000 samples
      returns = Enum.map(1..1000, fn _ -> log_return_sampler.() end)

  ### Pipeline Pattern

      # Build a complex transformation pipeline
      pipeline = Comp.pipeline([
        T.shift(-mean),
        T.scale(1/std),
        T.clamp(-3, 3),
        T.sigmoid()
      ])

      # Apply to data
      normalized = Enum.map(samples, pipeline)

  ### Stream Processing

      # Create a filtered, transformed stream
      stream = Comp.samples(:normal, mean: 100, std: 15)
               |> Comp.map_samples(T.abs_transform())
               |> Comp.filter_samples(fn x -> x > 50 end)
               |> Comp.take(1000)
  """

  alias PrismaticMonteCarlo.Core.Lambda.Combinators
  alias PrismaticMonteCarlo, as: MC

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Sampler function that generates a single sample"
  @type sampler :: (-> number())

  @typedoc "Transformer function"
  @type transformer :: (any() -> any())

  @typedoc "Reducer function"
  @type reducer :: (any(), any() -> any())

  @typedoc "Predicate function"
  @type predicate :: (any() -> boolean())

  # ===========================================================================
  # Sample-Transform Composition
  # ===========================================================================

  @doc """
  Compose sampling with transformation into a single sampler function.

  Creates a zero-argument function that samples from a distribution
  and immediately applies a transformation.

  ## Parameters

  - `distribution` - Distribution atom or struct
  - `transform` - Function to apply to each sample
  - `opts` - Distribution parameters

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.{Composers, Transformers}
      iex> # Log-normal via normal + exp
      iex> log_normal = Composers.sample_then(:normal, Transformers.exp_transform(), mean: 0, std: 1)
      iex> sample = log_normal.()
      iex> sample > 0
      true

      iex> alias PrismaticMonteCarlo.Core.Lambda.{Composers, Transformers}
      iex> # Folded normal (half-normal)
      iex> half_normal = Composers.sample_then(:normal, Transformers.abs_transform(), mean: 0, std: 1)
      iex> sample = half_normal.()
      iex> sample >= 0
      true
  """
  @spec sample_then(atom() | struct(), transformer(), keyword()) :: sampler()
  def sample_then(distribution, transform, opts \\ []) when is_function(transform, 1) do
    fn ->
      distribution
      |> MC.sample(opts)
      |> transform.()
    end
  end

  @doc """
  Compose sampling with multiple transformations.

  Creates a sampler that applies a chain of transformations
  to each generated sample.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.{Composers, Transformers}
      iex> transforms = [
      ...>   Transformers.abs_transform(),
      ...>   Transformers.log_transform(),
      ...>   Transformers.scale(2)
      ...> ]
      iex> sampler = Composers.sample_chain(:exponential, transforms, lambda: 1)
      iex> is_function(sampler, 0)
      true
  """
  @spec sample_chain(atom() | struct(), [transformer()], keyword()) :: sampler()
  def sample_chain(distribution, transforms, opts \\ []) when is_list(transforms) do
    combined = Combinators.chain(transforms)
    sample_then(distribution, combined, opts)
  end

  @doc """
  Create a parameterized sampler factory.

  Returns a function that accepts parameters and returns a sampler.
  Useful for creating families of related samplers.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> normal_factory = Composers.sampler_factory(:normal, [:mean, :std])
      iex> standard_normal = normal_factory.(0, 1)
      iex> is_function(standard_normal, 0)
      true
  """
  @spec sampler_factory(atom() | struct(), [atom()]) :: (... -> sampler())
  def sampler_factory(distribution, param_names) when is_list(param_names) do
    fn_arity = length(param_names)

    case fn_arity do
      0 ->
        fn -> MC.sample(distribution, []) end

      1 ->
        fn p1 ->
          opts = [{Enum.at(param_names, 0), p1}]
          fn -> MC.sample(distribution, opts) end
        end

      2 ->
        fn p1, p2 ->
          opts = [
            {Enum.at(param_names, 0), p1},
            {Enum.at(param_names, 1), p2}
          ]

          fn -> MC.sample(distribution, opts) end
        end

      3 ->
        fn p1, p2, p3 ->
          opts = [
            {Enum.at(param_names, 0), p1},
            {Enum.at(param_names, 1), p2},
            {Enum.at(param_names, 2), p3}
          ]

          fn -> MC.sample(distribution, opts) end
        end

      _ ->
        # Generic case for more parameters
        fn params_tuple ->
          params_list = Tuple.to_list(params_tuple)

          opts =
            param_names
            |> Enum.zip(params_list)

          fn -> MC.sample(distribution, opts) end
        end
    end
  end

  # ===========================================================================
  # Pipeline Building
  # ===========================================================================

  @doc """
  Build a transformation pipeline from a list of functions.

  Functions are applied in order (first function applied first).

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.{Composers, Transformers}
      iex> pipeline = Composers.pipeline([
      ...>   Transformers.shift(-50),
      ...>   Transformers.scale(0.1),
      ...>   Transformers.clamp(-1, 1)
      ...> ])
      iex> pipeline.(100)
      1
  """
  @spec pipeline([transformer()]) :: transformer()
  def pipeline(transforms) when is_list(transforms) do
    Combinators.chain(transforms)
  end

  @doc """
  Build a named pipeline for debugging/inspection.

  Returns a function that can optionally log its steps.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.{Composers, Transformers}
      iex> steps = [
      ...>   {:center, Transformers.shift(-50)},
      ...>   {:normalize, Transformers.scale(0.1)},
      ...>   {:bound, Transformers.clamp(-1, 1)}
      ...> ]
      iex> {pipeline, _names} = Composers.named_pipeline(steps)
      iex> pipeline.(100)
      1
  """
  @spec named_pipeline([{atom(), transformer()}]) :: {transformer(), [atom()]}
  def named_pipeline(named_steps) when is_list(named_steps) do
    {names, transforms} = Enum.unzip(named_steps)
    {pipeline(transforms), names}
  end

  @doc """
  Build a conditional pipeline that applies different transforms based on predicates.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.{Composers, Transformers}
      iex> cond_pipeline = Composers.conditional_pipeline([
      ...>   {fn x -> x < 0 end, Transformers.abs_transform()},
      ...>   {fn x -> x > 100 end, Transformers.clamp(0, 100)},
      ...>   {fn _ -> true end, fn x -> x end}  # Default: identity
      ...> ])
      iex> cond_pipeline.(-5)
      5
      iex> cond_pipeline.(150)
      100
      iex> cond_pipeline.(50)
      50
  """
  @spec conditional_pipeline([{predicate(), transformer()}]) :: transformer()
  def conditional_pipeline(conditions) when is_list(conditions) do
    fn x ->
      case Enum.find(conditions, fn {pred, _} -> pred.(x) end) do
        {_, transform} -> transform.(x)
        nil -> x
      end
    end
  end

  @doc """
  Build a branching pipeline that applies different pipelines to different inputs.

  Uses a classifier function to determine which pipeline to use.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.{Composers, Transformers}
      iex> classifier = fn x -> if x >= 0, do: :positive, else: :negative end
      iex> branches = %{
      ...>   positive: Composers.pipeline([Transformers.sqrt_transform()]),
      ...>   negative: Composers.pipeline([Transformers.abs_transform(), Transformers.sqrt_transform()])
      ...> }
      iex> branching = Composers.branching_pipeline(classifier, branches)
      iex> branching.(16) |> Float.round(1)
      4.0
      iex> branching.(-16) |> Float.round(1)
      4.0
  """
  @spec branching_pipeline((any() -> atom()), %{atom() => transformer()}) :: transformer()
  def branching_pipeline(classifier, branches)
      when is_function(classifier, 1) and is_map(branches) do
    fn x ->
      branch_key = classifier.(x)
      transform = Map.get(branches, branch_key, Combinators.identity())
      transform.(x)
    end
  end

  # ===========================================================================
  # Stream Composition
  # ===========================================================================

  @doc """
  Create a sample stream from a distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> stream = Composers.samples(:uniform, min: 0, max: 1)
      iex> stream |> Enum.take(5) |> length()
      5
  """
  @spec samples(atom() | struct(), keyword()) :: Enumerable.t()
  def samples(distribution, opts \\ []) do
    Stream.repeatedly(fn -> MC.sample(distribution, opts) end)
  end

  @doc """
  Apply transformation to each sample in a stream.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.{Composers, Transformers}
      iex> stream = Composers.samples(:normal, mean: 0, std: 1)
      ...>          |> Composers.map_samples(Transformers.abs_transform())
      iex> stream |> Enum.take(10) |> Enum.all?(&(&1 >= 0))
      true
  """
  @spec map_samples(Enumerable.t(), transformer()) :: Enumerable.t()
  @doc """
  Maps samples given stream and given transform.

    iex> PrismaticMonteCarlo.Core.Lambda.Composers.map_samples(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Composers.map_samples(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Composers.map_samples(arg_3, arg_3)
    result
  """
  def map_samples(stream, transform) when is_function(transform, 1) do
    Stream.map(stream, transform)
  end

  @doc """
  Filter samples in a stream by predicate.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> stream = Composers.samples(:normal, mean: 0, std: 1)
      ...>          |> Composers.filter_samples(fn x -> x > 0 end)
      iex> stream |> Enum.take(10) |> Enum.all?(&(&1 > 0))
      true
  """
  @spec filter_samples(Enumerable.t(), predicate()) :: Enumerable.t()
  @doc """
  Filters samples given stream and given predicate.

    iex> PrismaticMonteCarlo.Core.Lambda.Composers.filter_samples(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Composers.filter_samples(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Composers.filter_samples(arg_3, arg_3)
    result
  """
  def filter_samples(stream, predicate) when is_function(predicate, 1) do
    Stream.filter(stream, predicate)
  end

  @doc """
  Reduce samples in a stream with an accumulator.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> sum = Composers.samples(:uniform, min: 0, max: 1)
      ...>       |> Enum.take(100)
      ...>       |> Composers.reduce_samples(0, fn x, acc -> x + acc end)
      iex> sum > 0
      true
  """
  @spec reduce_samples(Enumerable.t(), any(), reducer()) :: any()
  @doc """
  Reduces samples given stream and given initial and given reducer.

    iex> PrismaticMonteCarlo.Core.Lambda.Composers.reduce_samples(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Composers.reduce_samples(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Composers.reduce_samples(arg_3, arg_3, arg_3)
    result
  """
  def reduce_samples(stream, initial, reducer) when is_function(reducer, 2) do
    Enum.reduce(stream, initial, reducer)
  end

  @doc """
  Take n samples from a stream.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> Composers.samples(:uniform, min: 0, max: 1) |> Composers.take(5) |> length()
      5
  """
  @spec take(Enumerable.t(), non_neg_integer()) :: [any()]
  def take(stream, n), do: Enum.take(stream, n)

  @doc """
  Batch samples into chunks for efficient processing.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> batches = Composers.samples(:normal, mean: 0, std: 1)
      ...>           |> Composers.batch(100)
      ...>           |> Enum.take(3)
      iex> length(batches)
      3
      iex> batches |> hd() |> length()
      100
  """
  @spec batch(Enumerable.t(), pos_integer()) :: Enumerable.t()
  def batch(stream, size) when size > 0 do
    Stream.chunk_every(stream, size)
  end

  # ===========================================================================
  # Statistical Composition
  # ===========================================================================

  @doc """
  Compose sampling with statistics computation.

  Returns a function that generates samples and computes statistics.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> sampler_with_stats = Composers.with_stats(:normal, 1000, mean: 0, std: 1)
      iex> result = sampler_with_stats.()
      iex> Map.has_key?(result, :mean)
      true
      iex> Map.has_key?(result, :std_dev)
      true
  """
  @spec with_stats(atom() | struct(), pos_integer(), keyword()) :: (-> map())
  def with_stats(distribution, n, opts \\ []) when n > 0 do
    fn ->
      samples = MC.sample_n(distribution, n, opts)
      compute_statistics(samples)
    end
  end

  @doc """
  Create a sampler that tracks running statistics.

  Returns `{sample, running_stats}` for each call.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> {sampler, get_stats} = Composers.tracked_sampler(:normal, mean: 0, std: 1)
      iex> _sample1 = sampler.()
      iex> _sample2 = sampler.()
      iex> stats = get_stats.()
      iex> stats.n
      2
  """
  @spec tracked_sampler(atom() | struct(), keyword()) :: {(-> number()), (-> map())}
  def tracked_sampler(distribution, opts \\ []) do
    agent =
      Agent.start_link(fn ->
        %{n: 0, mean: 0.0, m2: 0.0, min: nil, max: nil}
      end)

    case agent do
      {:ok, pid} ->
        sampler = fn ->
          sample = MC.sample(distribution, opts)
          update_running_stats(pid, sample)
          sample
        end

        get_stats = fn ->
          Agent.get(pid, fn state ->
            finalize_stats(state)
          end)
        end

        {sampler, get_stats}

      {:error, _} ->
        # Fallback without tracking
        {fn -> MC.sample(distribution, opts) end, fn -> %{} end}
    end
  end

  defp update_running_stats(pid, sample) do
    Agent.update(pid, fn state ->
      n = state.n + 1
      delta = sample - state.mean
      mean = state.mean + delta / n
      delta2 = sample - mean
      m2 = state.m2 + delta * delta2

      %{
        n: n,
        mean: mean,
        m2: m2,
        min: if(state.min == nil, do: sample, else: min(state.min, sample)),
        max: if(state.max == nil, do: sample, else: max(state.max, sample))
      }
    end)
  end

  defp finalize_stats(%{n: 0}),
    do: %{n: 0, mean: 0.0, variance: 0.0, std_dev: 0.0, min: nil, max: nil}

  defp finalize_stats(state) do
    variance = if state.n > 1, do: state.m2 / (state.n - 1), else: 0.0

    %{
      n: state.n,
      mean: state.mean,
      variance: variance,
      std_dev: :math.sqrt(variance),
      min: state.min,
      max: state.max
    }
  end

  defp compute_statistics([]),
    do: %{n: 0, mean: 0.0, variance: 0.0, std_dev: 0.0, min: nil, max: nil}

  defp compute_statistics(samples) do
    n = length(samples)
    mean = Enum.sum(samples) / n

    variance =
      if n > 1 do
        Enum.reduce(samples, 0.0, fn x, acc -> acc + (x - mean) * (x - mean) end) / (n - 1)
      else
        0.0
      end

    %{
      n: n,
      mean: mean,
      variance: variance,
      std_dev: :math.sqrt(variance),
      min: Enum.min(samples),
      max: Enum.max(samples)
    }
  end

  # ===========================================================================
  # Monte Carlo Composition
  # ===========================================================================

  @doc """
  Compose a complete Monte Carlo simulation.

  Takes a model function, parameter generator, and aggregator
  to create a reusable simulation runner.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> model = fn params -> params.price * (1 + params.return) end
      iex> param_gen = fn ->
      ...>   %{price: 100, return: :rand.uniform() * 0.2 - 0.1}
      ...> end
      iex> aggregator = fn results -> Enum.sum(results) / length(results) end
      iex> simulation = Composers.monte_carlo(model, param_gen, aggregator)
      iex> result = simulation.(1000)
      iex> is_float(result)
      true
  """
  @spec monte_carlo(
          (map() -> number()),
          (-> map()),
          ([number()] -> any())
        ) :: (pos_integer() -> any())
  def monte_carlo(model, param_generator, aggregator)
      when is_function(model, 1) and is_function(param_generator, 0) and
             is_function(aggregator, 1) do
    fn n ->
      results =
        for _ <- 1..n do
          params = param_generator.()
          model.(params)
        end

      aggregator.(results)
    end
  end

  @doc """
  Create a Monte Carlo expectation estimator.

  Returns a function that estimates E[f(X)] where X follows the given distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> # Estimate E[X^2] for standard normal (should be ~1)
      iex> estimator = Composers.expectation(:normal, fn x -> x * x end, mean: 0, std: 1)
      iex> result = estimator.(10000)
      iex> abs(result - 1.0) < 0.1
      true
  """
  @spec expectation(atom() | struct(), transformer(), keyword()) :: (pos_integer() -> float())
  def expectation(distribution, transform, opts \\ []) when is_function(transform, 1) do
    fn n ->
      samples =
        for _ <- 1..n do
          distribution
          |> MC.sample(opts)
          |> transform.()
        end

      Enum.sum(samples) / n
    end
  end

  @doc """
  Create a Monte Carlo probability estimator.

  Returns a function that estimates P(predicate(X)) where X follows the given distribution.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> # Estimate P(X > 0) for standard normal (should be ~0.5)
      iex> prob_estimator = Composers.probability(:normal, fn x -> x > 0 end, mean: 0, std: 1)
      iex> result = prob_estimator.(10000)
      iex> abs(result - 0.5) < 0.05
      true
  """
  @spec probability(atom() | struct(), predicate(), keyword()) :: (pos_integer() -> float())
  def probability(distribution, predicate, opts \\ []) when is_function(predicate, 1) do
    fn n ->
      count =
        for _ <- 1..n, reduce: 0 do
          acc ->
            sample = MC.sample(distribution, opts)
            if predicate.(sample), do: acc + 1, else: acc
        end

      count / n
    end
  end

  # ===========================================================================
  # Parallel Composition
  # ===========================================================================

  @doc """
  Create a parallel sampler that generates batches using multiple tasks.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> parallel_sampler = Composers.parallel_sampler(:normal, 4, 1000, mean: 0, std: 1)
      iex> samples = parallel_sampler.()
      iex> length(samples)
      4000
  """
  @spec parallel_sampler(atom() | struct(), pos_integer(), pos_integer(), keyword()) ::
          (-> [number()])
  def parallel_sampler(distribution, num_workers, samples_per_worker, opts \\ [])
      when num_workers > 0 and samples_per_worker > 0 do
    fn ->
      tasks =
        for _ <- 1..num_workers do
          Task.async(fn ->
            MC.sample_n(distribution, samples_per_worker, opts)
          end)
        end

      tasks
      |> Task.await_many(30_000)
      |> List.flatten()
    end
  end

  @doc """
  Compose a parallel Monte Carlo simulation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Composers
      iex> model = fn params -> params.value * 2 end
      iex> param_gen = fn -> %{value: :rand.uniform()} end
      iex> simulation = Composers.parallel_monte_carlo(model, param_gen, 4)
      iex> results = simulation.(1000)  # 1000 per worker = 4000 total
      iex> length(results)
      4000
  """
  @spec parallel_monte_carlo(
          (map() -> number()),
          (-> map()),
          pos_integer()
        ) :: (pos_integer() -> [number()])
  def parallel_monte_carlo(model, param_generator, num_workers)
      when is_function(model, 1) and is_function(param_generator, 0) and num_workers > 0 do
    fn iterations_per_worker ->
      tasks =
        for _ <- 1..num_workers do
          Task.async(fn ->
            for _ <- 1..iterations_per_worker do
              params = param_generator.()
              model.(params)
            end
          end)
        end

      tasks
      |> Task.await_many(60_000)
      |> List.flatten()
    end
  end
end
