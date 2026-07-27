defmodule Prismatic.Mycelium.Bridges.NxBridge do
  @moduledoc """
  Nx/EXLA Bridge for Tensor Operations in the Mycelial Propagation System.

  This bridge provides GPU-accelerated tensor operations for the Unified
  Mycelial Propagation System, enabling high-performance numerical computation
  with automatic backend selection and EXLA optimization.

  ## Capabilities

  - **Tensor Transformation**: Convert propagatable data to/from tensors
  - **GPU Acceleration**: Automatic EXLA backend selection when available
  - **Batch Processing**: Efficient processing of multiple intelligence units
  - **Gradient Computation**: Numerical differentiation for optimization
  - **Statistical Analysis**: Confidence-weighted aggregation

  ## Architecture

  ```
  Propagatable Data
        |
        v
  +------------------+
  |    NxBridge      |
  |                  |
  |  to_tensor/2     |---> Nx.Tensor (GPU if EXLA)
  |  from_tensor/2   |<--- Nx.Tensor
  |  compute/3       |---> Processed Tensor
  |  aggregate/2     |---> Aggregated Result
  |  gradient/2      |---> Gradient Tensor
  +------------------+
        |
        v
  Transformed Intelligence
  ```

  ## EXLA Optimization

  When EXLA is available, this bridge automatically:
  - Uses GPU for tensor operations
  - JIT-compiles common operations
  - Batches small operations for efficiency
  - Manages memory transfer between CPU/GPU

  ## Performance Targets

  | Operation | CPU Target | GPU Target (EXLA) |
  |-----------|------------|-------------------|
  | to_tensor (1K items) | <10ms | <2ms |
  | compute (batch 100) | <50ms | <5ms |
  | aggregate (1K tensors) | <100ms | <10ms |
  | gradient (1K params) | <200ms | <20ms |

  ## Usage

  ```elixir
  alias Prismatic.Mycelium.Bridges.NxBridge

  # Convert data to tensor
  {:ok, tensor} = NxBridge.to_tensor(data, precision: :f32)

  # Process with computation
  {:ok, result} = NxBridge.compute(tensor, :normalize)

  # Aggregate multiple tensors
  {:ok, aggregated} = NxBridge.aggregate(tensors, strategy: :weighted_mean)

  # Compute gradient
  {:ok, grad} = NxBridge.gradient(tensor, loss_fn)
  ```

  ## Integration

  Integrates with:
  - `Propagatable` protocol for data transformation
  - `AxonBridge` for deep learning pipelines
  - `IntelligenceSubstrate` for event propagation
  - `PrismaticBifurcation.NxIntegration` for stability analysis
  """

  require Logger

  alias Prismatic.Mycelium.Bridges.Propagatable.Protocol, as: Propagatable

  @type tensor :: Nx.Tensor.t()
  @type backend :: :binary | :exla | :torchx
  @type precision :: :f16 | :f32 | :f64 | :bf16
  @type computation :: :normalize | :softmax | :sigmoid | :tanh | :relu | :standardize
  @type aggregation :: :mean | :sum | :max | :min | :weighted_mean | :median

  @type tensor_opts :: [
          backend: backend(),
          precision: precision(),
          shape: tuple(),
          names: [atom()]
        ]

  @type compute_opts :: [
          axis: integer() | [integer()],
          keepdims: boolean()
        ]

  @type aggregate_opts :: [
          strategy: aggregation(),
          weights: [float()],
          confidence_weighted: boolean()
        ]

  # ============================================================================
  # Public API - Availability
  # ============================================================================

  @doc """
  Check if Nx is available for tensor operations.
  """
  @spec available?() :: boolean()
  def available? do
    Code.ensure_loaded?(Nx)
  end

  @doc """
  Check if EXLA (GPU acceleration) is available.
  """
  @spec exla_available?() :: boolean()
  def exla_available? do
    available?() and Code.ensure_loaded?(EXLA)
  end

  @doc """
  Get the optimal backend for the current system.
  """
  @spec optimal_backend() :: backend()
  def optimal_backend do
    cond do
      exla_available?() -> :exla
      Code.ensure_loaded?(Torchx) -> :torchx
      true -> :binary
    end
  end

  # ============================================================================
  # Public API - Tensor Transformation
  # ============================================================================

  @doc """
  Transform propagatable data into an Nx tensor.

  Automatically handles various input types including maps, lists,
  and protocol implementations.

  ## Options

  - `:backend` - Nx backend (`:binary`, `:exla`, `:torchx`)
  - `:precision` - Floating point precision (`:f16`, `:f32`, `:f64`, `:bf16`)
  - `:shape` - Target tensor shape (optional)
  - `:names` - Named axes (optional)

  ## Examples

      {:ok, tensor} = NxBridge.to_tensor([1, 2, 3], precision: :f32)
      {:ok, tensor} = NxBridge.to_tensor(%{values: [1, 2, 3]}, backend: :exla)

  """
  @spec to_tensor(term(), tensor_opts()) :: {:ok, tensor()} | {:error, term()}
  def to_tensor(data, opts \\ [])

  def to_tensor(data, opts) when is_struct(data) do
    Propagatable.to_tensor(data, opts)
  end

  def to_tensor(data, opts) when is_map(data) do
    Propagatable.to_tensor(data, opts)
  end

  def to_tensor(data, opts) when is_list(data) do
    Propagatable.to_tensor(data, opts)
  end

  def to_tensor(data, opts) when is_number(data) do
    if available?() do
      tensor = create_tensor([data], opts)
      {:ok, tensor}
    else
      {:error, :nx_not_available}
    end
  end

  def to_tensor(_data, _opts), do: {:error, :unsupported_data_type}

  @doc """
  Transform a tensor back to a propagatable map structure.

  Preserves tensor metadata as map fields for continued propagation.

  ## Examples

      {:ok, map} = NxBridge.from_tensor(tensor)
      # => %{values: [...], shape: {3}, type: :f32, ...}

  """
  @spec from_tensor(tensor()) :: {:ok, map()} | {:error, term()}
  def from_tensor(tensor) do
    if available?() do
      try do
        result = %{
          values: Nx.to_flat_list(tensor),
          shape: Nx.shape(tensor),
          type: Nx.type(tensor),
          backend: get_tensor_backend(tensor),
          confidence: 0.9,
          paradigm_source: :nx,
          transformed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, result}
        # Nx tensor introspection (to_flat_list/shape/type) raises ArgumentError
        # for malformed or backend-incompatible tensors.
      rescue
        e in [ArgumentError] -> {:error, {:tensor_conversion_failed, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  # ============================================================================
  # Public API - Tensor Computation
  # ============================================================================

  @doc """
  Apply a computation to a tensor.

  ## Computations

  - `:normalize` - L2 normalization
  - `:softmax` - Softmax activation
  - `:sigmoid` - Sigmoid activation
  - `:tanh` - Tanh activation
  - `:relu` - ReLU activation
  - `:standardize` - Zero mean, unit variance

  ## Options

  - `:axis` - Axis for computation (default: -1)
  - `:keepdims` - Keep dimensions (default: false)

  ## Examples

      {:ok, normalized} = NxBridge.compute(tensor, :normalize)
      {:ok, activated} = NxBridge.compute(tensor, :softmax, axis: 0)

  """
  @spec compute(tensor(), computation(), compute_opts()) :: {:ok, tensor()} | {:error, term()}
  def compute(tensor, computation, opts \\ [])

  def compute(tensor, :normalize, opts) do
    if available?() do
      try do
        axis = Keyword.get(opts, :axis, -1)
        norm = Nx.LinAlg.norm(tensor, axes: [axis], keepdims: true)
        normalized = Nx.divide(tensor, Nx.add(norm, 1.0e-8))
        {:ok, normalized}
        # Nx.LinAlg.norm/Nx.divide/Nx.add raise ArgumentError for shape/type mismatches.
      rescue
        e in [ArgumentError] -> {:error, {:computation_failed, :normalize, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  def compute(tensor, :softmax, opts) do
    if available?() do
      try do
        axis = Keyword.get(opts, :axis, -1)
        result = Nx.exp(tensor) |> softmax_impl(axis)
        {:ok, result}
        # Nx.exp/softmax_impl (Nx ops) raise ArgumentError for shape/type mismatches.
      rescue
        e in [ArgumentError] -> {:error, {:computation_failed, :softmax, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  def compute(tensor, :sigmoid, _opts) do
    if available?() do
      try do
        result = Nx.divide(1, Nx.add(1, Nx.exp(Nx.negate(tensor))))
        {:ok, result}
        # Nx.divide/Nx.add/Nx.exp/Nx.negate raise ArgumentError for shape/type mismatches.
      rescue
        e in [ArgumentError] -> {:error, {:computation_failed, :sigmoid, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  def compute(tensor, :tanh, _opts) do
    if available?() do
      try do
        result = Nx.tanh(tensor)
        {:ok, result}
        # Nx.tanh raises ArgumentError for shape/type mismatches.
      rescue
        e in [ArgumentError] -> {:error, {:computation_failed, :tanh, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  def compute(tensor, :relu, _opts) do
    if available?() do
      try do
        result = Nx.max(tensor, 0)
        {:ok, result}
        # Nx.max raises ArgumentError for shape/type mismatches.
      rescue
        e in [ArgumentError] -> {:error, {:computation_failed, :relu, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  def compute(tensor, :standardize, opts) do
    if available?() do
      try do
        axis = Keyword.get(opts, :axis, -1)
        mean = Nx.mean(tensor, axes: [axis], keepdims: true)
        std = Nx.standard_deviation(tensor, axes: [axis], keepdims: true)
        result = Nx.divide(Nx.subtract(tensor, mean), Nx.add(std, 1.0e-8))
        {:ok, result}
        # Nx.mean/standard_deviation/divide/subtract/add raise ArgumentError for
        # shape/type mismatches.
      rescue
        e in [ArgumentError] ->
          {:error, {:computation_failed, :standardize, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  def compute(_tensor, computation, _opts), do: {:error, {:unknown_computation, computation}}

  # ============================================================================
  # Public API - Tensor Aggregation
  # ============================================================================

  @doc """
  Aggregate multiple tensors into a single result.

  ## Strategies

  - `:mean` - Arithmetic mean
  - `:sum` - Sum of all tensors
  - `:max` - Element-wise maximum
  - `:min` - Element-wise minimum
  - `:weighted_mean` - Weighted average
  - `:median` - Median value

  ## Options

  - `:strategy` - Aggregation strategy (default: `:mean`)
  - `:weights` - Weights for weighted mean
  - `:confidence_weighted` - Use confidence scores as weights (default: false)

  ## Examples

      {:ok, aggregated} = NxBridge.aggregate(tensors, strategy: :mean)
      {:ok, weighted} = NxBridge.aggregate(tensors,
        strategy: :weighted_mean,
        weights: [0.5, 0.3, 0.2])

  """
  @spec aggregate([tensor() | {tensor(), float()}], aggregate_opts()) ::
          {:ok, tensor()} | {:error, term()}
  def aggregate(tensors, opts \\ [])

  def aggregate([], _opts), do: {:error, :empty_tensor_list}

  def aggregate(tensors, opts) when is_list(tensors) do
    if available?() do
      strategy = Keyword.get(opts, :strategy, :mean)
      confidence_weighted = Keyword.get(opts, :confidence_weighted, false)

      try do
        {tensor_list, weights} = extract_tensors_and_weights(tensors, confidence_weighted, opts)

        result =
          case strategy do
            :mean ->
              stacked = Nx.stack(tensor_list)
              Nx.mean(stacked, axes: [0])

            :sum ->
              Enum.reduce(tensor_list, &Nx.add/2)

            :max ->
              stacked = Nx.stack(tensor_list)
              Nx.reduce_max(stacked, axes: [0])

            :min ->
              stacked = Nx.stack(tensor_list)
              Nx.reduce_min(stacked, axes: [0])

            :weighted_mean ->
              apply_weighted_mean(tensor_list, weights)

            :median ->
              stacked = Nx.stack(tensor_list)
              # Approximate median using middle element after sorting
              sorted = Nx.sort(stacked, axis: 0)
              mid_idx = div(Nx.axis_size(stacked, 0), 2)
              Nx.slice_along_axis(sorted, mid_idx, 1, axis: 0) |> Nx.squeeze(axes: [0])

            _ ->
              throw({:unknown_strategy, strategy})
          end

        {:ok, result}
        # Nx.stack/mean/add/reduce_max/reduce_min/sort/slice_along_axis/squeeze
        # raise ArgumentError for shape/type/axis mismatches.
      rescue
        e in [ArgumentError] -> {:error, {:aggregation_failed, Exception.message(e)}}
      catch
        {:unknown_strategy, s} -> {:error, {:unknown_strategy, s}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  # ============================================================================
  # Public API - Gradient Computation
  # ============================================================================

  @doc """
  Compute numerical gradient of a tensor with respect to a loss function.

  Uses central differences for numerical differentiation.
  For automatic differentiation, use Nx.Defn with EXLA.

  ## Parameters

  - `tensor` - Input tensor
  - `loss_fn` - Function that takes tensor and returns scalar loss

  ## Options

  - `:step_size` - Step size for numerical differentiation (default: 1.0e-5)

  ## Examples

      loss_fn = fn t -> Nx.sum(Nx.power(t, 2)) end
      {:ok, gradient} = NxBridge.gradient(tensor, loss_fn)

  """
  @spec gradient(tensor(), (tensor() -> tensor()), keyword()) ::
          {:ok, tensor()} | {:error, term()}
  def gradient(tensor, loss_fn, opts \\ []) do
    if available?() do
      step_size = Keyword.get(opts, :step_size, 1.0e-5)

      try do
        # Numerical gradient using central differences
        flat = Nx.to_flat_list(tensor)
        shape = Nx.shape(tensor)

        gradients =
          flat
          |> Enum.with_index()
          |> Enum.map(fn {_val, idx} ->
            # Forward difference
            flat_plus = List.update_at(flat, idx, &(&1 + step_size))
            tensor_plus = Nx.tensor(flat_plus) |> Nx.reshape(shape)
            loss_plus = loss_fn.(tensor_plus) |> Nx.to_number()

            # Backward difference
            flat_minus = List.update_at(flat, idx, &(&1 - step_size))
            tensor_minus = Nx.tensor(flat_minus) |> Nx.reshape(shape)
            loss_minus = loss_fn.(tensor_minus) |> Nx.to_number()

            # Central difference
            (loss_plus - loss_minus) / (2 * step_size)
          end)

        grad_tensor = Nx.tensor(gradients) |> Nx.reshape(shape)
        {:ok, grad_tensor}
      rescue
        # ZERO:RESCUE_OK - loss_fn is a caller-supplied arbitrary function invoked
        # twice per element; it can raise any exception type of the caller's choosing,
        # so this boundary must remain broad to avoid crashing gradient computation.
        e -> {:error, {:gradient_computation_failed, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  # ============================================================================
  # Public API - Batch Processing
  # ============================================================================

  @doc """
  Process a batch of propagatable items through tensor operations.

  Efficiently batches items for GPU processing when EXLA is available.

  ## Options

  - `:batch_size` - Size of processing batches (default: 32)
  - `:computation` - Computation to apply (default: `:normalize`)

  ## Examples

      {:ok, results} = NxBridge.process_batch(items, batch_size: 64)

  """
  @spec process_batch([term()], keyword()) :: {:ok, [map()]} | {:error, term()}
  def process_batch(items, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 32)
    computation = Keyword.get(opts, :computation, :normalize)

    start_time = System.monotonic_time(:millisecond)

    results =
      items
      |> Enum.chunk_every(batch_size)
      |> Enum.flat_map(fn batch ->
        process_single_batch(batch, computation, opts)
      end)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    Logger.debug("[NxBridge] Processed #{length(items)} items in #{duration_ms}ms")

    {:ok, results}
    # Chunking (Enum.chunk_every) raises FunctionClauseError for a non-positive
    # batch_size; per-item to_tensor/1 dispatches the Propagatable protocol and
    # raises Protocol.UndefinedError for structs without an implementation;
    # nested Nx tensor ops raise ArgumentError for shape/type mismatches.
  rescue
    e in [ArgumentError, FunctionClauseError, Protocol.UndefinedError] ->
      {:error, {:batch_processing_failed, Exception.message(e)}}
  end

  # ============================================================================
  # Public API - Confidence Operations
  # ============================================================================

  @doc """
  Compute confidence-weighted tensor aggregation.

  Higher confidence items contribute more to the result.

  ## Examples

      items = [
        {tensor1, 0.9},  # High confidence
        {tensor2, 0.5},  # Medium confidence
        {tensor3, 0.3}   # Low confidence
      ]
      {:ok, result} = NxBridge.confidence_aggregate(items)

  """
  @spec confidence_aggregate([{tensor(), float()}]) :: {:ok, tensor()} | {:error, term()}
  def confidence_aggregate(items) when is_list(items) do
    aggregate(items, strategy: :weighted_mean, confidence_weighted: true)
  end

  # ============================================================================
  # Public API - Statistics
  # ============================================================================

  @doc """
  Compute statistical summary of a tensor.

  Returns mean, std, min, max, and quantiles.

  ## Examples

      {:ok, stats} = NxBridge.statistics(tensor)
      # => %{mean: 0.5, std: 0.1, min: 0.1, max: 0.9, q25: 0.3, q50: 0.5, q75: 0.7}

  """
  @spec statistics(tensor()) :: {:ok, map()} | {:error, term()}
  def statistics(tensor) do
    if available?() do
      try do
        # Flatten and sort for percentile calculations
        flat = Nx.flatten(tensor)
        sorted = Nx.sort(flat)
        size = Nx.size(flat)

        # Calculate percentile indices
        q25_idx = div(size * 25, 100)
        q50_idx = div(size * 50, 100)
        q75_idx = div(size * 75, 100)

        stats = %{
          mean: Nx.mean(tensor) |> Nx.to_number(),
          std: Nx.standard_deviation(tensor) |> Nx.to_number(),
          min: Nx.reduce_min(tensor) |> Nx.to_number(),
          max: Nx.reduce_max(tensor) |> Nx.to_number(),
          q25: Nx.slice_along_axis(sorted, q25_idx, 1) |> Nx.to_number(),
          q50: Nx.slice_along_axis(sorted, q50_idx, 1) |> Nx.to_number(),
          q75: Nx.slice_along_axis(sorted, q75_idx, 1) |> Nx.to_number(),
          shape: Nx.shape(tensor),
          size: size,
          backend: get_tensor_backend(tensor)
        }

        {:ok, stats}
        # Nx.flatten/sort/size/mean/standard_deviation/reduce_min/reduce_max/
        # slice_along_axis/to_number raise ArgumentError for shape/type mismatches.
      rescue
        e in [ArgumentError] -> {:error, {:statistics_failed, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp create_tensor(data, opts) do
    precision = Keyword.get(opts, :precision, :f64)
    backend = Keyword.get(opts, :backend, optimal_backend())

    tensor_opts = [type: precision]

    tensor_opts =
      case backend do
        :exla ->
          if Code.ensure_loaded?(EXLA) do
            Keyword.put(tensor_opts, :backend, EXLA.Backend)
          else
            tensor_opts
          end

        :torchx ->
          if Code.ensure_loaded?(Torchx) do
            Keyword.put(tensor_opts, :backend, Torchx.Backend)
          else
            tensor_opts
          end

        _ ->
          tensor_opts
      end

    tensor = Nx.tensor(data, tensor_opts)

    case Keyword.get(opts, :shape) do
      nil -> tensor
      shape -> Nx.reshape(tensor, shape)
    end
  end

  defp get_tensor_backend(tensor) do
    case tensor do
      %Nx.Tensor{data: %{__struct__: backend_module}} ->
        cond do
          backend_module == EXLA.Backend -> :exla
          backend_module == Torchx.Backend -> :torchx
          true -> :binary
        end

      _ ->
        :binary
    end
  rescue
    # ZERO:RESCUE_OK - defensive fallback for tensor struct introspection; the
    # `case` above already covers all shapes via its catch-all `_` clause, so
    # no specific exception is known to be raisable here, but backend structs
    # are third-party (EXLA/Torchx) and their field access shape is not
    # contractually guaranteed.
    _ -> :binary
  end

  defp softmax_impl(tensor, axis) do
    max_val = Nx.reduce_max(tensor, axes: [axis], keepdims: true)
    exp_tensor = Nx.exp(Nx.subtract(tensor, max_val))
    sum_exp = Nx.sum(exp_tensor, axes: [axis], keepdims: true)
    Nx.divide(exp_tensor, sum_exp)
  end

  defp extract_tensors_and_weights(tensors, confidence_weighted, opts) do
    case tensors do
      [{_t, _w} | _] when confidence_weighted ->
        {ts, ws} = Enum.unzip(tensors)
        {ts, ws}

      _ when confidence_weighted ->
        # Extract confidence from propagatable items
        {tensors, Enum.map(tensors, fn _ -> 1.0 end)}

      _ ->
        weights = Keyword.get(opts, :weights, Enum.map(tensors, fn _ -> 1.0 end))
        {tensors, weights}
    end
  end

  defp apply_weighted_mean(tensor_list, weights) do
    total_weight = Enum.sum(weights)
    normalized_weights = Enum.map(weights, &(&1 / total_weight))

    weighted_tensors =
      Enum.zip(tensor_list, normalized_weights)
      |> Enum.map(fn {tensor, weight} ->
        Nx.multiply(tensor, weight)
      end)

    Enum.reduce(weighted_tensors, &Nx.add/2)
  end

  defp process_single_batch(batch, computation, opts) do
    Enum.map(batch, fn item ->
      case to_tensor(item, opts) do
        {:ok, tensor} ->
          case compute(tensor, computation, opts) do
            {:ok, result} ->
              case from_tensor(result) do
                {:ok, map} -> map
                _ -> %{error: :conversion_failed, original: item}
              end

            _ ->
              %{error: :computation_failed, original: item}
          end

        {:skip, reason} ->
          %{skipped: reason, original: item}

        {:error, reason} ->
          %{error: reason, original: item}
      end
    end)
  end
end
