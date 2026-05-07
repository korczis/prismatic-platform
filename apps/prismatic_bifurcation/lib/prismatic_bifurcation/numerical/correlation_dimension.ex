# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# credo:disable-for-this-file Credo.Check.Refactor.CyclomaticComplexity
# Why: Grassberger-Procaccia correlation dimension — phase-space reconstruction algorithm intrinsically nests by mathematical structure.
defmodule PrismaticBifurcation.Numerical.CorrelationDimension do
  @moduledoc """
  Correlation Dimension estimation for characterizing strange attractors in chaotic systems.

  Implements the Grassberger-Procaccia algorithm for estimating the fractal dimension
  of dynamical systems from time series data. This module provides comprehensive tools
  for phase space reconstruction, correlation sum computation, and dimension estimation.

  ## Mathematical Background

  ### Correlation Dimension (D2)

  The correlation dimension quantifies the complexity of a strange attractor by measuring
  how the density of points scales with distance. It is defined as:

  D2 = lim(r -> 0) [log(C(r)) / log(r)]

  where C(r) is the correlation sum - the fraction of point pairs within distance r.

  For a dataset of N points in reconstructed phase space:

  C(r) = (2 / N(N-1)) * sum_{i<j} H(r - ||x_i - x_j||)

  where H is the Heaviside step function.

  ### Interpretation of D2 Values

  | D2 Range | Interpretation |
  |----------|----------------|
  | D2 < 1 | Point or periodic orbit (fixed point attractor) |
  | D2 ~ 1-2 | Limit cycle (periodic attractor) |
  | D2 > 2 | Strange attractor (deterministic chaos) |
  | Non-integer D2 | Fractal structure characteristic of chaos |
  | D2 ~ embedding dim | Likely random/stochastic process |

  ### Grassberger-Procaccia Algorithm

  The algorithm estimates D2 by:

  1. **Phase Space Reconstruction**: Embed the scalar time series using time-delay
     embedding (Takens' theorem): x(t) -> [x(t), x(t+tau), ..., x(t+(m-1)*tau)]

  2. **Correlation Sum Computation**: For a range of radii r, compute C(r)

  3. **Scaling Region Detection**: Identify the linear region in log(C(r)) vs log(r)

  4. **Slope Estimation**: D2 is the slope of the linear regression in the scaling region

  ### Theiler Window

  To avoid temporal correlations biasing the correlation sum, we exclude pairs
  of points that are within a Theiler window w of each other:

  C(r) = (2 / M) * sum_{|i-j| > w} H(r - ||x_i - x_j||)

  where M is the number of valid pairs.

  ### Related Dimensions

  - **Box-Counting Dimension (D0)**: Based on how many boxes needed to cover the attractor
  - **Information Dimension (D1)**: Weighted by probability of occupation
  - **Correlation Dimension (D2)**: Based on correlation sum (this module)

  These satisfy: D0 >= D1 >= D2 (generalized dimensions hierarchy)

  ## Applications

  - **Chaos Detection**: Non-integer D2 indicates deterministic chaos
  - **Attractor Characterization**: Estimate complexity of the underlying dynamics
  - **Embedding Dimension Selection**: D2 should saturate at sufficient embedding dimension
  - **System Identification**: Compare D2 across different operating conditions
  - **Noise Filtering**: D2 can help distinguish signal from noise

  ## References

  - Grassberger, P., & Procaccia, I. (1983). "Characterization of Strange Attractors"
  - Theiler, J. (1986). "Spurious dimension from correlation algorithms"
  - Kantz, H., & Schreiber, T. (2004). "Nonlinear Time Series Analysis"
  - Eckmann, J.P., & Ruelle, D. (1985). "Ergodic theory of chaos"

  ## Examples

      iex> alias PrismaticBifurcation.Numerical.CorrelationDimension
      iex> # Generate Henon map data (known D2 ~ 1.22)
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> henon = Enum.reduce(1..499, [{0.1, 0.1}], fn _, [{x, y} | _] = acc ->
      ...>   new_x = 1.0 - 1.4 * x * x + y
      ...>   new_y = 0.3 * x
      ...>   [{new_x, new_y} | acc]
      ...> end) |> Enum.map(fn {x, _} -> x end) |> Enum.reverse()
      iex> {:ok, result} = CorrelationDimension.grassberger_procaccia(henon)
      iex> is_float(result.dimension)
      true

  """

  alias PrismaticBifurcation.Numerical.Lyapunov

  @type signal :: [float()]
  @type point :: [float()]
  @type embedded :: [point()]
  @type result :: {:ok, float()} | {:error, atom()}
  @type result_map :: {:ok, map()} | {:error, atom()}

  @epsilon 1.0e-10
  @min_pairs 50

  # ============================================================================
  # Correlation Dimension Estimation
  # ============================================================================

  @doc """
  Estimate the correlation dimension of a time series using the Grassberger-Procaccia algorithm.

  This is the main entry point for correlation dimension estimation. It performs
  phase space reconstruction, computes correlation sums across multiple radii,
  identifies the scaling region, and estimates D2 from the slope.

  ## Parameters

  - `signal` - Time series data (list of floats)

  ## Options

  - `:embedding_dim` - Embedding dimension m (default: auto-detect)
  - `:delay` - Time delay tau for embedding (default: auto-detect)
  - `:theiler_window` - Minimum temporal separation (default: delay)
  - `:num_radii` - Number of radius values to test (default: 20)
  - `:r_min` - Minimum radius (default: auto)
  - `:r_max` - Maximum radius (default: auto)

  ## Returns

  `{:ok, dimension}` where dimension is the estimated D2, or `{:error, reason}`.

  ## Examples

      iex> # Periodic signal should have low dimension
      iex> periodic = for i <- 1..300, do: :math.sin(2 * :math.pi * i / 20)
      iex> {:ok, d2} = PrismaticBifurcation.Numerical.CorrelationDimension.correlation_dimension(periodic)
      iex> d2 < 3.0
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.CorrelationDimension.correlation_dimension([1.0, 2.0, 3.0])
      {:error, :insufficient_data}

  """
  @spec correlation_dimension(signal(), keyword()) :: result()
  def correlation_dimension(signal, opts \\ []) when is_list(signal) do
    case grassberger_procaccia(signal, opts) do
      {:ok, %{dimension: d2}} -> {:ok, d2}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Compute the correlation sum C(r) for a given radius.

  The correlation sum measures the fraction of point pairs within distance r:

  C(r) = (2 / N(N-1)) * sum_{i<j} H(r - ||x_i - x_j||)

  ## Parameters

  - `embedded` - List of embedded state vectors
  - `radius` - Distance threshold r

  ## Options

  - `:theiler_window` - Minimum temporal separation to avoid autocorrelation bias (default: 1)
  - `:distance` - Distance metric: `:euclidean` (default) or `:chebyshev`

  ## Returns

  `{:ok, correlation_sum}` or `{:error, reason}`.

  ## Examples

      iex> # Close points with no Theiler window
      iex> embedded = [[1.0, 2.0], [1.1, 2.1], [5.0, 6.0], [5.1, 6.1], [1.2, 2.2], [5.2, 6.2]]
      iex> {:ok, c} = PrismaticBifurcation.Numerical.CorrelationDimension.correlation_sum(embedded, 0.5, theiler_window: 0)
      iex> c > 0.0
      true

      iex> # Very small radius should give small correlation sum
      iex> embedded = [[0.0, 0.0], [1.0, 1.0], [2.0, 2.0], [3.0, 3.0], [4.0, 4.0], [5.0, 5.0]]
      iex> {:ok, c} = PrismaticBifurcation.Numerical.CorrelationDimension.correlation_sum(embedded, 0.001, theiler_window: 0)
      iex> c < 0.5
      true

      iex> # Empty embedded space
      iex> PrismaticBifurcation.Numerical.CorrelationDimension.correlation_sum([], 1.0)
      {:error, :insufficient_data}

  """
  @spec correlation_sum(embedded(), float(), keyword()) :: result()
  def correlation_sum(embedded, radius, opts \\ []) when is_list(embedded) and is_float(radius) do
    n = length(embedded)
    theiler_window = Keyword.get(opts, :theiler_window, 1)
    distance_fn = get_distance_function(Keyword.get(opts, :distance, :euclidean))

    cond do
      n < 3 ->
        {:error, :insufficient_data}

      radius <= 0 ->
        {:error, :invalid_radius}

      true ->
        # Count pairs within radius (excluding Theiler window)
        {count, total_pairs} = count_pairs_within_radius(embedded, radius, theiler_window, distance_fn, n)

        if total_pairs == 0 do
          {:error, :no_valid_pairs}
        else
          c_r = count / total_pairs
          {:ok, c_r}
        end
    end
  end

  @doc """
  Compute the correlation integral C(r) for multiple radii.

  Returns a list of (log(r), log(C(r))) pairs for regression analysis.

  ## Parameters

  - `signal` - Time series data
  - `radii` - List of radius values to compute

  ## Options

  - `:embedding_dim` - Embedding dimension (default: auto-detect)
  - `:delay` - Time delay for embedding (default: auto-detect)
  - `:theiler_window` - Minimum temporal separation (default: delay)

  ## Returns

  `{:ok, [{log_r, log_c}, ...]}` or `{:error, reason}`.

  ## Examples

      iex> signal = for i <- 1..200, do: :math.sin(2 * :math.pi * i / 10) + 0.1 * :rand.uniform()
      iex> radii = [0.1, 0.2, 0.5, 1.0, 2.0]
      iex> {:ok, integral} = PrismaticBifurcation.Numerical.CorrelationDimension.correlation_integral(signal, radii)
      iex> integral != []
      true

      iex> PrismaticBifurcation.Numerical.CorrelationDimension.correlation_integral([1.0, 2.0], [0.1])
      {:error, :insufficient_data}

  """
  @spec correlation_integral(signal(), [float()], keyword()) :: {:ok, [{float(), float()}]} | {:error, atom()}
  def correlation_integral(signal, radii, opts \\ []) when is_list(signal) and is_list(radii) do
    n = length(signal)

    if n < 50 do
      {:error, :insufficient_data}
    else
      # Get embedding parameters
      embedding_dim = Keyword.get(opts, :embedding_dim) || estimate_embedding_dimension(signal)
      delay = Keyword.get(opts, :delay) || Lyapunov.estimate_delay(signal)
      theiler_window = Keyword.get(opts, :theiler_window, delay)

      # Perform embedding
      embedded_raw = Lyapunov.time_delay_embedding(signal, embedding_dim, delay)

      # Filter out any nil or invalid points
      embedded = Enum.filter(embedded_raw, fn point ->
        is_list(point) and point != [] and Enum.all?(point, &is_number/1)
      end)

      if length(embedded) < 20 do
        {:error, :insufficient_embedded_points}
      else
        # Compute correlation sum for each radius
        results = radii
          |> Enum.map(fn r ->
            case correlation_sum(embedded, r, theiler_window: theiler_window) do
              {:ok, c} when c > @epsilon ->
                {:ok, {:math.log(r), :math.log(c)}}
              _ ->
                :skip
            end
          end)
          |> Enum.filter(fn
            {:ok, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {:ok, pair} -> pair end)

        if length(results) < 3 do
          {:error, :insufficient_scaling_data}
        else
          {:ok, results}
        end
      end
    end
  end

  @doc """
  Perform full Grassberger-Procaccia analysis for correlation dimension estimation.

  This function performs the complete algorithm:
  1. Phase space reconstruction with time-delay embedding
  2. Correlation sum computation across logarithmically-spaced radii
  3. Scaling region detection
  4. Linear regression for dimension estimation
  5. Quality assessment via R-squared

  ## Parameters

  - `signal` - Time series data

  ## Options

  - `:embedding_dim` - Embedding dimension (default: auto-detect using false nearest neighbors)
  - `:delay` - Time delay for embedding (default: first minimum of autocorrelation)
  - `:theiler_window` - Temporal exclusion window (default: delay)
  - `:num_radii` - Number of radius points (default: 20)
  - `:r_min` - Minimum radius (default: 0.01 * data range)
  - `:r_max` - Maximum radius (default: 0.5 * data range)

  ## Returns

  `{:ok, %{dimension: D2, r_squared: R2, scaling_region: {r_min, r_max}, ...}}` or `{:error, reason}`.

  ## Examples

      iex> # Logistic map at r=3.9 (chaotic)
      iex> logistic = Enum.reduce(1..499, [0.1], fn _, [x | _] = acc -> [3.9 * x * (1 - x) | acc] end) |> Enum.reverse()
      iex> {:ok, result} = PrismaticBifurcation.Numerical.CorrelationDimension.grassberger_procaccia(logistic)
      iex> is_float(result.dimension) and result.dimension > 0
      true

      iex> # Results include quality metrics
      iex> logistic = Enum.reduce(1..499, [0.1], fn _, [x | _] = acc -> [3.9 * x * (1 - x) | acc] end) |> Enum.reverse()
      iex> {:ok, result} = PrismaticBifurcation.Numerical.CorrelationDimension.grassberger_procaccia(logistic)
      iex> Map.has_key?(result, :r_squared)
      true

      iex> PrismaticBifurcation.Numerical.CorrelationDimension.grassberger_procaccia([1.0, 2.0])
      {:error, :insufficient_data}

  """
  @spec grassberger_procaccia(signal(), keyword()) :: result_map()
  def grassberger_procaccia(signal, opts \\ []) when is_list(signal) do
    n = length(signal)

    if n < 100 do
      {:error, :insufficient_data}
    else
      try do
        # Get embedding parameters
        embedding_dim = Keyword.get(opts, :embedding_dim) || estimate_embedding_dimension(signal)
        delay = Keyword.get(opts, :delay) || Lyapunov.estimate_delay(signal)
        theiler_window = Keyword.get(opts, :theiler_window, delay)
        num_radii = Keyword.get(opts, :num_radii, 20)

        # Compute data range for radius bounds
        data_min = Enum.min(signal)
        data_max = Enum.max(signal)
        data_range = max(data_max - data_min, @epsilon)

        r_min = Keyword.get(opts, :r_min, 0.01 * data_range)
        r_max = Keyword.get(opts, :r_max, 0.5 * data_range)

        # Generate logarithmically-spaced radii
        log_r_min = :math.log(r_min)
        log_r_max = :math.log(r_max)
        log_step = (log_r_max - log_r_min) / (num_radii - 1)

        radii = for i <- 0..(num_radii - 1) do
          :math.exp(log_r_min + i * log_step)
        end

        # Perform embedding
        embedded_raw = Lyapunov.time_delay_embedding(signal, embedding_dim, delay)

        # Filter out any nil or invalid points
        embedded = Enum.filter(embedded_raw, fn point ->
          is_list(point) and point != [] and Enum.all?(point, &is_number/1)
        end)

        if length(embedded) < @min_pairs do
          {:error, :insufficient_embedded_points}
        else
          # Compute correlation sums
          correlation_data = compute_correlation_data(embedded, radii, theiler_window)

          if length(correlation_data) < 5 do
            {:error, :insufficient_scaling_data}
          else
            # Find scaling region and estimate dimension
            case estimate_dimension_from_scaling(correlation_data) do
              {:ok, dimension, r_squared, scaling_region} ->
                {:ok, %{
                  dimension: dimension,
                  r_squared: r_squared,
                  scaling_region: scaling_region,
                  embedding_dim: embedding_dim,
                  delay: delay,
                  theiler_window: theiler_window,
                  num_points: length(embedded),
                  correlation_data: correlation_data
                }}

              {:error, reason} ->
                {:error, reason}
            end
          end
        end
      rescue
        error -> {:error, {:grassberger_procaccia_failed, error}}
      end
    end
  end

  @doc """
  Test for optimal embedding dimension using the correlation dimension saturation method.

  As embedding dimension increases, D2 should saturate at the true correlation dimension.
  If D2 continues to grow linearly with embedding dimension, the signal is likely stochastic.

  ## Parameters

  - `signal` - Time series data

  ## Options

  - `:max_dim` - Maximum embedding dimension to test (default: 10)
  - `:delay` - Time delay for embedding (default: auto-detect)

  ## Returns

  `{:ok, optimal_dimension}` where optimal dimension is the embedding dimension at which D2 saturates.

  ## Examples

      iex> # Chaotic signal should show saturation
      iex> logistic = Enum.reduce(1..499, [0.1], fn _, [x | _] = acc -> [3.9 * x * (1 - x) | acc] end) |> Enum.reverse()
      iex> {:ok, opt_dim} = PrismaticBifurcation.Numerical.CorrelationDimension.embedding_dimension_test(logistic, max_dim: 6)
      iex> opt_dim >= 1 and opt_dim <= 6
      true

      iex> PrismaticBifurcation.Numerical.CorrelationDimension.embedding_dimension_test([1.0, 2.0])
      {:error, :insufficient_data}

  """
  @spec embedding_dimension_test(signal(), keyword()) :: {:ok, integer()} | {:error, atom()}
  def embedding_dimension_test(signal, opts \\ []) when is_list(signal) do
    n = length(signal)
    max_dim = Keyword.get(opts, :max_dim, 10)
    delay = Keyword.get(opts, :delay) || Lyapunov.estimate_delay(signal)

    min_required = (max_dim + 1) * delay + max_dim

    if n < min_required do
      {:error, :insufficient_data}
    else
      # Compute D2 for each embedding dimension
      d2_values = for dim <- 2..max_dim do
        case grassberger_procaccia(signal, embedding_dim: dim, delay: delay) do
          {:ok, %{dimension: d2}} -> {dim, d2}
          _ -> nil
        end
      end
      |> Enum.reject(&is_nil/1)

      if length(d2_values) < 3 do
        {:error, :insufficient_dimension_data}
      else
        # Find saturation point where D2 stops increasing significantly
        optimal = find_saturation_dimension(d2_values)
        {:ok, optimal}
      end
    end
  end

  @doc """
  Detect the scaling region in log-log correlation data.

  The scaling region is where log(C(r)) vs log(r) is approximately linear.
  This is identified by finding the region with minimum deviation from linearity.

  ## Parameters

  - `correlation_data` - List of {log_r, log_c} pairs

  ## Options

  - `:min_points` - Minimum points in scaling region (default: 5)
  - `:max_deviation` - Maximum allowed deviation from linearity (default: 0.1)

  ## Returns

  `{:ok, {r_min, r_max}}` indicating the scaling region bounds, or `{:error, reason}`.

  ## Examples

      iex> data = [{-2.0, -4.0}, {-1.5, -3.0}, {-1.0, -2.0}, {-0.5, -1.0}, {0.0, 0.0}]
      iex> {:ok, {r_min, r_max}} = PrismaticBifurcation.Numerical.CorrelationDimension.scaling_region(data)
      iex> r_min < r_max
      true

      iex> PrismaticBifurcation.Numerical.CorrelationDimension.scaling_region([{0.0, 0.0}])
      {:error, :insufficient_data}

  """
  @spec scaling_region([{float(), float()}], keyword()) :: {:ok, {float(), float()}} | {:error, atom()}
  def scaling_region(correlation_data, opts \\ []) when is_list(correlation_data) do
    n = length(correlation_data)
    min_points = Keyword.get(opts, :min_points, 5)

    if n < min_points do
      {:error, :insufficient_data}
    else
      # Sort by log_r
      sorted = Enum.sort_by(correlation_data, fn {log_r, _} -> log_r end)

      # Find region with best linear fit
      case find_best_linear_region(sorted, min_points) do
        {:ok, start_idx, end_idx} ->
          {log_r_min, _} = Enum.at(sorted, start_idx)
          {log_r_max, _} = Enum.at(sorted, end_idx)
          {:ok, {:math.exp(log_r_min), :math.exp(log_r_max)}}

        :error ->
          {:error, :no_scaling_region}
      end
    end
  end

  @doc """
  Estimate the box-counting dimension (D0) of a time series.

  The box-counting dimension measures how the number of boxes needed to cover
  the attractor scales with box size:

  D0 = lim(epsilon -> 0) [log(N(epsilon)) / log(1/epsilon)]

  ## Parameters

  - `signal` - Time series data

  ## Options

  - `:embedding_dim` - Embedding dimension (default: auto-detect)
  - `:delay` - Time delay for embedding (default: auto-detect)
  - `:num_scales` - Number of box sizes to test (default: 15)

  ## Returns

  `{:ok, box_counting_dimension}` or `{:error, reason}`.

  ## Examples

      iex> periodic = for i <- 1..300, do: :math.sin(2 * :math.pi * i / 20)
      iex> {:ok, d0} = PrismaticBifurcation.Numerical.CorrelationDimension.box_counting_dimension(periodic)
      iex> d0 >= 0
      true

      iex> PrismaticBifurcation.Numerical.CorrelationDimension.box_counting_dimension([1.0])
      {:error, :insufficient_data}

  """
  @spec box_counting_dimension(signal(), keyword()) :: result()
  def box_counting_dimension(signal, opts \\ []) when is_list(signal) do
    n = length(signal)

    if n < 50 do
      {:error, :insufficient_data}
    else
      embedding_dim = Keyword.get(opts, :embedding_dim) || estimate_embedding_dimension(signal)
      delay = Keyword.get(opts, :delay) || Lyapunov.estimate_delay(signal)
      num_scales = Keyword.get(opts, :num_scales, 15)

      # Embed the signal
      embedded_raw = Lyapunov.time_delay_embedding(signal, embedding_dim, delay)

      # Filter out invalid points
      embedded = Enum.filter(embedded_raw, fn point ->
        is_list(point) and point != [] and Enum.all?(point, &is_number/1)
      end)

      if length(embedded) < 20 do
        {:error, :insufficient_embedded_points}
      else
        # Compute bounding box
        {mins, maxs} = compute_bounding_box(embedded)
        max_range = Enum.zip(mins, maxs)
          |> Enum.map(fn {min_v, max_v} -> max_v - min_v end)
          |> Enum.max()

        # Ensure we have a valid range
        max_range = max(max_range, @epsilon)

        # Generate box sizes (logarithmically spaced)
        epsilon_min = max(max_range / 100, @epsilon)
        epsilon_max = max_range / 2

        log_eps_min = :math.log(epsilon_min)
        log_eps_max = :math.log(epsilon_max)
        log_step = (log_eps_max - log_eps_min) / max(num_scales - 1, 1)

        epsilons = for i <- 0..(num_scales - 1) do
          :math.exp(log_eps_min + i * log_step)
        end

        # Count boxes at each scale
        box_counts = Enum.map(epsilons, fn eps ->
          count = count_occupied_boxes(embedded, eps, mins)
          if count > 0, do: {:math.log(1 / eps), :math.log(count)}, else: nil
        end)
        |> Enum.reject(&is_nil/1)

        if length(box_counts) < 5 do
          {:error, :insufficient_box_data}
        else
          # Linear regression to estimate D0
          {slope, _intercept, _r_squared} = linear_regression(box_counts)
          {:ok, max(0.0, slope)}
        end
      end
    end
  end

  @doc """
  Estimate the information dimension (D1) of a time series.

  The information dimension is based on the Shannon entropy of the box occupation
  probabilities:

  D1 = lim(epsilon -> 0) [sum(p_i * log(p_i)) / log(epsilon)]

  where p_i is the probability of a point falling in box i.

  ## Parameters

  - `signal` - Time series data

  ## Options

  - `:embedding_dim` - Embedding dimension (default: auto-detect)
  - `:delay` - Time delay for embedding (default: auto-detect)
  - `:num_scales` - Number of box sizes to test (default: 15)

  ## Returns

  `{:ok, information_dimension}` or `{:error, reason}`.

  ## Examples

      iex> logistic = Enum.reduce(1..499, [0.1], fn _, [x | _] = acc -> [3.9 * x * (1 - x) | acc] end) |> Enum.reverse()
      iex> {:ok, d1} = PrismaticBifurcation.Numerical.CorrelationDimension.information_dimension(logistic)
      iex> d1 >= 0
      true

      iex> PrismaticBifurcation.Numerical.CorrelationDimension.information_dimension([1.0, 2.0])
      {:error, :insufficient_data}

  """
  @spec information_dimension(signal(), keyword()) :: result()
  def information_dimension(signal, opts \\ []) when is_list(signal) do
    n = length(signal)

    if n < 50 do
      {:error, :insufficient_data}
    else
      embedding_dim = Keyword.get(opts, :embedding_dim) || estimate_embedding_dimension(signal)
      delay = Keyword.get(opts, :delay) || Lyapunov.estimate_delay(signal)
      num_scales = Keyword.get(opts, :num_scales, 15)

      # Embed the signal
      embedded_raw = Lyapunov.time_delay_embedding(signal, embedding_dim, delay)

      # Filter out invalid points
      embedded = Enum.filter(embedded_raw, fn point ->
        is_list(point) and point != [] and Enum.all?(point, &is_number/1)
      end)

      num_points = length(embedded)

      if num_points < 20 do
        {:error, :insufficient_embedded_points}
      else
        # Compute bounding box
        {mins, maxs} = compute_bounding_box(embedded)
        max_range = Enum.zip(mins, maxs)
          |> Enum.map(fn {min_v, max_v} -> max_v - min_v end)
          |> Enum.max()

        # Ensure we have a valid range
        max_range = max(max_range, @epsilon)

        # Generate box sizes
        epsilon_min = max(max_range / 100, @epsilon)
        epsilon_max = max_range / 2

        log_eps_min = :math.log(epsilon_min)
        log_eps_max = :math.log(epsilon_max)
        log_step = (log_eps_max - log_eps_min) / max(num_scales - 1, 1)

        epsilons = for i <- 0..(num_scales - 1) do
          :math.exp(log_eps_min + i * log_step)
        end

        # Compute entropy at each scale
        entropy_data = Enum.map(epsilons, fn eps ->
          box_counts = compute_box_occupation(embedded, eps, mins)

          if map_size(box_counts) > 0 do
            # Compute Shannon entropy
            total = Enum.sum(Map.values(box_counts))
            entropy = box_counts
              |> Map.values()
              |> Enum.map(fn count ->
                p = count / total
                if p > @epsilon, do: -p * :math.log(p), else: 0.0
              end)
              |> Enum.sum()

            {:math.log(eps), entropy}
          else
            nil
          end
        end)
        |> Enum.reject(&is_nil/1)

        if length(entropy_data) < 5 do
          {:error, :insufficient_entropy_data}
        else
          # D1 = slope of entropy vs log(epsilon)
          # H(epsilon) ~ D1 * log(epsilon) + constant
          {slope, _intercept, _r_squared} = linear_regression(entropy_data)
          {:ok, max(0.0, -slope)}  # Note: negative because entropy decreases with epsilon
        end
      end
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  @spec count_pairs_within_radius(embedded(), float(), non_neg_integer(), function(), pos_integer()) ::
    {non_neg_integer(), non_neg_integer()}
  defp count_pairs_within_radius(embedded, radius, theiler_window, distance_fn, _n) do
    # Filter to ensure we only have valid points
    valid_embedded = Enum.filter(embedded, fn point ->
      is_list(point) and point != [] and Enum.all?(point, &is_number/1)
    end)

    valid_n = length(valid_embedded)

    if valid_n < 3 do
      {0, 0}
    else
      # Count pairs and total valid pairs
      {count, total} = 0..(valid_n - 2)
        |> Enum.reduce({0, 0}, fn i, {c_acc, t_acc} ->
          point_i = Enum.at(valid_embedded, i)

          start_j = i + theiler_window + 1

          if start_j > valid_n - 1 do
            {c_acc, t_acc}
          else
            {inner_count, inner_total} = start_j..(valid_n - 1)
              |> Enum.reduce({0, 0}, fn j, {ic, it} ->
                point_j = Enum.at(valid_embedded, j)
                dist = distance_fn.(point_i, point_j)

                if dist < radius do
                  {ic + 1, it + 1}
                else
                  {ic, it + 1}
                end
              end)

            {c_acc + inner_count, t_acc + inner_total}
          end
        end)

      {count, total}
    end
  end

  @spec compute_correlation_data(embedded(), [float()], non_neg_integer()) :: [{float(), float()}]
  defp compute_correlation_data(embedded, radii, theiler_window) do
    radii
    |> Enum.map(fn r ->
      case correlation_sum(embedded, r, theiler_window: theiler_window) do
        {:ok, c} when c > @epsilon ->
          {:math.log(r), :math.log(c)}
        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  @spec estimate_dimension_from_scaling([{float(), float()}]) ::
    {:ok, float(), float(), {float(), float()}} | {:error, atom()}
  defp estimate_dimension_from_scaling(correlation_data) do
    n = length(correlation_data)

    if n < 5 do
      {:error, :insufficient_data}
    else
      # Sort by log_r
      sorted = Enum.sort_by(correlation_data, fn {log_r, _} -> log_r end)

      # Find best linear region
      case find_best_linear_region(sorted, 5) do
        {:ok, start_idx, end_idx} ->
          region_data = Enum.slice(sorted, start_idx..end_idx)
          {slope, _intercept, r_squared} = linear_regression(region_data)

          {log_r_min, _} = Enum.at(sorted, start_idx)
          {log_r_max, _} = Enum.at(sorted, end_idx)

          {:ok, slope, r_squared, {:math.exp(log_r_min), :math.exp(log_r_max)}}

        :error ->
          # Fall back to using all data
          {slope, _intercept, r_squared} = linear_regression(sorted)
          {log_r_min, _} = hd(sorted)
          {log_r_max, _} = List.last(sorted)
          {:ok, slope, r_squared, {:math.exp(log_r_min), :math.exp(log_r_max)}}
      end
    end
  end

  @spec find_best_linear_region([{float(), float()}], pos_integer()) ::
    {:ok, non_neg_integer(), non_neg_integer()} | :error
  defp find_best_linear_region(sorted_data, min_points) do
    n = length(sorted_data)

    if n < min_points do
      :error
    else
      # Try all possible windows and find the one with best R^2
      best = for start_idx <- 0..(n - min_points),
                 end_idx <- (start_idx + min_points - 1)..(n - 1),
                 reduce: nil do
        acc ->
          region = Enum.slice(sorted_data, start_idx..end_idx)
          {_slope, _intercept, r_squared} = linear_regression(region)

          case acc do
            nil -> {start_idx, end_idx, r_squared}
            {_, _, best_r2} when r_squared > best_r2 -> {start_idx, end_idx, r_squared}
            _ -> acc
          end
      end

      case best do
        {start_idx, end_idx, r_squared} when r_squared > 0.9 ->
          {:ok, start_idx, end_idx}
        {start_idx, end_idx, _} ->
          {:ok, start_idx, end_idx}
        nil ->
          :error
      end
    end
  end

  @spec find_saturation_dimension([{pos_integer(), float()}]) :: pos_integer()
  defp find_saturation_dimension(d2_values) do
    # Find where D2 stops increasing significantly
    d2_values
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.find_value(fn [{dim1, d2_1}, {_dim2, d2_2}] ->
      relative_change = abs(d2_2 - d2_1) / max(d2_1, @epsilon)
      if relative_change < 0.1, do: dim1
    end)
    |> case do
      nil ->
        # Return the dimension with highest D2 if no saturation found
        {dim, _} = Enum.max_by(d2_values, fn {_, d2} -> d2 end)
        dim
      dim ->
        dim
    end
  end

  @spec estimate_embedding_dimension(signal()) :: pos_integer()
  defp estimate_embedding_dimension(signal) do
    # Use Lyapunov module's implementation if available, otherwise default
    Lyapunov.estimate_embedding_dimension(signal)
  rescue
    _ -> 3
  end

  @spec linear_regression([{float(), float()}]) :: {float(), float(), float()}
  defp linear_regression(points) do
    n = length(points)

    if n < 2 do
      {0.0, 0.0, 0.0}
    else
      {sum_x, sum_y, sum_xy, sum_xx, sum_yy} = Enum.reduce(points, {0.0, 0.0, 0.0, 0.0, 0.0},
        fn {x, y}, {sx, sy, sxy, sxx, syy} ->
          {sx + x, sy + y, sxy + x * y, sxx + x * x, syy + y * y}
        end)

      mean_x = sum_x / n
      mean_y = sum_y / n

      # Slope and intercept
      denom = sum_xx - n * mean_x * mean_x
      slope = if abs(denom) > @epsilon do
        (sum_xy - n * mean_x * mean_y) / denom
      else
        0.0
      end

      intercept = mean_y - slope * mean_x

      # R-squared
      ss_tot = sum_yy - n * mean_y * mean_y
      ss_res = Enum.reduce(points, 0.0, fn {x, y}, acc ->
        predicted = slope * x + intercept
        acc + (y - predicted) * (y - predicted)
      end)

      r_squared = if abs(ss_tot) > @epsilon do
        max(0.0, min(1.0, 1.0 - ss_res / ss_tot))
      else
        0.0
      end

      {slope, intercept, r_squared}
    end
  end

  @spec compute_bounding_box(embedded()) :: {[float()], [float()]}
  defp compute_bounding_box(embedded) do
    # Filter out any nil points and ensure all points are valid lists
    valid_embedded = Enum.filter(embedded, fn point ->
      is_list(point) and point != [] and Enum.all?(point, &is_number/1)
    end)

    if Enum.empty?(valid_embedded) do
      {[0.0], [1.0]}
    else
      first_point = hd(valid_embedded)
      _dim = length(first_point)

      # Use first point as initial bounds
      initial = {first_point, first_point}

      Enum.reduce(tl(valid_embedded), initial, fn point, {mins, maxs} ->
        new_mins = Enum.zip(mins, point)
          |> Enum.map(fn {m, p} -> min(m, p) end)
        new_maxs = Enum.zip(maxs, point)
          |> Enum.map(fn {m, p} -> max(m, p) end)
        {new_mins, new_maxs}
      end)
    end
  end

  @spec count_occupied_boxes(embedded(), float(), [float()]) :: non_neg_integer()
  defp count_occupied_boxes(embedded, epsilon, mins) do
    embedded
    |> Enum.map(fn point -> point_to_box_index(point, epsilon, mins) end)
    |> Enum.uniq()
    |> length()
  end

  @spec compute_box_occupation(embedded(), float(), [float()]) :: map()
  defp compute_box_occupation(embedded, epsilon, mins) do
    embedded
    |> Enum.map(fn point -> point_to_box_index(point, epsilon, mins) end)
    |> Enum.frequencies()
  end

  @spec point_to_box_index(point(), float(), [float()]) :: [integer()]
  defp point_to_box_index(point, epsilon, mins) do
    Enum.zip(point, mins)
    |> Enum.map(fn {p, min_v} -> floor((p - min_v) / epsilon) end)
  end

  @spec get_distance_function(atom()) :: function()
  defp get_distance_function(:euclidean), do: &euclidean_distance/2
  defp get_distance_function(:chebyshev), do: &chebyshev_distance/2
  defp get_distance_function(_), do: &euclidean_distance/2

  @spec euclidean_distance(point(), point()) :: float()
  defp euclidean_distance(p1, p2) when is_list(p1) and is_list(p2) do
    if Enum.empty?(p1) or Enum.empty?(p2) do
      0.0
    else
      Enum.zip(p1, p2)
      |> Enum.map(fn {a, b} ->
        a_val = if is_number(a), do: a, else: 0.0
        b_val = if is_number(b), do: b, else: 0.0
        (a_val - b_val) * (a_val - b_val)
      end)
      |> Enum.sum()
      |> :math.sqrt()
    end
  end

  defp euclidean_distance(_, _), do: 0.0

  @spec chebyshev_distance(point(), point()) :: float()
  defp chebyshev_distance(p1, p2) when is_list(p1) and is_list(p2) do
    if Enum.empty?(p1) or Enum.empty?(p2) do
      0.0
    else
      Enum.zip(p1, p2)
      |> Enum.map(fn {a, b} ->
        a_val = if is_number(a), do: a, else: 0.0
        b_val = if is_number(b), do: b, else: 0.0
        abs(a_val - b_val)
      end)
      |> Enum.max(fn -> 0.0 end)
    end
  end

  defp chebyshev_distance(_, _), do: 0.0
end
