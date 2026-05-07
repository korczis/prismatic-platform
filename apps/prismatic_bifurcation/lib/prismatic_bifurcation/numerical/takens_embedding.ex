# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# Why: Time series Takens embedding — numerical algorithm nesting.
defmodule PrismaticBifurcation.Numerical.TakensEmbedding do
  @moduledoc """
  Takens Embedding Theorem implementation for attractor reconstruction from scalar time series.

  Takens' Embedding Theorem (1981) establishes that the dynamics of a chaotic system
  can be reconstructed from a single observed variable through time-delay embedding.
  This module provides comprehensive tools for optimal parameter selection and
  attractor reconstruction.

  ## Mathematical Background

  ### Takens' Embedding Theorem

  For a dynamical system with attractor A of box-counting dimension d, if the
  embedding dimension m > 2d, then the time-delay embedding generically produces
  a diffeomorphism between the original attractor and its reconstruction.

  The embedding map is defined as:

      x(t) -> [x(t), x(t+tau), x(t+2*tau), ..., x(t+(m-1)*tau)]

  where:
  - tau (tau) is the time delay
  - m is the embedding dimension

  ### Optimal Delay Selection

  Two primary methods for selecting the optimal delay tau:

  **Autocorrelation Method:**
  Find the first zero-crossing or first minimum of the autocorrelation function:

      C(tau) = E[(x(t) - mu)(x(t+tau) - mu)] / sigma^2

  **Mutual Information Method:**
  Find the first local minimum of the average mutual information:

      I(tau) = sum_{x,y} p(x,y) * log(p(x,y) / (p(x) * p(y)))

  The mutual information method is generally preferred as it captures nonlinear
  dependencies that autocorrelation may miss.

  ### Optimal Dimension Selection (False Nearest Neighbors)

  The False Nearest Neighbors (FNN) algorithm identifies when the embedding
  dimension is sufficient by checking if apparent neighbors in dimension m
  remain neighbors in dimension m+1.

  A neighbor is classified as "false" if:

      |x_{m+1}(i) - x_{m+1}(j)| / ||X_m(i) - X_m(j)|| > R_tol

  where R_tol is typically 10-15.

  The optimal dimension is reached when the FNN percentage drops below
  a threshold (typically 1-5%).

  ## Applications

  - Chaotic time series analysis
  - Dimension estimation of strange attractors
  - Lyapunov exponent calculation (requires proper embedding)
  - Recurrence quantification analysis
  - Nonlinear prediction

  ## Examples

      # Generate a chaotic signal (Lorenz system x-component)
      signal = generate_lorenz_signal(1000)

      # Reconstruct the attractor
      {:ok, result} = TakensEmbedding.reconstruct_attractor(signal)

      # Access the embedded state space
      embedded_states = result.embedded
      optimal_delay = result.delay
      optimal_dimension = result.dimension

  ## References

  - Takens, F. (1981). "Detecting strange attractors in turbulence."
    Lecture Notes in Mathematics, Vol. 898.
  - Fraser, A.M. & Swinney, H.L. (1986). "Independent coordinates for
    strange attractors from mutual information." Physical Review A.
  - Kennel, M.B., Brown, R., & Abarbanel, H.D.I. (1992). "Determining
    embedding dimension for phase-space reconstruction using a geometrical
    construction." Physical Review A.
  - Cao, L. (1997). "Practical method for determining the minimum
    embedding dimension of a scalar time series." Physica D.

  """

  @type signal :: [number()]
  @type state :: [float()]
  @type embedded :: [state()]
  @type result(t) :: {:ok, t} | {:error, atom()}

  @epsilon 1.0e-10
  @default_r_tol 15.0
  @default_fnn_threshold 0.05
  @default_max_delay 100
  @default_max_dimension 20
  @default_num_bins 64

  # ============================================================================
  # Core Embedding Functions
  # ============================================================================

  @doc """
  Perform time-delay embedding on a scalar time series.

  Transforms a scalar time series x(t) into a sequence of m-dimensional
  state vectors using time delay tau:

      x(t) -> [x(t), x(t+tau), x(t+2*tau), ..., x(t+(m-1)*tau)]

  ## Parameters

  - `signal` - The scalar time series to embed
  - `dimension` - Embedding dimension m (number of coordinates)
  - `delay` - Time delay tau between successive coordinates

  ## Returns

  `{:ok, embedded}` where embedded is a list of m-dimensional state vectors,
  or `{:error, reason}` if embedding fails.

  ## Examples

      iex> signal = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]
      iex> {:ok, embedded} = PrismaticBifurcation.Numerical.TakensEmbedding.embed(signal, 3, 1)
      iex> length(embedded)
      5
      iex> hd(embedded)
      [1.0, 2.0, 3.0]

      iex> signal = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]
      iex> {:ok, embedded} = PrismaticBifurcation.Numerical.TakensEmbedding.embed(signal, 2, 2)
      iex> embedded
      [[1.0, 3.0], [2.0, 4.0], [3.0, 5.0], [4.0, 6.0]]

      iex> PrismaticBifurcation.Numerical.TakensEmbedding.embed([1.0, 2.0], 3, 1)
      {:error, :insufficient_data}

      iex> PrismaticBifurcation.Numerical.TakensEmbedding.embed([], 2, 1)
      {:error, :empty_signal}

  """
  @spec embed(signal(), pos_integer(), pos_integer()) :: result(embedded())
  def embed(signal, dimension, delay)
      when is_list(signal) and is_integer(dimension) and dimension > 0 and
           is_integer(delay) and delay > 0 do
    n = length(signal)

    cond do
      n == 0 ->
        {:error, :empty_signal}

      n < (dimension - 1) * delay + 1 ->
        {:error, :insufficient_data}

      true ->
        signal_list = Enum.map(signal, &to_float/1)
        max_idx = n - (dimension - 1) * delay

        embedded = for i <- 0..(max_idx - 1) do
          for d <- 0..(dimension - 1) do
            Enum.at(signal_list, i + d * delay)
          end
        end

        {:ok, embedded}
    end
  end

  def embed(_signal, _dimension, _delay), do: {:error, :invalid_parameters}

  # ============================================================================
  # Optimal Delay Selection
  # ============================================================================

  @doc """
  Find the optimal time delay using mutual information or autocorrelation.

  ## Parameters

  - `signal` - The scalar time series
  - `opts` - Options:
    - `:method` - `:mutual_information` (default) or `:autocorrelation`
    - `:max_delay` - Maximum delay to search (default: 100)
    - `:num_bins` - Number of bins for histogram (mutual information only, default: 64)

  ## Returns

  `{:ok, %{delay: tau, method: method, values: [...]}}` or `{:error, reason}`

  ## Examples

      iex> signal = for i <- 1..200, do: :math.sin(2 * :math.pi() * i / 20)
      iex> {:ok, result} = PrismaticBifurcation.Numerical.TakensEmbedding.optimal_delay(signal)
      iex> result.delay >= 1
      true

      iex> {:ok, result} = PrismaticBifurcation.Numerical.TakensEmbedding.optimal_delay([1.0, 2.0, 3.0, 4.0, 5.0])
      iex> result.delay >= 1
      true

      iex> PrismaticBifurcation.Numerical.TakensEmbedding.optimal_delay([])
      {:error, :empty_signal}

  """
  @spec optimal_delay(signal(), keyword()) :: result(map())
  def optimal_delay(signal, opts \\ []) do
    method = Keyword.get(opts, :method, :mutual_information)
    max_delay = Keyword.get(opts, :max_delay, @default_max_delay)
    num_bins = Keyword.get(opts, :num_bins, @default_num_bins)

    n = length(signal)

    cond do
      n == 0 ->
        {:error, :empty_signal}

      n < 10 ->
        {:ok, %{delay: 1, method: method, values: [], message: :insufficient_data_using_default}}

      true ->
        effective_max_delay = min(max_delay, div(n, 4))

        case method do
          :mutual_information ->
            find_delay_mutual_information(signal, effective_max_delay, num_bins)

          :autocorrelation ->
            find_delay_autocorrelation(signal, effective_max_delay)

          _ ->
            {:error, :unknown_method}
        end
    end
  end

  @spec find_delay_mutual_information(signal(), pos_integer(), pos_integer()) :: result(map())
  defp find_delay_mutual_information(signal, max_delay, num_bins) do
    signal_list = Enum.map(signal, &to_float/1)

    # Compute mutual information for each delay
    mi_values = for tau <- 1..max_delay do
      mi = mutual_information(signal_list, tau, num_bins)
      {tau, mi}
    end

    # Find first local minimum
    optimal = mi_values
      |> Enum.chunk_every(3, 1, :discard)
      |> Enum.find(fn [{_, mi1}, {_tau, mi2}, {_, mi3}] ->
        mi2 < mi1 and mi2 <= mi3
      end)
      |> case do
        [{_, _}, {tau, _}, {_, _}] -> tau
        nil ->
          # No local minimum found, use the delay with minimum MI
          {tau, _} = Enum.min_by(mi_values, fn {_, mi} -> mi end)
          tau
      end

    {:ok, %{
      delay: optimal,
      method: :mutual_information,
      values: mi_values
    }}
  end

  @spec find_delay_autocorrelation(signal(), pos_integer()) :: result(map())
  defp find_delay_autocorrelation(signal, max_delay) do
    signal_list = Enum.map(signal, &to_float/1)

    # Compute autocorrelation for each delay
    ac_values = for tau <- 1..max_delay do
      ac = autocorrelation(signal_list, tau)
      {tau, ac}
    end

    # Find first zero crossing or first local minimum
    optimal = ac_values
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.find_index(fn [{_, ac1}, {_, ac2}] ->
        ac1 >= 0 and ac2 < 0  # Zero crossing
      end)
      |> case do
        nil ->
          # No zero crossing, find first local minimum
          ac_values
          |> Enum.chunk_every(3, 1, :discard)
          |> Enum.find(fn [{_, ac1}, {_tau, ac2}, {_, ac3}] ->
            ac2 < ac1 and ac2 <= ac3
          end)
          |> case do
            [{_, _}, {tau, _}, {_, _}] -> tau
            nil -> max(1, div(max_delay, 4))
          end

        idx ->
          idx + 1
      end

    {:ok, %{
      delay: optimal,
      method: :autocorrelation,
      values: ac_values
    }}
  end

  @spec mutual_information(signal(), pos_integer(), pos_integer()) :: float()
  defp mutual_information(signal, delay, num_bins) do
    n = length(signal)

    if n <= delay do
      0.0
    else
      # Get the overlapping portions
      x = Enum.take(signal, n - delay)
      y = Enum.drop(signal, delay) |> Enum.take(n - delay)

      # Compute marginal and joint histograms
      {x_hist, y_hist, joint_hist, x_min, x_max, y_min, y_max} =
        compute_histograms(x, y, num_bins)

      # Compute mutual information
      x_range = x_max - x_min + @epsilon
      y_range = y_max - y_min + @epsilon
      total = length(x)

      # I(X;Y) = sum p(x,y) * log(p(x,y) / (p(x) * p(y)))
      mi = Enum.reduce(joint_hist, 0.0, fn {{i, j}, count}, acc ->
        if count > 0 do
          p_xy = count / total
          p_x = Map.get(x_hist, i, 0) / total
          p_y = Map.get(y_hist, j, 0) / total

          if p_x > @epsilon and p_y > @epsilon do
            acc + p_xy * :math.log(p_xy / (p_x * p_y))
          else
            acc
          end
        else
          acc
        end
      end)

      max(0.0, mi) * (x_range * y_range)  # Scale-independent normalization
    end
  end

  @spec compute_histograms(signal(), signal(), pos_integer()) ::
    {map(), map(), map(), float(), float(), float(), float()}
  defp compute_histograms(x, y, num_bins) do
    x_min = Enum.min(x)
    x_max = Enum.max(x)
    y_min = Enum.min(y)
    y_max = Enum.max(y)

    x_range = x_max - x_min + @epsilon
    y_range = y_max - y_min + @epsilon

    # Build histograms
    {x_hist, y_hist, joint_hist} = Enum.zip(x, y)
      |> Enum.reduce({%{}, %{}, %{}}, fn {xi, yi}, {xh, yh, jh} ->
        i = min(num_bins - 1, floor((xi - x_min) / x_range * num_bins))
        j = min(num_bins - 1, floor((yi - y_min) / y_range * num_bins))

        {
          Map.update(xh, i, 1, &(&1 + 1)),
          Map.update(yh, j, 1, &(&1 + 1)),
          Map.update(jh, {i, j}, 1, &(&1 + 1))
        }
      end)

    {x_hist, y_hist, joint_hist, x_min, x_max, y_min, y_max}
  end

  @spec autocorrelation(signal(), pos_integer()) :: float()
  defp autocorrelation(signal, delay) do
    n = length(signal)

    if n <= delay do
      0.0
    else
      mean = Enum.sum(signal) / n
      variance = signal |> Enum.map(&(:math.pow(&1 - mean, 2))) |> Enum.sum()

      if variance < @epsilon do
        0.0
      else
        covariance = for i <- 0..(n - delay - 1) do
          x = Enum.at(signal, i) - mean
          y = Enum.at(signal, i + delay) - mean
          x * y
        end
        |> Enum.sum()

        covariance / variance
      end
    end
  end

  # ============================================================================
  # Optimal Dimension Selection (False Nearest Neighbors)
  # ============================================================================

  @doc """
  Find the optimal embedding dimension using the False Nearest Neighbors (FNN) method.

  ## Parameters

  - `signal` - The scalar time series
  - `opts` - Options:
    - `:delay` - Time delay (default: auto-computed)
    - `:max_dimension` - Maximum dimension to test (default: 20)
    - `:r_tol` - Tolerance ratio for FNN detection (default: 15.0)
    - `:fnn_threshold` - Threshold for FNN percentage (default: 0.05 = 5%)
    - `:sample_size` - Number of points to sample (default: min(500, n/2))

  ## Returns

  `{:ok, %{dimension: m, fnn_percentages: [...], delay: tau}}` or `{:error, reason}`

  ## Examples

      iex> signal = for i <- 1..500, do: :math.sin(2 * :math.pi() * i / 20)
      iex> {:ok, result} = PrismaticBifurcation.Numerical.TakensEmbedding.optimal_dimension(signal)
      iex> result.dimension >= 1 and result.dimension <= 20
      true

      iex> PrismaticBifurcation.Numerical.TakensEmbedding.optimal_dimension([])
      {:error, :empty_signal}

  """
  @spec optimal_dimension(signal(), keyword()) :: result(map())
  def optimal_dimension(signal, opts \\ []) do
    n = length(signal)

    cond do
      n == 0 ->
        {:error, :empty_signal}

      n < 50 ->
        {:ok, %{dimension: 2, fnn_percentages: [], delay: 1, message: :insufficient_data_using_default}}

      true ->
        max_dimension = Keyword.get(opts, :max_dimension, @default_max_dimension)
        r_tol = Keyword.get(opts, :r_tol, @default_r_tol)
        fnn_threshold = Keyword.get(opts, :fnn_threshold, @default_fnn_threshold)
        sample_size = Keyword.get(opts, :sample_size, min(500, div(n, 2)))

        # Get or compute delay
        delay = case Keyword.get(opts, :delay) do
          nil ->
            {:ok, result} = optimal_delay(signal)
            result.delay
          d -> d
        end

        signal_list = Enum.map(signal, &to_float/1)

        # Compute FNN percentage for each dimension
        fnn_percentages = for dim <- 1..(max_dimension - 1) do
          fnn_pct = compute_fnn_percentage(signal_list, dim, delay, r_tol, sample_size)
          {dim, fnn_pct}
        end

        # Find first dimension where FNN drops below threshold
        optimal_dim = fnn_percentages
          |> Enum.find(fn {_, pct} -> pct < fnn_threshold end)
          |> case do
            {dim, _} -> dim
            nil ->
              # No dimension met threshold, use dimension with minimum FNN
              {dim, _} = Enum.min_by(fnn_percentages, fn {_, pct} -> pct end)
              dim
          end

        {:ok, %{
          dimension: optimal_dim,
          fnn_percentages: fnn_percentages,
          delay: delay,
          threshold: fnn_threshold
        }}
    end
  end

  @spec compute_fnn_percentage(signal(), pos_integer(), pos_integer(), float(), pos_integer()) :: float()
  defp compute_fnn_percentage(signal, dim, delay, r_tol, sample_size) do
    # Embed in dimension dim and dim+1
    case {embed(signal, dim, delay), embed(signal, dim + 1, delay)} do
      {{:ok, embedded_m}, {:ok, embedded_m1}} ->
        n_m = length(embedded_m)
        n_m1 = length(embedded_m1)
        n = min(n_m, n_m1)

        if n < 10 do
          1.0
        else
          # Sample indices
          actual_sample_size = min(sample_size, n - 1)
          sample_indices = if actual_sample_size >= n - 1 do
            Enum.to_list(0..(n - 2))
          else
            Enum.take_random(0..(n - 2), actual_sample_size)
          end

          # Count false neighbors
          false_count = Enum.count(sample_indices, fn i ->
            point_m = Enum.at(embedded_m, i)
            point_m1 = Enum.at(embedded_m1, i)

            # Find nearest neighbor in m-dimensional space
            case find_nearest_neighbor(embedded_m, point_m, i, 1) do
              {:ok, {j, dist_m}} when dist_m > @epsilon and j < n_m1 ->
                neighbor_m1 = Enum.at(embedded_m1, j)

                # Check if it's a false neighbor
                extra_dim_dist = abs(List.last(point_m1) - List.last(neighbor_m1))
                extra_dim_dist / dist_m > r_tol

              _ ->
                false
            end
          end)

          false_count / actual_sample_size
        end

      _ ->
        1.0
    end
  end

  @doc """
  Compute the False Nearest Neighbors analysis for a given embedding.

  Returns detailed FNN analysis including neighbor distances and classification.

  ## Parameters

  - `signal` - The scalar time series
  - `dimension` - Embedding dimension
  - `delay` - Time delay
  - `opts` - Options:
    - `:r_tol` - Tolerance ratio for FNN detection (default: 15.0)
    - `:a_tol` - Absolute tolerance based on attractor size (default: 2.0)
    - `:sample_size` - Number of points to sample

  ## Returns

  `{:ok, %{fnn_percentage: float, details: [...]}}` or `{:error, reason}`

  ## Examples

      iex> signal = for i <- 1..200, do: :math.sin(2 * :math.pi() * i / 20)
      iex> {:ok, result} = PrismaticBifurcation.Numerical.TakensEmbedding.false_nearest_neighbors(signal, 2, 5)
      iex> result.fnn_percentage >= 0.0 and result.fnn_percentage <= 1.0
      true

      iex> PrismaticBifurcation.Numerical.TakensEmbedding.false_nearest_neighbors([], 2, 1)
      {:error, :empty_signal}

  """
  @spec false_nearest_neighbors(signal(), pos_integer(), pos_integer(), keyword()) :: result(map())
  def false_nearest_neighbors(signal, dimension, delay, opts \\ []) do
    r_tol = Keyword.get(opts, :r_tol, @default_r_tol)
    a_tol = Keyword.get(opts, :a_tol, 2.0)
    sample_size = Keyword.get(opts, :sample_size, 500)

    n = length(signal)

    cond do
      n == 0 ->
        {:error, :empty_signal}

      n < (dimension + 1) * delay + 10 ->
        {:error, :insufficient_data}

      true ->
        signal_list = Enum.map(signal, &to_float/1)

        # Compute attractor size (standard deviation)
        mean = Enum.sum(signal_list) / n
        attractor_size = :math.sqrt(
          Enum.reduce(signal_list, 0.0, fn x, acc -> acc + (x - mean) * (x - mean) end) / n
        )

        case {embed(signal_list, dimension, delay), embed(signal_list, dimension + 1, delay)} do
          {{:ok, embedded_m}, {:ok, embedded_m1}} ->
            n_m = length(embedded_m)
            n_m1 = length(embedded_m1)
            n_points = min(n_m, n_m1)

            actual_sample_size = min(sample_size, n_points - 1)
            sample_indices = if actual_sample_size >= n_points - 1 do
              Enum.to_list(0..(n_points - 2))
            else
              Enum.take_random(0..(n_points - 2), actual_sample_size)
            end

            details = for i <- sample_indices do
              point_m = Enum.at(embedded_m, i)
              point_m1 = Enum.at(embedded_m1, i)

              case find_nearest_neighbor(embedded_m, point_m, i, 1) do
                {:ok, {j, dist_m}} when dist_m > @epsilon and j < n_m1 ->
                  neighbor_m1 = Enum.at(embedded_m1, j)

                  extra_dim_dist = abs(List.last(point_m1) - List.last(neighbor_m1))
                  criterion_1 = extra_dim_dist / dist_m
                  dist_m1 = euclidean_distance(point_m1, neighbor_m1)
                  criterion_2 = dist_m1 / attractor_size

                  is_false = criterion_1 > r_tol or criterion_2 > a_tol

                  %{
                    index: i,
                    neighbor_index: j,
                    distance_m: dist_m,
                    extra_dim_distance: extra_dim_dist,
                    criterion_1: criterion_1,
                    criterion_2: criterion_2,
                    is_false_neighbor: is_false
                  }

                _ ->
                  nil
              end
            end
            |> Enum.reject(&is_nil/1)

            false_count = Enum.count(details, & &1.is_false_neighbor)
            fnn_percentage = if details != [] do
              false_count / length(details)
            else
              1.0
            end

            {:ok, %{
              fnn_percentage: fnn_percentage,
              false_neighbor_count: false_count,
              total_analyzed: length(details),
              details: details,
              r_tol: r_tol,
              a_tol: a_tol,
              attractor_size: attractor_size
            }}

          _ ->
            {:error, :embedding_failed}
        end
    end
  end

  # ============================================================================
  # Full Attractor Reconstruction Pipeline
  # ============================================================================

  @doc """
  Reconstruct the attractor from a scalar time series.

  This is the main entry point that combines optimal parameter selection
  with time-delay embedding to produce a reconstructed phase space.

  ## Parameters

  - `signal` - The scalar time series
  - `opts` - Options:
    - `:delay` - Time delay (default: auto-computed)
    - `:dimension` - Embedding dimension (default: auto-computed)
    - `:delay_method` - Method for delay selection (default: :mutual_information)
    - `:max_dimension` - Maximum dimension to test for FNN (default: 20)
    - `:fnn_threshold` - Threshold for FNN percentage (default: 0.05)

  ## Returns

  `{:ok, %{embedded: [...], delay: tau, dimension: m, ...}}` or `{:error, reason}`

  ## Examples

      iex> signal = for i <- 1..500, do: :math.sin(2 * :math.pi() * i / 20) + :rand.uniform() * 0.1
      iex> {:ok, result} = PrismaticBifurcation.Numerical.TakensEmbedding.reconstruct_attractor(signal)
      iex> result.embedded != []
      true

      iex> PrismaticBifurcation.Numerical.TakensEmbedding.reconstruct_attractor([])
      {:error, :empty_signal}

  """
  @spec reconstruct_attractor(signal(), keyword()) :: result(map())
  def reconstruct_attractor(signal, opts \\ []) do
    n = length(signal)

    cond do
      n == 0 ->
        {:error, :empty_signal}

      n < 50 ->
        {:error, :insufficient_data}

      true ->
        signal_list = Enum.map(signal, &to_float/1)

        # Get or compute optimal delay
        delay = case Keyword.get(opts, :delay) do
          nil ->
            delay_method = Keyword.get(opts, :delay_method, :mutual_information)
            {:ok, delay_result} = optimal_delay(signal_list, method: delay_method)
            delay_result.delay
          d -> d
        end

        # Get or compute optimal dimension
        dimension = case Keyword.get(opts, :dimension) do
          nil ->
            max_dim = Keyword.get(opts, :max_dimension, @default_max_dimension)
            fnn_thresh = Keyword.get(opts, :fnn_threshold, @default_fnn_threshold)
            {:ok, dim_result} = optimal_dimension(signal_list,
              delay: delay, max_dimension: max_dim, fnn_threshold: fnn_thresh)
            dim_result.dimension
          d -> d
        end

        # Perform embedding
        case embed(signal_list, dimension, delay) do
          {:ok, embedded} ->
            # Compute additional statistics
            {:ok, %{
              embedded: embedded,
              delay: delay,
              dimension: dimension,
              num_points: length(embedded),
              original_length: n,
              effective_length: n - (dimension - 1) * delay,
              parameters: %{
                delay: delay,
                dimension: dimension
              }
            }}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  # ============================================================================
  # Additional Analysis Functions
  # ============================================================================

  @doc """
  Compute the Cao criterion for embedding dimension selection.

  Cao's method (1997) provides a practical alternative to FNN that is
  less sensitive to noise. It computes the ratio E1(d) = E(d+1)/E(d)
  where E(d) is the mean of ||X_{d+1}(i) - X_{d+1}(j(i))|| / ||X_d(i) - X_d(j(i))||.

  The optimal dimension is where E1(d) stops changing significantly.

  ## Parameters

  - `signal` - The scalar time series
  - `delay` - Time delay tau
  - `opts` - Options:
    - `:max_dimension` - Maximum dimension to test (default: 15)

  ## Returns

  `{:ok, %{dimension: m, e1_values: [...], e2_values: [...]}}` or `{:error, reason}`

  ## Examples

      iex> signal = for i <- 1..300, do: :math.sin(2 * :math.pi() * i / 20)
      iex> {:ok, result} = PrismaticBifurcation.Numerical.TakensEmbedding.cao_criterion(signal, 5)
      iex> result.dimension >= 1
      true

  """
  @spec cao_criterion(signal(), pos_integer(), keyword()) :: result(map())
  def cao_criterion(signal, delay, opts \\ []) do
    max_dimension = Keyword.get(opts, :max_dimension, 15)
    n = length(signal)

    cond do
      n == 0 ->
        {:error, :empty_signal}

      n < 50 ->
        {:error, :insufficient_data}

      true ->
        signal_list = Enum.map(signal, &to_float/1)

        # Compute E(d) for each dimension
        e_values = for dim <- 1..max_dimension do
          compute_cao_e(signal_list, dim, delay)
        end

        # Compute E1(d) = E(d+1)/E(d)
        e1_values = e_values
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.with_index(1)
          |> Enum.map(fn {[e_d, e_d1], d} ->
            ratio = if e_d > @epsilon, do: e_d1 / e_d, else: 1.0
            {d, ratio}
          end)

        # Compute E2(d) for distinguishing deterministic vs stochastic
        e_star_values = for dim <- 1..max_dimension do
          compute_cao_e_star(signal_list, dim, delay)
        end

        e2_values = e_star_values
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.with_index(1)
          |> Enum.map(fn {[e_d, e_d1], d} ->
            ratio = if e_d > @epsilon, do: e_d1 / e_d, else: 1.0
            {d, ratio}
          end)

        # Find dimension where E1 saturates (stops increasing toward 1)
        optimal_dim = e1_values
          |> Enum.find(fn {_, ratio} -> ratio > 0.95 end)
          |> case do
            {d, _} -> d
            nil -> min(max_dimension - 1, 3)
          end

        {:ok, %{
          dimension: optimal_dim,
          e1_values: e1_values,
          e2_values: e2_values,
          delay: delay
        }}
    end
  end

  @spec compute_cao_e(signal(), pos_integer(), pos_integer()) :: float()
  defp compute_cao_e(signal, dim, delay) do
    case {embed(signal, dim, delay), embed(signal, dim + 1, delay)} do
      {{:ok, embedded_d}, {:ok, embedded_d1}} ->
        n_d = length(embedded_d)
        n_d1 = length(embedded_d1)
        n = min(n_d, n_d1)

        if n < 10 do
          1.0
        else
          sample_size = min(200, n - 1)
          sample_indices = Enum.take_random(0..(n - 2), sample_size)

          ratios = for i <- sample_indices do
            point_d = Enum.at(embedded_d, i)
            point_d1 = Enum.at(embedded_d1, i)

            case find_nearest_neighbor(embedded_d, point_d, i, 1) do
              {:ok, {j, dist_d}} when dist_d > @epsilon and j < n_d1 ->
                neighbor_d1 = Enum.at(embedded_d1, j)
                dist_d1 = euclidean_distance(point_d1, neighbor_d1)
                dist_d1 / dist_d

              _ ->
                nil
            end
          end
          |> Enum.reject(&is_nil/1)

          if ratios != [] do
            Enum.sum(ratios) / length(ratios)
          else
            1.0
          end
        end

      _ ->
        1.0
    end
  end

  @spec compute_cao_e_star(signal(), pos_integer(), pos_integer()) :: float()
  defp compute_cao_e_star(signal, dim, delay) do
    n = length(signal)

    if n <= dim * delay + 1 do
      0.0
    else
      sample_size = min(200, n - dim * delay - 1)
      sample_indices = Enum.take_random(0..(n - dim * delay - 2), sample_size)

      diffs = for i <- sample_indices do
        abs(Enum.at(signal, i + dim * delay) - Enum.at(signal, i + (dim - 1) * delay))
      end

      Enum.sum(diffs) / length(diffs)
    end
  end

  @doc """
  Validate embedding parameters by checking embedding quality metrics.

  ## Parameters

  - `signal` - The scalar time series
  - `dimension` - Embedding dimension
  - `delay` - Time delay
  - `opts` - Additional options

  ## Returns

  `{:ok, %{valid: boolean, metrics: %{...}}}` or `{:error, reason}`

  ## Examples

      iex> signal = for i <- 1..200, do: :math.sin(2 * :math.pi() * i / 20)
      iex> {:ok, result} = PrismaticBifurcation.Numerical.TakensEmbedding.validate_embedding(signal, 3, 5)
      iex> is_boolean(result.valid)
      true

  """
  @spec validate_embedding(signal(), pos_integer(), pos_integer(), keyword()) :: result(map())
  def validate_embedding(signal, dimension, delay, opts \\ []) do
    n = length(signal)

    cond do
      n == 0 ->
        {:error, :empty_signal}

      n < 50 ->
        {:error, :insufficient_data}

      true ->
        signal_list = Enum.map(signal, &to_float/1)

        # Check FNN percentage
        {:ok, fnn_result} = false_nearest_neighbors(signal_list, dimension, delay, opts)

        # Check autocorrelation at delay
        ac = autocorrelation(signal_list, delay)

        # Check effective data utilization
        effective_length = n - (dimension - 1) * delay
        utilization = effective_length / n

        valid = fnn_result.fnn_percentage < 0.1 and
                abs(ac) < 0.5 and
                utilization > 0.5

        {:ok, %{
          valid: valid,
          metrics: %{
            fnn_percentage: fnn_result.fnn_percentage,
            autocorrelation_at_delay: ac,
            data_utilization: utilization,
            effective_length: effective_length
          },
          recommendations: generate_recommendations(
            fnn_result.fnn_percentage, ac, utilization, dimension, delay
          )
        }}
    end
  end

  @spec generate_recommendations(float(), float(), float(), pos_integer(), pos_integer()) :: [String.t()]
  defp generate_recommendations(fnn_pct, ac, utilization, dimension, delay) do
    recommendations = []

    recommendations = if fnn_pct >= 0.1 do
      ["Increase embedding dimension (currently #{dimension})" | recommendations]
    else
      recommendations
    end

    recommendations = if abs(ac) >= 0.5 do
      ["Increase delay (currently #{delay}) - coordinates are too correlated" | recommendations]
    else
      recommendations
    end

    recommendations = if utilization <= 0.5 do
      ["Reduce delay or dimension to improve data utilization" | recommendations]
    else
      recommendations
    end

    if recommendations == [] do
      ["Embedding parameters appear optimal"]
    else
      recommendations
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  @spec find_nearest_neighbor(embedded(), state(), non_neg_integer(), pos_integer()) ::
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

  @spec euclidean_distance(state(), state()) :: float()
  defp euclidean_distance(v1, v2) do
    Enum.zip(v1, v2)
    |> Enum.map(fn {a, b} -> (a - b) * (a - b) end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  @spec to_float(number()) :: float()
  defp to_float(x) when is_float(x), do: x
  defp to_float(x) when is_integer(x), do: x * 1.0
  defp to_float(x), do: x * 1.0
end
