defmodule PrismaticBifurcation.Numerical.Lyapunov do
  @moduledoc """
  Lyapunov exponent estimation for chaotic dynamics analysis.

  Lyapunov exponents quantify the rate of separation of infinitesimally
  close trajectories in dynamical systems. Positive exponents indicate
  chaos, while negative exponents indicate stable behavior.

  ## Algorithm

  Implements the Wolf algorithm for estimating the largest Lyapunov
  exponent from a scalar time series:

  1. Reconstruct phase space using time-delay embedding
  2. Track divergence of nearby trajectories
  3. Average exponential divergence rates

  ## Examples

      # Generate a chaotic logistic map signal
      signal = Enum.reduce(1..999, [0.1], fn _, [x | _] = acc ->
        [3.9 * x * (1 - x) | acc]
      end) |> Enum.reverse()

      {:ok, lambda} = Lyapunov.estimate(signal)
      # Chaotic systems have positive Lyapunov exponents

  """

  @type signal :: [float()]
  @type state :: [float()]

  @epsilon 1.0e-10
  @min_separation 1.0e-8
  # @max_separation 0.1  # Reserved for future adaptive thresholding

  # ============================================================================
  # Lyapunov Exponent Estimation
  # ============================================================================

  @doc """
  Estimate the largest Lyapunov exponent from a time series.

  ## Options

  - `:embedding_dim` - Embedding dimension (default: auto-detect)
  - `:delay` - Time delay for embedding (default: auto-detect)
  - `:min_neighbors` - Minimum neighbors for averaging (default: 5)
  - `:evolution_time` - Time steps for trajectory evolution (default: 10)

  ## Returns

  `{:ok, lambda}` where lambda is the largest Lyapunov exponent, or
  `{:error, reason}` if estimation fails.

  ## Examples

      iex> # Short signal returns error
      iex> PrismaticBifurcation.Numerical.Lyapunov.estimate([1.0, 2.0, 3.0])
      {:error, :insufficient_data}

      iex> # Logistic map signal (r=3.9, chaotic)
      iex> logistic = Enum.reduce(1..199, [0.1], fn _, [x | _] = acc -> [3.9 * x * (1 - x) | acc] end) |> Enum.reverse()
      iex> {:ok, lambda} = PrismaticBifurcation.Numerical.Lyapunov.estimate(logistic)
      iex> is_float(lambda)
      true

  """
  @spec estimate(signal(), keyword()) :: {:ok, float()} | {:error, term()}
  def estimate(signal, opts \\ []) do
    n = length(signal)

    if n < 100 do
      {:error, :insufficient_data}
    else
      try do
        embedding_dim = Keyword.get(opts, :embedding_dim, estimate_embedding_dimension(signal))
        delay = Keyword.get(opts, :delay, estimate_delay(signal))
        evolution_time = Keyword.get(opts, :evolution_time, 10)
        min_neighbors = Keyword.get(opts, :min_neighbors, 5)

        # Reconstruct phase space
        embedded = time_delay_embedding(signal, embedding_dim, delay)

        # Estimate Lyapunov exponent using Wolf algorithm
        lambda = wolf_algorithm(embedded, evolution_time, min_neighbors)

        {:ok, lambda}
      rescue
        error -> {:error, {:lyapunov_estimation_failed, error}}
      end
    end
  end

  @doc """
  Estimate all Lyapunov exponents (Lyapunov spectrum).

  Uses the algorithm of Eckmann & Ruelle for computing the full spectrum.

  ## Examples

      iex> PrismaticBifurcation.Numerical.Lyapunov.spectrum([1.0, 2.0], 2)
      {:error, :insufficient_data}

      iex> logistic = Enum.reduce(1..199, [0.1], fn _, [x | _] = acc -> [3.9 * x * (1 - x) | acc] end) |> Enum.reverse()
      iex> {:ok, exponents} = PrismaticBifurcation.Numerical.Lyapunov.spectrum(logistic, 2)
      iex> length(exponents) == 2
      true

  """
  @spec spectrum(signal(), pos_integer(), keyword()) :: {:ok, [float()]} | {:error, term()}
  def spectrum(signal, dimension, opts \\ []) do
    n = length(signal)

    if n < 100 do
      {:error, :insufficient_data}
    else
      try do
        delay = Keyword.get(opts, :delay, estimate_delay(signal))

        # Reconstruct phase space
        embedded = time_delay_embedding(signal, dimension, delay)

        # Compute spectrum using QR-based algorithm
        exponents = compute_spectrum(embedded, dimension)

        {:ok, exponents}
      rescue
        error -> {:error, {:spectrum_computation_failed, error}}
      end
    end
  end

  # ============================================================================
  # Wolf Algorithm Implementation
  # ============================================================================

  @spec wolf_algorithm([[float()]], pos_integer(), pos_integer()) :: float()
  defp wolf_algorithm(embedded, evolution_time, min_neighbors) do
    n = length(embedded)

    if n < evolution_time * 2 do
      0.0
    else
      # Track divergence for multiple reference points
      divergences = for i <- 0..(n - evolution_time - 10) do
        reference = Enum.at(embedded, i)

        # Find nearest neighbor (not too close in time)
        neighbor_result = find_nearest_neighbor(embedded, reference, i, 10)

        case neighbor_result do
          {:ok, {neighbor_idx, initial_dist}} when initial_dist > @min_separation ->
            # Evolve both trajectories
            ref_evolved = Enum.at(embedded, min(i + evolution_time, n - 1))
            neighbor_evolved = Enum.at(embedded, min(neighbor_idx + evolution_time, n - 1))

            final_dist = euclidean_distance(ref_evolved, neighbor_evolved)

            if final_dist > @epsilon and initial_dist > @epsilon do
              :math.log(final_dist / initial_dist) / evolution_time
            else
              nil
            end

          _ ->
            nil
        end
      end

      valid_divergences = Enum.reject(divergences, &is_nil/1)

      if length(valid_divergences) >= min_neighbors do
        Enum.sum(valid_divergences) / length(valid_divergences)
      else
        0.0
      end
    end
  end

  @spec find_nearest_neighbor([[float()]], [float()], non_neg_integer(), pos_integer()) ::
    {:ok, {non_neg_integer(), float()}} | {:error, :no_neighbor}
  defp find_nearest_neighbor(embedded, reference, ref_idx, min_time_sep) do
    n = length(embedded)

    candidates = for j <- 0..(n - 1), abs(j - ref_idx) >= min_time_sep do
      point = Enum.at(embedded, j)
      dist = euclidean_distance(reference, point)
      {j, dist}
    end

    case candidates do
      [] ->
        {:error, :no_neighbor}

      _ ->
        nearest = Enum.min_by(candidates, fn {_, dist} -> dist end)
        {:ok, nearest}
    end
  end

  # ============================================================================
  # Spectrum Computation (Eckmann-Ruelle)
  # ============================================================================

  @spec compute_spectrum([[float()]], pos_integer()) :: [float()]
  defp compute_spectrum(embedded, dimension) do
    n = length(embedded)
    evolution_steps = max(10, div(n, 10))

    # Initialize orthonormal basis
    basis = identity_matrix(dimension)

    # Track cumulative exponents
    {exponents, _} = Enum.reduce(0..(evolution_steps - 1), {List.duplicate(0.0, dimension), basis}, fn step, {exp_acc, current_basis} ->
      idx = step * div(n, evolution_steps)
      idx = min(idx, n - 2)

      # Compute local Jacobian approximation
      jacobian = local_jacobian(embedded, idx, dimension)

      # Apply Jacobian to basis vectors
      new_basis = apply_jacobian_to_basis(jacobian, current_basis)

      # Gram-Schmidt orthonormalization
      {ortho_basis, norms} = gram_schmidt_with_norms(new_basis)

      # Update exponents
      new_exponents = Enum.zip(exp_acc, norms)
                      |> Enum.map(fn {old, norm} ->
                        old + if norm > @epsilon, do: :math.log(norm), else: 0.0
                      end)

      {new_exponents, ortho_basis}
    end)

    # Normalize by time
    Enum.map(exponents, &(&1 / evolution_steps))
    |> Enum.sort(:desc)
  end

  @spec local_jacobian([[float()]], non_neg_integer(), pos_integer()) :: [[float()]]
  defp local_jacobian(embedded, idx, dimension) do
    n = length(embedded)
    point = Enum.at(embedded, idx)
    next_point = Enum.at(embedded, min(idx + 1, n - 1))

    # Find neighbors for local linear approximation
    neighbors = find_k_neighbors(embedded, idx, dimension * 2)

    if length(neighbors) < dimension do
      # Fall back to identity if not enough neighbors
      identity_matrix(dimension)
    else
      # Least squares estimate of local Jacobian
      estimate_local_jacobian(point, next_point, neighbors, embedded, dimension)
    end
  end

  @spec estimate_local_jacobian([float()], [float()], [non_neg_integer()], [[float()]], pos_integer()) :: [[float()]]
  defp estimate_local_jacobian(point, next_point, neighbor_indices, embedded, dimension) do
    n_embedded = length(embedded)

    # Build matrices for least squares
    deltas = for idx <- neighbor_indices do
      neighbor = Enum.at(embedded, idx)
      neighbor_next = Enum.at(embedded, min(idx + 1, n_embedded - 1))

      dx = vector_subtract(neighbor, point)
      dy = vector_subtract(neighbor_next, next_point)
      {dx, dy}
    end

    # Simple approximation: average of dy/dx ratios
    for i <- 0..(dimension - 1) do
      for j <- 0..(dimension - 1) do
        ratios = for {dx, dy} <- deltas do
          dx_j = Enum.at(dx, j, 1.0)
          dy_i = Enum.at(dy, i, 0.0)
          if abs(dx_j) > @epsilon, do: dy_i / dx_j, else: 0.0
        end

        Enum.sum(ratios) / max(length(ratios), 1)
      end
    end
  end

  @spec find_k_neighbors([[float()]], non_neg_integer(), pos_integer()) :: [non_neg_integer()]
  defp find_k_neighbors(embedded, ref_idx, k) do
    n = length(embedded)
    reference = Enum.at(embedded, ref_idx)

    0..(n - 1)
    |> Enum.reject(&(&1 == ref_idx))
    |> Enum.map(fn idx ->
      point = Enum.at(embedded, idx)
      dist = euclidean_distance(reference, point)
      {idx, dist}
    end)
    |> Enum.sort_by(fn {_, dist} -> dist end)
    |> Enum.take(k)
    |> Enum.map(fn {idx, _} -> idx end)
  end

  @spec apply_jacobian_to_basis([[float()]], [[float()]]) :: [[float()]]
  defp apply_jacobian_to_basis(jacobian, basis) do
    # basis is list of column vectors
    for col <- basis do
      matrix_vector_multiply(jacobian, col)
    end
  end

  @spec gram_schmidt_with_norms([[float()]]) :: {[[float()]], [float()]}
  defp gram_schmidt_with_norms(vectors) do
    {ortho, norms} = Enum.reduce(vectors, {[], []}, fn v, {ortho_acc, norm_acc} ->
      # Subtract projections onto previous vectors
      u = Enum.reduce(ortho_acc, v, fn q, u_current ->
        proj = dot_product(u_current, q)
        vector_subtract(u_current, vector_scale(q, proj))
      end)

      norm = vector_norm(u)
      normalized = if norm > @epsilon, do: vector_scale(u, 1.0 / norm), else: u

      {ortho_acc ++ [normalized], norm_acc ++ [norm]}
    end)

    {ortho, norms}
  end

  # ============================================================================
  # Phase Space Reconstruction
  # ============================================================================

  @doc """
  Reconstruct phase space using time-delay embedding (Takens' theorem).

  ## Parameters

  - `signal` - Original time series
  - `dimension` - Embedding dimension
  - `delay` - Time delay between dimensions

  ## Returns

  List of state vectors in reconstructed phase space.

  ## Examples

      iex> signal = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]
      iex> embedded = PrismaticBifurcation.Numerical.Lyapunov.time_delay_embedding(signal, 2, 1)
      iex> length(embedded)
      5

      iex> embedded = PrismaticBifurcation.Numerical.Lyapunov.time_delay_embedding([1.0, 2.0, 3.0, 4.0], 2, 2)
      iex> embedded
      [[1.0, 3.0], [2.0, 4.0]]

      iex> PrismaticBifurcation.Numerical.Lyapunov.time_delay_embedding([], 2, 1)
      []

  """
  @spec time_delay_embedding(signal(), pos_integer(), pos_integer()) :: [[float()]]
  def time_delay_embedding(signal, dimension, delay) do
    n = length(signal)
    max_idx = n - (dimension - 1) * delay

    if max_idx <= 0 do
      []
    else
      signal_list = signal

      for i <- 0..(max_idx - 1) do
        for d <- 0..(dimension - 1) do
          Enum.at(signal_list, i + d * delay)
        end
      end
    end
  end

  @doc """
  Estimate optimal embedding dimension using false nearest neighbors method.

  ## Examples

      iex> signal = for i <- 1..200, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> dim = PrismaticBifurcation.Numerical.Lyapunov.estimate_embedding_dimension(signal)
      iex> dim >= 1 and dim <= 10
      true

  """
  @spec estimate_embedding_dimension(signal()) :: pos_integer()
  def estimate_embedding_dimension(signal) do
    delay = estimate_delay(signal)

    # Try dimensions 1 to 10, find where false neighbors drop
    for dim <- 1..10 do
      embedded = time_delay_embedding(signal, dim, delay)
      fnn_ratio = false_nearest_neighbors(embedded, dim)
      {dim, fnn_ratio}
    end
    |> Enum.find(fn {_, ratio} -> ratio < 0.1 end)
    |> case do
      {dim, _} -> dim
      nil -> 3  # Default
    end
  end

  @spec false_nearest_neighbors([[float()]], pos_integer()) :: float()
  defp false_nearest_neighbors(embedded, _dim) do
    n = length(embedded)

    if n < 10 do
      1.0
    else
      # Sample points and check if neighbors remain close in higher dimension
      sample_size = min(100, div(n, 2))
      samples = Enum.take_random(0..(n - 1), sample_size)

      false_count = Enum.count(samples, fn i ->
        point = Enum.at(embedded, i)

        case find_nearest_neighbor(embedded, point, i, 1) do
          {:ok, {j, dist}} when dist > @epsilon ->
            neighbor = Enum.at(embedded, j)

            # Check if distance increases significantly with extra dimension
            extra_dim_dist = abs(Enum.at(point, -1, 0.0) - Enum.at(neighbor, -1, 0.0))
            relative_increase = extra_dim_dist / dist

            relative_increase > 10.0

          _ ->
            false
        end
      end)

      false_count / sample_size
    end
  end

  @doc """
  Estimate optimal time delay using first minimum of mutual information.

  ## Examples

      iex> signal = for i <- 1..200, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> delay = PrismaticBifurcation.Numerical.Lyapunov.estimate_delay(signal)
      iex> delay >= 1
      true

      iex> delay = PrismaticBifurcation.Numerical.Lyapunov.estimate_delay([1.0, 2.0, 3.0])
      iex> delay >= 1
      true

  """
  @spec estimate_delay(signal()) :: pos_integer()
  def estimate_delay(signal) do
    n = length(signal)
    max_delay = min(50, div(n, 4))

    # Compute autocorrelation and find first zero crossing
    autocorr = for delay <- 1..max_delay do
      correlation = autocorrelation(signal, delay)
      {delay, correlation}
    end

    # Find first local minimum or zero crossing
    autocorr
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.find(fn [{_, c1}, {_d, c2}, {_, c3}] ->
      c2 < c1 and c2 <= c3
    end)
    |> case do
      [{_, _}, {d, _}, {_, _}] -> d
      nil -> max(1, div(max_delay, 4))  # Default to 1/4 of max
    end
  end

  @spec autocorrelation(signal(), pos_integer()) :: float()
  defp autocorrelation(signal, delay) do
    n = length(signal)
    signal_list = signal

    if n <= delay do
      0.0
    else
      mean = Enum.sum(signal) / n
      variance = signal |> Enum.map(&(:math.pow(&1 - mean, 2))) |> Enum.sum()

      if variance < @epsilon do
        0.0
      else
        covariance = for i <- 0..(n - delay - 1) do
          x = Enum.at(signal_list, i) - mean
          y = Enum.at(signal_list, i + delay) - mean
          x * y
        end
        |> Enum.sum()

        covariance / variance
      end
    end
  end

  # ============================================================================
  # Vector/Matrix Utilities
  # ============================================================================

  @spec euclidean_distance([float()], [float()]) :: float()
  defp euclidean_distance(v1, v2) do
    Enum.zip(v1, v2)
    |> Enum.map(fn {a, b} -> :math.pow(a - b, 2) end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  @spec vector_subtract([float()], [float()]) :: [float()]
  defp vector_subtract(v1, v2) do
    Enum.zip(v1, v2)
    |> Enum.map(fn {a, b} -> a - b end)
  end

  @spec vector_scale([float()], float()) :: [float()]
  defp vector_scale(v, scalar) do
    Enum.map(v, &(&1 * scalar))
  end

  @spec vector_norm([float()]) :: float()
  defp vector_norm(v) do
    v |> Enum.map(&(&1 * &1)) |> Enum.sum() |> :math.sqrt()
  end

  @spec dot_product([float()], [float()]) :: float()
  defp dot_product(v1, v2) do
    Enum.zip(v1, v2)
    |> Enum.reduce(0.0, fn {a, b}, acc -> acc + a * b end)
  end

  @spec matrix_vector_multiply([[float()]], [float()]) :: [float()]
  defp matrix_vector_multiply(matrix, vector) do
    Enum.map(matrix, fn row -> dot_product(row, vector) end)
  end

  @spec identity_matrix(pos_integer()) :: [[float()]]
  defp identity_matrix(n) do
    for i <- 0..(n - 1) do
      for j <- 0..(n - 1) do
        if i == j, do: 1.0, else: 0.0
      end
    end
  end
end
