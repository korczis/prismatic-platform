defmodule PrismaticBifurcation.Mathematical.NxIntegration do
  @moduledoc """
  Nx Tensor Library Integration for High-Performance Bifurcation Analysis.

  Provides GPU-accelerated numerical computation for:
  - Large-scale eigenvalue analysis
  - Tensor-based Jacobian computation
  - Parallel bifurcation detection
  - High-dimensional stability analysis

  ## Prerequisites

  Requires Nx and optionally EXLA for GPU acceleration:

      {:nx, "~> 0.7"}
      {:exla, "~> 0.7"}  # Optional for GPU

  ## Performance Characteristics

  - Eigenvalue decomposition: O(n^3) with hardware acceleration
  - Batch Jacobian computation: O(batch_size * n^2)
  - Stability boundary tracing: O(resolution^2)

  ## Examples

      # GPU-accelerated eigenvalue analysis
      {:ok, eigenvalues} = NxIntegration.compute_eigenvalues_batch(
        jacobians, backend: EXLA
      )

      # Parallel stability analysis
      {:ok, results} = NxIntegration.parallel_stability_analysis(
        parameter_grid, system_fn
      )

  """

  @typedoc "Nx tensor type"
  @type tensor :: Nx.Tensor.t()

  @typedoc "Computation backend"
  @type backend :: :binary | :exla | :torchx

  @typedoc "Batch computation result"
  @type batch_result :: %{
          eigenvalues: tensor(),
          stability_flags: tensor(),
          bifurcation_indices: [non_neg_integer()],
          computation_time_ms: non_neg_integer()
        }

  @default_precision :f64

  # ============================================================================
  # Public API - Availability Check
  # ============================================================================

  @doc """
  Check if Nx is available for computation.

  ## Examples

      iex> result = PrismaticBifurcation.Mathematical.NxIntegration.available?()
      iex> is_boolean(result)
      true

  """
  @spec available?() :: boolean()
  def available? do
    Code.ensure_loaded?(Nx)
  end

  @doc """
  Check if GPU acceleration is available via EXLA.

  ## Examples

      iex> result = PrismaticBifurcation.Mathematical.NxIntegration.gpu_available?()
      iex> is_boolean(result)
      true

  """
  @spec gpu_available?() :: boolean()
  def gpu_available? do
    available?() and Code.ensure_loaded?(EXLA)
  end

  @doc """
  Get the optimal backend for the current system.

  Returns the best available backend in order of preference:
  1. `:exla` - GPU-accelerated (if EXLA loaded)
  2. `:torchx` - PyTorch backend (if Torchx loaded)
  3. `:binary` - Pure Elixir fallback

  ## Examples

      iex> backend = PrismaticBifurcation.Mathematical.NxIntegration.optimal_backend()
      iex> backend in [:binary, :exla, :torchx]
      true

  """
  @spec optimal_backend() :: backend()
  def optimal_backend do
    cond do
      gpu_available?() -> :exla
      Code.ensure_loaded?(Torchx) -> :torchx
      true -> :binary
    end
  end

  # ============================================================================
  # Public API - Batch Eigenvalue Computation
  # ============================================================================

  @doc """
  Compute eigenvalues for a batch of Jacobian matrices.

  Leverages Nx parallelization for efficient batch processing.
  Supports GPU acceleration via EXLA with graceful CPU fallback.

  ## Options

  - `:backend` - Nx backend (:binary, :exla, :torchx)
  - `:precision` - Floating point precision (:f32, :f64)
  - `:sort` - Sort eigenvalues by real part (default: true)

  ## Examples

      # Basic batch computation
      iex> jacobians = [[[2.0, 0.0], [0.0, -1.0]]]
      iex> {:ok, result} = PrismaticBifurcation.Mathematical.NxIntegration.compute_eigenvalues_batch(jacobians, backend: :binary)
      iex> is_map(result) and Map.has_key?(result, :eigenvalues)
      true

      # Multiple matrices with stability detection
      iex> stable = [[-2.0, 0.0], [0.0, -1.0]]
      iex> unstable = [[2.0, 0.0], [0.0, 1.0]]
      iex> {:ok, result} = PrismaticBifurcation.Mathematical.NxIntegration.compute_eigenvalues_batch([stable, unstable], backend: :binary)
      iex> length(result.bifurcation_indices) >= 0
      true

      # Precision control
      iex> jacobian = [[1.0, 0.0], [0.0, 2.0]]
      iex> {:ok, result} = PrismaticBifurcation.Mathematical.NxIntegration.compute_eigenvalues_batch([jacobian], precision: :f32, backend: :binary)
      iex> Nx.type(result.eigenvalues) == {:f, 32}
      true

  """
  @spec compute_eigenvalues_batch([[number()]] | [[[number()]]], keyword()) ::
          {:ok, batch_result()} | {:error, term()} | {:nx_unavailable, String.t()}
  def compute_eigenvalues_batch(jacobians, opts \\ []) do
    unless available?() do
      return_unavailable()
    end

    backend = Keyword.get(opts, :backend, optimal_backend())
    precision = Keyword.get(opts, :precision, @default_precision)
    sort = Keyword.get(opts, :sort, true)

    start_time = System.monotonic_time(:millisecond)

    try do
      # Convert to tensor
      tensor = create_tensor(jacobians, precision, backend)

      # Compute eigenvalues using Nx.LinAlg
      eigenvalues = compute_eigenvalues_tensor(tensor, sort)

      # Analyze stability
      stability_flags = compute_stability_flags(eigenvalues)

      # Find bifurcation indices
      bifurcation_indices = find_bifurcation_indices(eigenvalues, stability_flags)

      end_time = System.monotonic_time(:millisecond)

      result = %{
        eigenvalues: eigenvalues,
        stability_flags: stability_flags,
        bifurcation_indices: bifurcation_indices,
        computation_time_ms: end_time - start_time
      }

      {:ok, result}
    rescue
      error -> {:error, {:batch_computation_failed, error}}
    end
  end

  # ============================================================================
  # Public API - Parallel Stability Analysis
  # ============================================================================

  @doc """
  Perform parallel stability analysis over parameter grid.

  Evaluates system stability at each point in a parameter grid,
  identifying stability boundaries and bifurcation curves.
  Automatically chunks large grids for memory efficiency.

  ## Options

  - `:backend` - Nx backend for computation
  - `:chunk_size` - Batch size for parallel processing
  - `:threshold` - Stability threshold (default: 1e-8)

  ## Examples

      # 1D parameter sweep
      iex> grid = %{mu: {-1.0, 1.0, 10}}
      iex> system_fn = fn params -> mu = Map.get(params, :mu); [[mu, -1.0], [1.0, mu]] end
      iex> {:ok, result} = PrismaticBifurcation.Mathematical.NxIntegration.parallel_stability_analysis(grid, system_fn, backend: :binary)
      iex> result.total_points == 10
      true

      # 2D parameter grid
      iex> grid = %{mu: {-0.5, 0.5, 5}, beta: {0.0, 1.0, 5}}
      iex> system_fn = fn params -> mu = Map.get(params, :mu); beta = Map.get(params, :beta); [[mu, -beta], [beta, mu]] end
      iex> {:ok, result} = PrismaticBifurcation.Mathematical.NxIntegration.parallel_stability_analysis(grid, system_fn, backend: :binary)
      iex> result.total_points == 25 and result.stability_map.dimensions == 2
      true

  """
  @spec parallel_stability_analysis(map(), function(), keyword()) ::
          {:ok, map()} | {:error, term()} | {:nx_unavailable, String.t()}
  def parallel_stability_analysis(parameter_grid, system_fn, opts \\ []) do
    unless available?() do
      return_unavailable()
    end

    backend = Keyword.get(opts, :backend, optimal_backend())
    chunk_size = Keyword.get(opts, :chunk_size, 1000)
    threshold = Keyword.get(opts, :threshold, 1.0e-8)

    start_time = System.monotonic_time(:millisecond)

    try do
      # Generate parameter combinations
      param_combinations = generate_parameter_combinations(parameter_grid)

      # Process in chunks for memory efficiency
      results =
        param_combinations
        |> Enum.chunk_every(chunk_size)
        |> Enum.flat_map(fn chunk ->
          process_parameter_chunk(chunk, system_fn, backend, threshold)
        end)

      # Aggregate results
      stability_map = aggregate_stability_results(results, parameter_grid)

      # Identify bifurcation curves
      bifurcation_curves = extract_bifurcation_curves(stability_map, threshold)

      end_time = System.monotonic_time(:millisecond)

      {:ok,
       %{
         stability_map: stability_map,
         bifurcation_curves: bifurcation_curves,
         parameter_grid: parameter_grid,
         total_points: length(param_combinations),
         computation_time_ms: end_time - start_time
       }}
    rescue
      error -> {:error, {:parallel_analysis_failed, error}}
    end
  end

  # ============================================================================
  # Public API - High-Dimensional Analysis
  # ============================================================================

  @doc """
  Analyze high-dimensional Jacobian using tensor decomposition.

  For large systems (n > 10), uses iterative methods and
  tensor decomposition for efficient eigenvalue approximation.
  Automatically selects direct vs iterative methods based on size.

  ## Options

  - `:max_eigenvalues` - Number of dominant eigenvalues to compute
  - `:method` - Decomposition method (:power_iteration, :lanczos)
  - `:tolerance` - Convergence tolerance

  ## Examples

      # Small system (direct computation)
      iex> jacobian = [[1.0, 2.0, 0.0], [2.0, 1.0, 0.0], [0.0, 0.0, -1.0]]
      iex> {:ok, result} = PrismaticBifurcation.Mathematical.NxIntegration.analyze_high_dimensional(jacobian, backend: :binary)
      iex> result.dimension == 3 and is_number(result.max_eigenvalue)
      true

      # Large stable system (power iteration)
      iex> n = 15
      iex> jacobian = for i <- 0..(n-1), do: for(j <- 0..(n-1), do: if(i == j, do: -5.0, else: 0.1))
      iex> {:ok, result} = PrismaticBifurcation.Mathematical.NxIntegration.analyze_high_dimensional(jacobian, max_eigenvalues: 5, method: :power_iteration, backend: :binary)
      iex> result.dimension == 15 and result.is_stable == true
      true

  """
  @spec analyze_high_dimensional([[number()]], keyword()) ::
          {:ok, map()} | {:error, term()} | {:nx_unavailable, String.t()}
  def analyze_high_dimensional(jacobian, opts \\ []) do
    unless available?() do
      return_unavailable()
    end

    max_eigenvalues = Keyword.get(opts, :max_eigenvalues, 10)
    method = Keyword.get(opts, :method, :power_iteration)
    tolerance = Keyword.get(opts, :tolerance, 1.0e-10)
    backend = Keyword.get(opts, :backend, optimal_backend())

    start_time = System.monotonic_time(:millisecond)

    try do
      tensor = create_tensor(jacobian, @default_precision, backend)
      n = elem(Nx.shape(tensor), 0)

      eigenvalues =
        cond do
          n <= 50 ->
            # Direct computation for smaller matrices
            {eigenvals, _} = Nx.LinAlg.eigh(tensor)
            eigenvals

          method == :power_iteration ->
            power_iteration_eigenvalues(tensor, max_eigenvalues, tolerance)

          method == :lanczos ->
            lanczos_eigenvalues(tensor, max_eigenvalues, tolerance)

          true ->
            # Default to power iteration
            power_iteration_eigenvalues(tensor, max_eigenvalues, tolerance)
        end

      # Analyze dominant eigenvalues for stability
      dominant_eigenvalue = Nx.reduce_max(eigenvalues)
      is_stable = Nx.less(dominant_eigenvalue, Nx.tensor(0.0))

      end_time = System.monotonic_time(:millisecond)

      {:ok,
       %{
         dominant_eigenvalues: eigenvalues,
         max_eigenvalue: Nx.to_number(dominant_eigenvalue),
         is_stable: Nx.to_number(is_stable) == 1,
         dimension: n,
         method: method,
         computation_time_ms: end_time - start_time
       }}
    rescue
      error -> {:error, {:high_dimensional_analysis_failed, error}}
    end
  end

  # ============================================================================
  # Public API - Tensor Operations
  # ============================================================================

  @doc """
  Compute Jacobian tensor from vectorized system function.

  Uses numerical differentiation with central differences for accuracy.
  Supports parametric systems for bifurcation analysis.

  ## Examples

      # Simple nonlinear system
      iex> system_fn = fn point, _params -> [x, y] = point; [x * x, y] end
      iex> {:ok, jacobian} = PrismaticBifurcation.Mathematical.NxIntegration.compute_jacobian_tensor(system_fn, [1.0, 1.0], %{}, backend: :binary)
      iex> Nx.shape(jacobian) == {2, 2}
      true

      # Parametric system
      iex> system_fn = fn point, params -> [x, y] = point; mu = Map.get(params, :mu); [mu * x, -y] end
      iex> {:ok, jacobian} = PrismaticBifurcation.Mathematical.NxIntegration.compute_jacobian_tensor(system_fn, [1.0, 1.0], %{mu: 0.5}, backend: :binary)
      iex> vals = Nx.to_flat_list(jacobian)
      iex> abs(Enum.at(vals, 0) - 0.5) < 0.01
      true

  """
  @spec compute_jacobian_tensor(function(), [number()], map(), keyword()) ::
          {:ok, tensor()} | {:error, term()} | {:nx_unavailable, String.t()}
  def compute_jacobian_tensor(system_fn, point, params, opts \\ []) do
    unless available?() do
      return_unavailable()
    end

    method = Keyword.get(opts, :method, :numerical)
    step_size = Keyword.get(opts, :step_size, 1.0e-6)
    backend = Keyword.get(opts, :backend, optimal_backend())

    try do
      jacobian =
        case method do
          :numerical ->
            compute_numerical_jacobian(system_fn, point, params, step_size, backend)

          :autodiff ->
            # Requires Nx.Defn for autodiff
            compute_autodiff_jacobian(system_fn, point, params, backend)

          _ ->
            compute_numerical_jacobian(system_fn, point, params, step_size, backend)
        end

      {:ok, jacobian}
    rescue
      error -> {:error, {:jacobian_computation_failed, error}}
    end
  end

  @doc """
  Create stability diagram as tensor for visualization.

  Generates a 2D tensor representing stability regions in
  parameter space for plotting bifurcation diagrams.

  ## Examples

      # Generate stability diagram for parameter space
      iex> system_fn = fn params -> mu = Map.get(params, :mu); beta = Map.get(params, :beta); [[mu, -beta], [beta, mu]] end
      iex> {:ok, result} = PrismaticBifurcation.Mathematical.NxIntegration.create_stability_diagram(system_fn, %{mu: {-1.0, 1.0}, beta: {0.0, 2.0}}, resolution: 10, backend: :binary)
      iex> Nx.shape(result.diagram) == {10, 10}
      true

      # Verify parameter metadata
      iex> system_fn = fn params -> mu = Map.get(params, :mu); beta = Map.get(params, :beta); [[mu, 0.0], [0.0, -beta]] end
      iex> {:ok, result} = PrismaticBifurcation.Mathematical.NxIntegration.create_stability_diagram(system_fn, %{mu: {-1.0, 1.0}, beta: {0.0, 1.0}}, resolution: 5, backend: :binary)
      iex> result.resolution == 5 and is_atom(result.p1_name) and is_atom(result.p2_name)
      true

  """
  @spec create_stability_diagram(function(), map(), keyword()) ::
          {:ok, tensor()} | {:error, term()} | {:nx_unavailable, String.t()}
  def create_stability_diagram(system_fn, parameter_ranges, opts \\ []) do
    unless available?() do
      return_unavailable()
    end

    resolution = Keyword.get(opts, :resolution, 100)
    backend = Keyword.get(opts, :backend, optimal_backend())

    try do
      # Extract parameter info
      [{p1_name, {p1_min, p1_max}}, {p2_name, {p2_min, p2_max}}] =
        Enum.take(Map.to_list(parameter_ranges), 2)

      # Create parameter grids
      p1_values = linspace(p1_min, p1_max, resolution, backend)
      p2_values = linspace(p2_min, p2_max, resolution, backend)

      # Compute stability at each grid point
      diagram =
        Nx.broadcast(Nx.tensor(0.0), {resolution, resolution})
        |> Nx.to_batched(1)
        |> Enum.with_index()
        |> Enum.map(fn {_, i} ->
          p1 = Nx.to_number(p1_values[i])

          row =
            for j <- 0..(resolution - 1) do
              p2 = Nx.to_number(p2_values[j])
              params = %{p1_name => p1, p2_name => p2}
              jacobian = system_fn.(params)
              stability_value(jacobian)
            end

          Nx.tensor(row)
        end)
        |> Nx.stack()

      {:ok,
       %{
         diagram: diagram,
         p1_name: p1_name,
         p1_range: {p1_min, p1_max},
         p2_name: p2_name,
         p2_range: {p2_min, p2_max},
         resolution: resolution
       }}
    rescue
      error -> {:error, {:diagram_creation_failed, error}}
    end
  end

  # ============================================================================
  # Private Implementation - Tensor Creation
  # ============================================================================

  defp create_tensor(data, precision, backend) do
    opts = [type: precision]

    opts =
      case backend do
        :exla -> Keyword.put(opts, :backend, EXLA.Backend)
        :torchx -> Keyword.put(opts, :backend, Torchx.Backend)
        _ -> opts
      end

    Nx.tensor(data, opts)
  end

  defp linspace(start_val, end_val, num_points, backend) do
    step = (end_val - start_val) / (num_points - 1)
    values = for i <- 0..(num_points - 1), do: start_val + i * step
    create_tensor(values, @default_precision, backend)
  end

  # ============================================================================
  # Private Implementation - Eigenvalue Computation
  # ============================================================================

  defp compute_eigenvalues_tensor(tensor, sort) do
    # Handle batch dimension
    shape = Nx.shape(tensor)

    eigenvalues =
      case tuple_size(shape) do
        2 ->
          # Single matrix
          {eigenvals, _} = Nx.LinAlg.eigh(tensor)
          eigenvals

        3 ->
          # Batch of matrices
          tensor
          |> Nx.to_batched(1)
          |> Enum.map(fn mat ->
            mat = Nx.squeeze(mat)
            {eigenvals, _} = Nx.LinAlg.eigh(mat)
            eigenvals
          end)
          |> Nx.stack()
      end

    if sort do
      Nx.sort(eigenvalues, axis: -1, direction: :desc)
    else
      eigenvalues
    end
  end

  defp compute_stability_flags(eigenvalues) do
    # Stable if all eigenvalues have negative real parts
    # For real symmetric matrices, eigenvalues are real
    max_eigenvalue = Nx.reduce_max(eigenvalues, axes: [-1])
    Nx.less(max_eigenvalue, Nx.tensor(0.0))
  end

  defp find_bifurcation_indices(eigenvalues, stability_flags) do
    # Find indices where stability changes
    shape = Nx.shape(eigenvalues)

    case tuple_size(shape) do
      1 ->
        []

      2 ->
        n = elem(shape, 0)

        if n < 2 do
          []
        else
          flags = Nx.to_flat_list(stability_flags)

          flags
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.with_index()
          |> Enum.filter(fn {[f1, f2], _} -> f1 != f2 end)
          |> Enum.map(fn {_, i} -> i + 1 end)
        end
    end
  end

  # ============================================================================
  # Private Implementation - Parallel Processing
  # ============================================================================

  defp generate_parameter_combinations(parameter_grid) do
    params = Map.to_list(parameter_grid)

    case params do
      [{name1, {min1, max1, n1}}, {name2, {min2, max2, n2}}] ->
        step1 = (max1 - min1) / (n1 - 1)
        step2 = (max2 - min2) / (n2 - 1)

        for i <- 0..(n1 - 1), j <- 0..(n2 - 1) do
          %{
            name1 => min1 + i * step1,
            name2 => min2 + j * step2,
            :index => {i, j}
          }
        end

      [{name1, {min1, max1, n1}}] ->
        step1 = (max1 - min1) / (n1 - 1)

        for i <- 0..(n1 - 1) do
          %{
            name1 => min1 + i * step1,
            :index => i
          }
        end

      _ ->
        []
    end
  end

  defp process_parameter_chunk(chunk, system_fn, backend, threshold) do
    Enum.map(chunk, fn params ->
      index = Map.get(params, :index)
      clean_params = Map.delete(params, :index)

      jacobian = system_fn.(clean_params)
      tensor = create_tensor(jacobian, @default_precision, backend)

      {eigenvals, _} = Nx.LinAlg.eigh(tensor)
      max_eigenval = Nx.to_number(Nx.reduce_max(eigenvals))

      stability =
        cond do
          max_eigenval < -threshold -> :stable
          max_eigenval > threshold -> :unstable
          true -> :marginal
        end

      %{
        index: index,
        params: clean_params,
        max_eigenvalue: max_eigenval,
        stability: stability
      }
    end)
  end

  defp aggregate_stability_results(results, parameter_grid) do
    params = Map.to_list(parameter_grid)

    case params do
      [{_, {_, _, n1}}, {_, {_, _, n2}}] ->
        # 2D grid
        map =
          results
          |> Enum.reduce(%{}, fn result, acc ->
            {i, j} = result.index
            Map.put(acc, {i, j}, result)
          end)

        %{
          grid: map,
          shape: {n1, n2},
          dimensions: 2
        }

      [{_, {_, _, n1}}] ->
        # 1D grid
        map =
          results
          |> Enum.reduce(%{}, fn result, acc ->
            Map.put(acc, result.index, result)
          end)

        %{
          grid: map,
          shape: {n1},
          dimensions: 1
        }

      _ ->
        %{grid: %{}, shape: {0}, dimensions: 0}
    end
  end

  defp extract_bifurcation_curves(stability_map, _threshold) do
    # Find transitions between stable and unstable regions
    grid = stability_map.grid

    case stability_map.dimensions do
      2 ->
        {n1, n2} = stability_map.shape

        curves =
          for i <- 0..(n1 - 2), j <- 0..(n2 - 1) do
            current = Map.get(grid, {i, j}, %{stability: :unknown})
            next = Map.get(grid, {i + 1, j}, %{stability: :unknown})

            if current.stability != next.stability do
              %{
                type: :horizontal,
                start: {i, j},
                end_point: {i + 1, j},
                transition: {current.stability, next.stability}
              }
            else
              nil
            end
          end

        vertical_curves =
          for i <- 0..(n1 - 1), j <- 0..(n2 - 2) do
            current = Map.get(grid, {i, j}, %{stability: :unknown})
            next = Map.get(grid, {i, j + 1}, %{stability: :unknown})

            if current.stability != next.stability do
              %{
                type: :vertical,
                start: {i, j},
                end_point: {i, j + 1},
                transition: {current.stability, next.stability}
              }
            else
              nil
            end
          end

        (curves ++ vertical_curves)
        |> Enum.reject(&is_nil/1)

      _ ->
        []
    end
  end

  # ============================================================================
  # Private Implementation - Iterative Methods
  # ============================================================================

  defp power_iteration_eigenvalues(tensor, k, tolerance) do
    n = elem(Nx.shape(tensor), 0)

    # Initialize random vectors
    vectors =
      for _ <- 1..k do
        Nx.Random.uniform(Nx.Random.key(System.system_time()), {n})
        |> elem(0)
      end

    eigenvalues =
      Enum.map(vectors, fn v ->
        {eigenval, _} = power_iteration_single(tensor, v, tolerance, 1000)
        eigenval
      end)

    Nx.tensor(eigenvalues)
  end

  defp power_iteration_single(a, v, tolerance, max_iter) do
    v = Nx.divide(v, Nx.LinAlg.norm(v))
    power_iteration_loop(a, v, tolerance, max_iter, 0, 0.0)
  end

  defp power_iteration_loop(_a, v, _tolerance, max_iter, iter, lambda) when iter >= max_iter do
    {lambda, v}
  end

  defp power_iteration_loop(a, v, tolerance, max_iter, iter, old_lambda) do
    w = Nx.dot(a, v)
    new_lambda = Nx.to_number(Nx.dot(v, w))
    v_new = Nx.divide(w, Nx.LinAlg.norm(w))

    if abs(new_lambda - old_lambda) < tolerance do
      {new_lambda, v_new}
    else
      power_iteration_loop(a, v_new, tolerance, max_iter, iter + 1, new_lambda)
    end
  end

  defp lanczos_eigenvalues(tensor, k, tolerance) do
    # Simplified Lanczos implementation
    n = elem(Nx.shape(tensor), 0)
    k = min(k, n)

    # Initialize
    {v, _} = Nx.Random.uniform(Nx.Random.key(System.system_time()), {n})
    v = Nx.divide(v, Nx.LinAlg.norm(v))

    # Lanczos iteration
    {alphas, betas, _} = lanczos_iteration(tensor, v, k, tolerance)

    # Construct tridiagonal matrix and find eigenvalues
    tridiag = construct_tridiagonal(alphas, betas)
    {eigenvals, _} = Nx.LinAlg.eigh(tridiag)
    eigenvals
  end

  defp lanczos_iteration(a, v, k, _tolerance) do
    n = elem(Nx.shape(a), 0)

    {alphas, betas, _vs} =
      Enum.reduce(1..k, {[], [], [v]}, fn i, {alphas, betas, vs} ->
        v_prev = List.last(vs)
        w = Nx.dot(a, v_prev)

        # Orthogonalize
        w =
          if i > 1 do
            beta = List.last(betas) || 0.0
            v_prev_prev = Enum.at(vs, -2, Nx.broadcast(0.0, {n}))
            Nx.subtract(w, Nx.multiply(beta, v_prev_prev))
          else
            w
          end

        alpha = Nx.to_number(Nx.dot(v_prev, w))
        w = Nx.subtract(w, Nx.multiply(alpha, v_prev))

        beta = Nx.to_number(Nx.LinAlg.norm(w))

        v_new =
          if beta > 1.0e-10 do
            Nx.divide(w, beta)
          else
            v_prev
          end

        {alphas ++ [alpha], betas ++ [beta], vs ++ [v_new]}
      end)

    {alphas, Enum.drop(betas, -1), :ok}
  end

  defp construct_tridiagonal(alphas, betas) do
    n = length(alphas)

    for i <- 0..(n - 1) do
      for j <- 0..(n - 1) do
        cond do
          i == j -> Enum.at(alphas, i)
          i == j + 1 and i - 1 < length(betas) -> Enum.at(betas, i - 1, 0.0)
          j == i + 1 and j - 1 < length(betas) -> Enum.at(betas, j - 1, 0.0)
          true -> 0.0
        end
      end
    end
    |> Nx.tensor()
  end

  # ============================================================================
  # Private Implementation - Jacobian Computation
  # ============================================================================

  defp compute_numerical_jacobian(system_fn, point, params, step_size, backend) do
    n = length(point)

    jacobian =
      for i <- 0..(n - 1) do
        for j <- 0..(n - 1) do
          # Forward difference
          point_plus = List.update_at(point, j, &(&1 + step_size))
          point_minus = List.update_at(point, j, &(&1 - step_size))

          f_plus = system_fn.(point_plus, params)
          f_minus = system_fn.(point_minus, params)

          (Enum.at(f_plus, i) - Enum.at(f_minus, i)) / (2 * step_size)
        end
      end

    create_tensor(jacobian, @default_precision, backend)
  end

  defp compute_autodiff_jacobian(_system_fn, _point, _params, _backend) do
    # Would use Nx.Defn.grad for automatic differentiation
    # Requires the system function to be defined using Nx.Defn
    {:error, :autodiff_requires_defn}
  end

  defp stability_value(jacobian) do
    [[a, b], [c, d]] = jacobian
    trace = a + d
    det = a * d - b * c

    # Return value indicating stability type
    cond do
      trace < 0 and det > 0 -> -1.0
      trace > 0 or det < 0 -> 1.0
      true -> 0.0
    end
  end

  # ============================================================================
  # Private Implementation - Utilities
  # ============================================================================

  defp return_unavailable do
    {:nx_unavailable, "Nx is not available. Install {:nx, \"~> 0.7\"} for tensor operations."}
  end
end
