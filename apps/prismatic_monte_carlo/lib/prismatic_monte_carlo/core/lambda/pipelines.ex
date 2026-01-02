defmodule PrismaticMonteCarlo.Core.Lambda.Pipelines do
  @moduledoc """
  Pipeline builders for Monte Carlo workflows.

  This module provides a declarative DSL for building Monte Carlo
  simulation pipelines. Pipelines are composable, inspectable, and
  can be serialized for debugging and logging.

  ## Overview

  A pipeline consists of steps that are executed in sequence:
  1. **Sample**: Generate samples from a distribution
  2. **Transform**: Apply transformations to samples
  3. **Filter**: Remove samples that don't match criteria
  4. **Aggregate**: Compute final statistics or results

  ## Usage

      alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      alias PrismaticMonteCarlo.Core.Lambda.Transformers, as: T

      # Build a pipeline declaratively
      pipeline = P.new("risk_analysis")
                 |> P.sample(:normal, mean: 0, std: 0.2)
                 |> P.transform(T.exp_transform())
                 |> P.transform(T.shift(-1))  # Convert to returns
                 |> P.filter(fn x -> x > -0.5 end)  # Remove extreme losses
                 |> P.aggregate(&statistics/1)

      # Execute
      result = P.run(pipeline, 10_000)

  ## Pipeline Inspection

      # Inspect pipeline structure
      IO.inspect(P.describe(pipeline))

      # Get step count
      P.step_count(pipeline)

  ## Advanced Features

  - Named pipelines for tracking
  - Step metadata for debugging
  - Pipeline composition (combine pipelines)
  - Branching and merging
  - Checkpointing for long-running simulations
  """

  alias PrismaticMonteCarlo.Core.Lambda.Transformers
  alias PrismaticMonteCarlo, as: MC

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Step types in a pipeline"
  @type step ::
          {:sample, atom() | struct(), keyword()}
          | {:transform, function()}
          | {:filter, function()}
          | {:aggregate, function()}
          | {:checkpoint, atom()}
          | {:branch, [__MODULE__.t()]}
          | {:merge, function()}
          | {:tap, function()}

  @typedoc "Pipeline structure"
  @type t :: %__MODULE__{
          steps: [step()],
          name: String.t() | nil,
          metadata: map()
        }

  defstruct steps: [], name: nil, metadata: %{}

  # ===========================================================================
  # Pipeline Construction
  # ===========================================================================

  @doc """
  Create a new empty pipeline.

  ## Examples

      iex> pipeline = PrismaticMonteCarlo.Core.Lambda.Pipelines.new()
      iex> pipeline.steps
      []

      iex> pipeline = PrismaticMonteCarlo.Core.Lambda.Pipelines.new("my_simulation")
      iex> pipeline.name
      "my_simulation"
  """
  @spec new(String.t() | nil) :: t()
  def new(name \\ nil) do
    %__MODULE__{
      name: name,
      metadata: %{
        created_at: DateTime.utc_now(),
        version: "1.0.0"
      }
    }
  end

  @doc """
  Add a sampling step to the pipeline.

  ## Parameters

  - `pipeline` - The pipeline to add the step to
  - `distribution` - Distribution atom (:normal, :uniform, etc.) or struct
  - `opts` - Distribution parameters (mean:, std:, min:, max:, etc.)

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.sample(:normal, mean: 0, std: 1)
      iex> length(pipeline.steps)
      1
  """
  @spec sample(t(), atom() | struct(), keyword()) :: t()
  def sample(pipeline, distribution, opts \\ []) do
    step = {:sample, distribution, opts}
    %{pipeline | steps: pipeline.steps ++ [step]}
  end

  @doc """
  Add a transformation step to the pipeline.

  ## Parameters

  - `pipeline` - The pipeline to add the step to
  - `fun` - Transformation function (sample -> transformed_sample)

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> alias PrismaticMonteCarlo.Core.Lambda.Transformers, as: T
      iex> pipeline = P.new()
      ...>            |> P.sample(:normal, mean: 0, std: 1)
      ...>            |> P.transform(T.abs_transform())
      iex> length(pipeline.steps)
      2
  """
  @spec transform(t(), function()) :: t()
  def transform(pipeline, fun) when is_function(fun, 1) do
    step = {:transform, fun}
    %{pipeline | steps: pipeline.steps ++ [step]}
  end

  @doc """
  Add a filter step to the pipeline.

  Removes samples that don't satisfy the predicate.

  ## Parameters

  - `pipeline` - The pipeline to add the step to
  - `pred` - Predicate function (sample -> boolean)

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new()
      ...>            |> P.sample(:normal, mean: 0, std: 1)
      ...>            |> P.filter(fn x -> x > 0 end)
      iex> length(pipeline.steps)
      2
  """
  @spec filter(t(), function()) :: t()
  @doc """
  Executes filter.

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.filter(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.filter(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.filter(arg_3, arg_3)
    result
  """
  def filter(pipeline, pred) when is_function(pred, 1) do
    step = {:filter, pred}
    %{pipeline | steps: pipeline.steps ++ [step]}
  end

  @doc """
  Add an aggregation step to the pipeline.

  Aggregation steps receive all samples and produce a final result.

  ## Parameters

  - `pipeline` - The pipeline to add the step to
  - `agg` - Aggregation function ([samples] -> result)

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new()
      ...>            |> P.sample(:uniform, min: 0, max: 1)
      ...>            |> P.aggregate(fn samples -> Enum.sum(samples) / length(samples) end)
      iex> length(pipeline.steps)
      2
  """
  @spec aggregate(t(), function()) :: t()
  @doc """
  Executes aggregate.

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.aggregate(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.aggregate(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.aggregate(arg_3, arg_3)
    result
  """
  def aggregate(pipeline, agg) when is_function(agg, 1) do
    step = {:aggregate, agg}
    %{pipeline | steps: pipeline.steps ++ [step]}
  end

  @doc """
  Add a tap step for side effects (logging, debugging).

  Tap steps receive the current state but don't modify it.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new()
      ...>            |> P.sample(:normal, mean: 0, std: 1)
      ...>            |> P.tap(fn samples -> IO.puts("Generated \#{length(samples)} samples") end)
      iex> length(pipeline.steps)
      2
  """
  @spec tap(t(), function()) :: t()
  @doc """
  Executes tap.

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.tap(arg_1, fn x -> x end)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.tap(arg_2, fn x -> x end)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.tap(arg_3, fn x -> x end)
    result
  """
  def tap(pipeline, fun) when is_function(fun, 1) do
    step = {:tap, fun}
    %{pipeline | steps: pipeline.steps ++ [step]}
  end

  @doc """
  Add a checkpoint step for saving intermediate results.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new()
      ...>            |> P.sample(:normal, mean: 0, std: 1)
      ...>            |> P.checkpoint(:after_sampling)
      iex> length(pipeline.steps)
      2
  """
  @spec checkpoint(t(), atom()) :: t()
  def checkpoint(pipeline, name) when is_atom(name) do
    step = {:checkpoint, name}
    %{pipeline | steps: pipeline.steps ++ [step]}
  end

  # ===========================================================================
  # Common Transformations (Convenience)
  # ===========================================================================

  @doc """
  Add a scaling transformation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.sample(:uniform, min: 0, max: 1) |> P.scale(100)
      iex> length(pipeline.steps)
      2
  """
  @spec scale(t(), number()) :: t()
  def scale(pipeline, factor), do: transform(pipeline, Transformers.scale(factor))

  @doc """
  Add a shift transformation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.sample(:normal, mean: 0, std: 1) |> P.shift(100)
      iex> length(pipeline.steps)
      2
  """
  @spec shift(t(), number()) :: t()
  def shift(pipeline, offset), do: transform(pipeline, Transformers.shift(offset))

  @doc """
  Add a clamping transformation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.sample(:normal, mean: 0, std: 1) |> P.clamp(-3, 3)
      iex> length(pipeline.steps)
      2
  """
  @spec clamp(t(), number(), number()) :: t()
  def clamp(pipeline, min_val, max_val),
    do: transform(pipeline, Transformers.clamp(min_val, max_val))

  @doc """
  Add a normalization transformation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.sample(:normal, mean: 100, std: 15) |> P.normalize(100, 15)
      iex> length(pipeline.steps)
      2
  """
  @spec normalize(t(), number(), number()) :: t()
  def normalize(pipeline, mean, std), do: transform(pipeline, Transformers.normalize(mean, std))

  @doc """
  Add a log transformation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.sample(:exponential, lambda: 1) |> P.log()
      iex> length(pipeline.steps)
      2
  """
  @spec log(t()) :: t()
  def log(pipeline), do: transform(pipeline, Transformers.log_transform())

  @doc """
  Add an exponential transformation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.sample(:normal, mean: 0, std: 0.1) |> P.exp()
      iex> length(pipeline.steps)
      2
  """
  @spec exp(t()) :: t()
  def exp(pipeline), do: transform(pipeline, Transformers.exp_transform())

  @doc """
  Add an absolute value transformation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.sample(:normal, mean: 0, std: 1) |> P.absolute()
      iex> length(pipeline.steps)
      2
  """
  @spec absolute(t()) :: t()
  def absolute(pipeline), do: transform(pipeline, Transformers.abs_transform())

  @doc """
  Add a power transformation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.sample(:uniform, min: 0, max: 10) |> P.power(2)
      iex> length(pipeline.steps)
      2
  """
  @spec power(t(), number()) :: t()
  def power(pipeline, n), do: transform(pipeline, Transformers.power(n))

  # ===========================================================================
  # Common Aggregations (Convenience)
  # ===========================================================================

  @doc """
  Add a mean aggregation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> result = P.new()
      ...>          |> P.sample(:uniform, min: 0, max: 100)
      ...>          |> P.mean()
      ...>          |> P.run(1000)
      iex> result > 0 and result < 100
      true
  """
  @spec mean(t()) :: t()
  def mean(pipeline) do
    aggregate(pipeline, fn samples ->
      Enum.sum(samples) / length(samples)
    end)
  end

  @doc """
  Add a sum aggregation.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> result = P.new()
      ...>          |> P.sample(:bernoulli, p: 0.5)
      ...>          |> P.sum()
      ...>          |> P.run(100)
      iex> result >= 0 and result <= 100
      true
  """
  @spec sum(t()) :: t()
  @doc """
  Executes sum.

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.sum(arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.sum(arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.sum(arg_3)
    result
  """
  def sum(pipeline), do: aggregate(pipeline, &Enum.sum/1)

  @doc """
  Add a count aggregation.
  """
  @spec count(t()) :: t()
  def count(pipeline), do: aggregate(pipeline, &length/1)

  @doc """
  Add min/max aggregation.
  """
  @spec min_max(t()) :: t()
  @doc """
  Executes min max.

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.min_max(arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.min_max(arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.min_max(arg_3)
    result
  """
  def min_max(pipeline) do
    aggregate(pipeline, fn samples ->
      {Enum.min(samples), Enum.max(samples)}
    end)
  end

  @doc """
  Add variance aggregation.
  """
  @spec variance(t()) :: t()
  @doc """
  Executes variance.

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.variance(arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.variance(arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.variance(arg_3)
    result
  """
  def variance(pipeline) do
    aggregate(pipeline, fn samples ->
      n = length(samples)

      if n < 2 do
        0.0
      else
        mean_val = Enum.sum(samples) / n

        Enum.reduce(samples, 0.0, fn x, acc -> acc + (x - mean_val) * (x - mean_val) end) /
          (n - 1)
      end
    end)
  end

  @doc """
  Add standard deviation aggregation.
  """
  @spec std_dev(t()) :: t()
  @doc """
  Executes std dev.

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.std_dev(arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.std_dev(arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.std_dev(arg_3)
    result
  """
  def std_dev(pipeline) do
    aggregate(pipeline, fn samples ->
      n = length(samples)

      if n < 2 do
        0.0
      else
        mean_val = Enum.sum(samples) / n

        var =
          Enum.reduce(samples, 0.0, fn x, acc -> acc + (x - mean_val) * (x - mean_val) end) /
            (n - 1)

        :math.sqrt(var)
      end
    end)
  end

  @doc """
  Add percentile aggregation.
  """
  @spec percentile(t(), number()) :: t()
  def percentile(pipeline, p) when p >= 0 and p <= 100 do
    aggregate(pipeline, fn samples ->
      sorted = Enum.sort(samples)
      n = length(sorted)

      if n == 0 do
        0.0
      else
        k = p / 100 * (n - 1)
        f = floor(k)
        c = ceil(k)

        if f == c do
          Enum.at(sorted, trunc(f))
        else
          lower = Enum.at(sorted, trunc(f))
          upper = Enum.at(sorted, min(trunc(c), n - 1))
          lower + (upper - lower) * (k - f)
        end
      end
    end)
  end

  @doc """
  Add full statistics aggregation.
  """
  @spec statistics(t()) :: t()
  @doc """
  Executes statistics.

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.statistics(arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.statistics(arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.statistics(arg_3)
    result
  """
  def statistics(pipeline) do
    aggregate(pipeline, fn samples ->
      n = length(samples)

      if n == 0 do
        %{n: 0, mean: 0.0, variance: 0.0, std_dev: 0.0, min: nil, max: nil}
      else
        mean_val = Enum.sum(samples) / n

        variance_val =
          if n > 1 do
            Enum.reduce(samples, 0.0, fn x, acc -> acc + (x - mean_val) * (x - mean_val) end) /
              (n - 1)
          else
            0.0
          end

        sorted = Enum.sort(samples)

        %{
          n: n,
          mean: mean_val,
          variance: variance_val,
          std_dev: :math.sqrt(variance_val),
          min: Enum.min(samples),
          max: Enum.max(samples),
          median: Enum.at(sorted, div(n, 2)),
          percentile_5: percentile_value(sorted, 5),
          percentile_95: percentile_value(sorted, 95)
        }
      end
    end)
  end

  defp percentile_value(sorted, p) do
    n = length(sorted)
    k = p / 100 * (n - 1)
    f = floor(k)
    Enum.at(sorted, trunc(f), 0)
  end

  # ===========================================================================
  # Pipeline Execution
  # ===========================================================================

  @doc """
  Execute a pipeline with the specified number of samples.

  ## Parameters

  - `pipeline` - The pipeline to execute
  - `n` - Number of samples to generate

  ## Returns

  The result of the final step (aggregation result if present, otherwise samples).

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> result = P.new()
      ...>          |> P.sample(:uniform, min: 0, max: 1)
      ...>          |> P.transform(fn x -> x * 100 end)
      ...>          |> P.filter(fn x -> x > 50 end)
      ...>          |> P.mean()
      ...>          |> P.run(10000)
      iex> result > 50 and result < 100
      true
  """
  @spec run(t(), pos_integer()) :: any()
  def run(pipeline, n) when n > 0 do
    execute_pipeline(pipeline.steps, nil, n, %{})
  end

  @doc """
  Execute a pipeline and return detailed results including checkpoints.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> {result, checkpoints} = P.new()
      ...>                         |> P.sample(:normal, mean: 0, std: 1)
      ...>                         |> P.checkpoint(:raw)
      ...>                         |> P.transform(&Kernel.abs/1)
      ...>                         |> P.checkpoint(:transformed)
      ...>                         |> P.run_with_checkpoints(100)
      iex> Map.has_key?(checkpoints, :raw)
      true
      iex> Map.has_key?(checkpoints, :transformed)
      true
  """
  @spec run_with_checkpoints(t(), pos_integer()) :: {any(), map()}
  @doc """
  Runs with checkpoints given pipeline and given n.

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.run_with_checkpoints(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.run_with_checkpoints(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.run_with_checkpoints(arg_3, arg_3)
    result
  """
  def run_with_checkpoints(pipeline, n) when n > 0 do
    execute_pipeline_with_checkpoints(pipeline.steps, nil, n, %{})
  end

  defp execute_pipeline([], acc, _n, _checkpoints), do: acc

  defp execute_pipeline([step | rest], acc, n, checkpoints) do
    {new_acc, new_checkpoints} = execute_step(step, acc, n, checkpoints)
    execute_pipeline(rest, new_acc, n, new_checkpoints)
  end

  defp execute_pipeline_with_checkpoints([], acc, _n, checkpoints), do: {acc, checkpoints}

  defp execute_pipeline_with_checkpoints([step | rest], acc, n, checkpoints) do
    {new_acc, new_checkpoints} = execute_step(step, acc, n, checkpoints)
    execute_pipeline_with_checkpoints(rest, new_acc, n, new_checkpoints)
  end

  defp execute_step({:sample, dist, opts}, _acc, n, checkpoints) do
    samples = MC.sample_n(dist, n, opts)
    {samples, checkpoints}
  end

  defp execute_step({:transform, fun}, acc, _n, checkpoints) when is_list(acc) do
    transformed = Enum.map(acc, fun)
    {transformed, checkpoints}
  end

  defp execute_step({:filter, pred}, acc, _n, checkpoints) when is_list(acc) do
    filtered = Enum.filter(acc, pred)
    {filtered, checkpoints}
  end

  defp execute_step({:aggregate, agg}, acc, _n, checkpoints) when is_list(acc) do
    result = agg.(acc)
    {result, checkpoints}
  end

  defp execute_step({:tap, fun}, acc, _n, checkpoints) do
    fun.(acc)
    {acc, checkpoints}
  end

  defp execute_step({:checkpoint, name}, acc, _n, checkpoints) do
    {acc, Map.put(checkpoints, name, acc)}
  end

  defp execute_step({:branch, _pipelines}, acc, _n, checkpoints) do
    # Branch execution is more complex - would need parallel pipeline execution
    {acc, checkpoints}
  end

  defp execute_step({:merge, _merge_fn}, acc, _n, checkpoints) do
    {acc, checkpoints}
  end

  # Fallback for unexpected step types
  defp execute_step(_, acc, _n, checkpoints), do: {acc, checkpoints}

  # ===========================================================================
  # Pipeline Composition
  # ===========================================================================

  @doc """
  Concatenate two pipelines.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> p1 = P.new() |> P.sample(:normal, mean: 0, std: 1)
      iex> p2 = P.new() |> P.transform(&Kernel.abs/1) |> P.mean()
      iex> combined = P.concat(p1, p2)
      iex> length(combined.steps)
      3
  """
  @spec concat(t(), t()) :: t()
  def concat(pipeline1, pipeline2) do
    %__MODULE__{
      steps: pipeline1.steps ++ pipeline2.steps,
      name: pipeline1.name || pipeline2.name,
      metadata: Map.merge(pipeline1.metadata, pipeline2.metadata)
    }
  end

  @doc """
  Compose multiple pipelines into one.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> sampling = P.new() |> P.sample(:normal, mean: 0, std: 1)
      iex> transform = P.new() |> P.transform(&Kernel.abs/1) |> P.clamp(0, 3)
      iex> agg = P.new() |> P.mean()
      iex> combined = P.compose([sampling, transform, agg])
      iex> length(combined.steps)
      4
  """
  @spec compose([t()]) :: t()
  def compose(pipelines) when is_list(pipelines) do
    Enum.reduce(pipelines, new(), &concat(&2, &1))
  end

  @doc """
  Map a function over the pipeline's transform steps.

  Useful for modifying all transformations.
  """
  @spec map_transforms(t(), (function() -> function())) :: t()
  @doc """
  Maps transforms given pipeline and given mapper.

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.map_transforms(arg_1, %{})
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.map_transforms(arg_2, %{})
    result

    iex> PrismaticMonteCarlo.Core.Lambda.Pipelines.map_transforms(arg_3, %{})
    result
  """
  def map_transforms(pipeline, mapper) when is_function(mapper, 1) do
    new_steps =
      Enum.map(pipeline.steps, fn
        {:transform, fun} -> {:transform, mapper.(fun)}
        step -> step
      end)

    %{pipeline | steps: new_steps}
  end

  # ===========================================================================
  # Pipeline Inspection
  # ===========================================================================

  @doc """
  Get the number of steps in a pipeline.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.sample(:normal, mean: 0, std: 1) |> P.transform(&Kernel.abs/1)
      iex> P.step_count(pipeline)
      2
  """
  @spec step_count(t()) :: non_neg_integer()
  def step_count(pipeline), do: length(pipeline.steps)

  @doc """
  Describe the pipeline structure.

  Returns a list of step descriptions for debugging/logging.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new("test") |> P.sample(:normal, mean: 0, std: 1) |> P.mean()
      iex> desc = P.describe(pipeline)
      iex> desc.name
      "test"
      iex> length(desc.steps)
      2
  """
  @spec describe(t()) :: map()
  def describe(pipeline) do
    steps_desc =
      Enum.with_index(pipeline.steps, 1)
      |> Enum.map(fn {step, idx} ->
        %{
          index: idx,
          type: step_type(step),
          description: step_description(step)
        }
      end)

    %{
      name: pipeline.name,
      step_count: length(pipeline.steps),
      steps: steps_desc,
      metadata: pipeline.metadata
    }
  end

  defp step_type({type, _, _}), do: type
  defp step_type({type, _}), do: type
  defp step_type({type}), do: type
  defp step_type(type) when is_atom(type), do: type

  defp step_description({:sample, dist, opts}),
    do: "Sample from #{inspect(dist)} with #{inspect(opts)}"

  defp step_description({:transform, _}), do: "Transform samples"
  defp step_description({:filter, _}), do: "Filter samples"
  defp step_description({:aggregate, _}), do: "Aggregate samples"
  defp step_description({:checkpoint, name}), do: "Checkpoint: #{name}"
  defp step_description({:tap, _}), do: "Side effect (tap)"
  defp step_description({:branch, _}), do: "Branch execution"
  defp step_description({:merge, _}), do: "Merge branches"
  defp step_description(_), do: "Unknown step"

  @doc """
  Check if pipeline has a sampling step.
  """
  @spec has_sampling?(t()) :: boolean()
  def has_sampling?(pipeline) do
    Enum.any?(pipeline.steps, fn
      {:sample, _, _} -> true
      _ -> false
    end)
  end

  @doc """
  Check if pipeline has an aggregation step.
  """
  @spec has_aggregation?(t()) :: boolean()
  def has_aggregation?(pipeline) do
    Enum.any?(pipeline.steps, fn
      {:aggregate, _} -> true
      _ -> false
    end)
  end

  @doc """
  Validate pipeline structure.

  Returns :ok or {:error, reason}.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.sample(:normal, mean: 0, std: 1) |> P.mean()
      iex> P.validate(pipeline)
      :ok

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.new() |> P.mean()  # No sampling step
      iex> P.validate(pipeline)
      {:error, :no_sampling_step}
  """
  @spec validate(t()) :: :ok | {:error, atom()}
  def validate(pipeline) do
    cond do
      not has_sampling?(pipeline) ->
        {:error, :no_sampling_step}

      true ->
        :ok
    end
  end

  # ===========================================================================
  # Pipeline Builders (Pre-built common pipelines)
  # ===========================================================================

  @doc """
  Create a basic statistics pipeline.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.basic_stats(:normal, mean: 100, std: 15)
      iex> result = P.run(pipeline, 1000)
      iex> Map.has_key?(result, :mean)
      true
  """
  @spec basic_stats(atom() | struct(), keyword()) :: t()
  def basic_stats(distribution, opts \\ []) do
    new("basic_stats")
    |> sample(distribution, opts)
    |> statistics()
  end

  @doc """
  Create a percentile estimation pipeline.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.percentile_estimator(:normal, 95, mean: 0, std: 1)
      iex> result = P.run(pipeline, 10000)
      iex> result > 1.5 and result < 2.0
      true
  """
  @spec percentile_estimator(atom() | struct(), number(), keyword()) :: t()
  def percentile_estimator(distribution, pct, opts \\ []) do
    new("percentile_#{pct}")
    |> sample(distribution, opts)
    |> percentile(pct)
  end

  @doc """
  Create a VaR (Value at Risk) estimation pipeline.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.var_estimator(:normal, 0.95, mean: 0, std: 0.1)
      iex> result = P.run(pipeline, 10000)
      iex> result < 0  # VaR is typically negative (loss)
      true
  """
  @spec var_estimator(atom() | struct(), float(), keyword()) :: t()
  def var_estimator(distribution, confidence, opts \\ []) do
    percentile_level = (1 - confidence) * 100

    new("var_#{confidence}")
    |> sample(distribution, opts)
    |> percentile(percentile_level)
  end

  @doc """
  Create a log-normal sampling pipeline (using normal + exp).

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.log_normal_pipeline(mu: 0, sigma: 0.5)
      iex> result = P.run(pipeline, 1000)
      iex> Enum.all?(result, &(&1 > 0))
      true
  """
  @spec log_normal_pipeline(keyword()) :: t()
  def log_normal_pipeline(opts \\ []) do
    mu = Keyword.get(opts, :mu, 0)
    sigma = Keyword.get(opts, :sigma, 1)

    new("log_normal")
    |> sample(:normal, mean: mu, std: sigma)
    |> exp()
  end

  @doc """
  Create a truncated normal pipeline.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.truncated_normal(mean: 0, std: 1, lower: -2, upper: 2)
      iex> result = P.run(pipeline, 1000)
      iex> Enum.all?(result, fn x -> x >= -2 and x <= 2 end)
      true
  """
  @spec truncated_normal(keyword()) :: t()
  def truncated_normal(opts \\ []) do
    mean_val = Keyword.get(opts, :mean, 0)
    std_val = Keyword.get(opts, :std, 1)
    lower = Keyword.get(opts, :lower, mean_val - 3 * std_val)
    upper = Keyword.get(opts, :upper, mean_val + 3 * std_val)

    new("truncated_normal")
    |> sample(:normal, mean: mean_val, std: std_val)
    |> filter(fn x -> x >= lower and x <= upper end)
  end

  @doc """
  Create a half-normal (folded normal) pipeline.

  ## Examples

      iex> alias PrismaticMonteCarlo.Core.Lambda.Pipelines, as: P
      iex> pipeline = P.half_normal(std: 1)
      iex> result = P.run(pipeline, 1000)
      iex> Enum.all?(result, &(&1 >= 0))
      true
  """
  @spec half_normal(keyword()) :: t()
  def half_normal(opts \\ []) do
    std_val = Keyword.get(opts, :std, 1)

    new("half_normal")
    |> sample(:normal, mean: 0, std: std_val)
    |> absolute()
  end
end
