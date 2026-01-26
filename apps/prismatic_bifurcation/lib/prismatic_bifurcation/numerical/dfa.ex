defmodule PrismaticBifurcation.Numerical.DFA do
  @moduledoc """
  Detrended Fluctuation Analysis (DFA) for long-range correlation detection.

  Provides comprehensive DFA algorithm implementation for analyzing scaling behavior
  and long-range power-law correlations in time series data.

  ## Mathematical Background

  ### Detrended Fluctuation Analysis Theory

  DFA is a method for determining the statistical self-affinity of a signal. It was
  developed by Peng et al. (1994) to analyze long-range correlations in non-stationary
  time series, particularly DNA sequences and heart rate variability.

  ### Algorithm Steps

  1. **Integration**: Compute the cumulative sum of deviations from the mean:
     `Y(k) = sum_{i=1}^{k} (x_i - x_mean)`

  2. **Segmentation**: Divide the integrated series into non-overlapping windows
     of size `n`

  3. **Local Detrending**: Fit a polynomial (typically linear) to each window and
     subtract it to remove local trends

  4. **Fluctuation Calculation**: Compute the RMS (root-mean-square) of the detrended
     series within each window:
     `F(n) = sqrt(1/N * sum_{k=1}^{N} (Y(k) - Y_n(k))^2)`

  5. **Scaling Analysis**: Repeat for different window sizes and analyze the
     power-law relationship: `F(n) ~ n^alpha`

  ### DFA Exponent Interpretation

  The DFA exponent `alpha` characterizes the type of correlations:

  | alpha Value | Interpretation |
  |-------------|----------------|
  | alpha = 0.5 | White noise (uncorrelated random signal) |
  | alpha < 0.5 | Anti-persistent (anti-correlated) |
  | 0.5 < alpha < 1.0 | Long-range persistent correlations |
  | alpha = 1.0 | 1/f noise (pink noise) |
  | alpha = 1.5 | Brownian motion (integrated white noise) |
  | alpha > 1.5 | Non-stationary, unbounded correlations |

  ### Relationship to Hurst Exponent

  For stationary signals with `0.5 < alpha < 1.0`:
  `H = alpha` (Hurst exponent)

  For non-stationary signals with `alpha > 1.0`:
  `H = alpha - 1`

  ## Applications in Bifurcation Analysis

  - **Critical Slowing Down**: Approaching bifurcation points often shows
    increased autocorrelation (alpha approaching 1)
  - **Regime Detection**: Different dynamical regimes exhibit distinct scaling
  - **Chaos vs. Noise**: Distinguishing deterministic chaos from stochastic noise
  - **Heart Rate Variability**: Healthy vs. pathological cardiac dynamics

  ## Examples

      iex> alias PrismaticBifurcation.Numerical.DFA
      iex> # White noise should have alpha approximately 0.5
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> white_noise = for _ <- 1..1024, do: :rand.normal()
      iex> {:ok, alpha} = DFA.dfa_exponent(white_noise, min_window: 10, max_window: 100)
      iex> alpha > 0.3 and alpha < 0.7
      true

      iex> alias PrismaticBifurcation.Numerical.DFA
      iex> # Brownian motion (cumulative sum of white noise) should have alpha approximately 1.5
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> white = for _ <- 1..1024, do: :rand.normal()
      iex> brownian = Enum.scan(white, 0.0, &(&1 + &2))
      iex> {:ok, alpha} = DFA.dfa_exponent(brownian, min_window: 10, max_window: 100)
      iex> alpha > 1.2 and alpha < 1.8
      true

  ## References

  - Peng, C.K., et al. (1994). "Mosaic organization of DNA nucleotides."
    Physical Review E, 49(2), 1685.
  - Kantelhardt, J.W. (2011). "Fractal and Multifractal Time Series."
    Encyclopedia of Complexity and Systems Science.

  """

  alias PrismaticBifurcation.Numerical.Matrix
  alias PrismaticBifurcation.Numerical.Statistics

  @type signal :: [float()]
  @type result :: {:ok, float()} | {:error, atom()}
  @type window_result :: {:ok, [float()]} | {:error, atom()}

  @epsilon 1.0e-10
  @default_min_window 4
  @default_max_window_ratio 0.25
  @default_num_windows 20
  @default_polynomial_order 1

  # ============================================================================
  # Main DFA Functions
  # ============================================================================

  @doc """
  Calculate the DFA exponent (alpha) for a time series.

  The DFA exponent characterizes long-range correlations in the signal:
  - alpha = 0.5: uncorrelated (white noise)
  - alpha < 0.5: anti-persistent (anti-correlated)
  - alpha > 0.5: persistent (positively correlated)
  - alpha = 1.0: 1/f noise
  - alpha = 1.5: Brownian motion

  ## Parameters

  - `data` - Time series data (list of floats)
  - `opts` - Options:
    - `:min_window` - Minimum window size (default: 4)
    - `:max_window` - Maximum window size (default: 25% of data length)
    - `:num_windows` - Number of window sizes to analyze (default: 20)
    - `:polynomial_order` - Order of detrending polynomial (default: 1, linear)

  ## Returns

  `{:ok, alpha}` where alpha is the DFA exponent, or `{:error, reason}`

  ## Examples

      iex> # White noise should have alpha approximately 0.5
      iex> :rand.seed(:exsss, {42, 42, 42})
      iex> data = for _ <- 1..512, do: :rand.normal()
      iex> {:ok, alpha} = PrismaticBifurcation.Numerical.DFA.dfa_exponent(data)
      iex> alpha > 0.3 and alpha < 0.7
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.DFA.dfa_exponent([1.0, 2.0, 3.0])
      {:error, :insufficient_data}

      iex> # Empty data
      iex> PrismaticBifurcation.Numerical.DFA.dfa_exponent([])
      {:error, :insufficient_data}

      iex> # Constant data
      iex> PrismaticBifurcation.Numerical.DFA.dfa_exponent(List.duplicate(5.0, 100))
      {:error, :zero_variance}

  """
  @spec dfa_exponent(signal(), keyword()) :: result()
  def dfa_exponent(data, opts \\ []) when is_list(data) do
    n = length(data)
    min_window = Keyword.get(opts, :min_window, @default_min_window)
    max_window = Keyword.get(opts, :max_window, max(min_window + 1, trunc(n * @default_max_window_ratio)))
    num_windows = Keyword.get(opts, :num_windows, @default_num_windows)
    poly_order = Keyword.get(opts, :polynomial_order, @default_polynomial_order)

    cond do
      n < 16 ->
        {:error, :insufficient_data}

      min_window < 4 ->
        {:error, :invalid_window_size}

      max_window <= min_window ->
        {:error, :invalid_window_range}

      max_window > n ->
        {:error, :window_exceeds_length}

      true ->
        # Check for zero variance
        variance = Statistics.variance(data)
        if variance < @epsilon do
          {:error, :zero_variance}
        else
          # Generate logarithmically spaced window sizes
          window_sizes = generate_window_sizes(min_window, max_window, num_windows)

          # Compute fluctuation function for each window size
          fluctuations = compute_fluctuations_internal(data, window_sizes, poly_order)

          # Filter out zero or invalid fluctuations
          valid_pairs = window_sizes
            |> Enum.zip(fluctuations)
            |> Enum.filter(fn {_n, f} -> f > @epsilon end)

          if length(valid_pairs) < 3 do
            {:error, :insufficient_valid_windows}
          else
            # Extract log-log pairs for linear regression
            log_pairs = Enum.map(valid_pairs, fn {window_n, f_n} ->
              {:math.log(window_n), :math.log(f_n)}
            end)

            # Compute scaling exponent via linear regression
            scaling_exponent(log_pairs)
          end
        end
    end
  end

  @doc """
  Compute the fluctuation function F(n) for multiple window sizes.

  The fluctuation function measures the average RMS deviation from the local
  trend across all windows of a given size.

  ## Parameters

  - `data` - Time series data
  - `window_sizes` - List of window sizes to analyze
  - `poly_order` - Order of detrending polynomial (1 = linear, 2 = quadratic)

  ## Returns

  `{:ok, [f_n]}` list of fluctuation values for each window size, or `{:error, reason}`

  ## Examples

      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..256, do: :rand.normal()
      iex> {:ok, fluctuations} = PrismaticBifurcation.Numerical.DFA.fluctuation_function(data, [16, 32, 64], 1)
      iex> length(fluctuations) == 3
      true

      iex> # Fluctuations should increase with window size for white noise
      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..256, do: :rand.normal()
      iex> {:ok, [f16, f32, f64]} = PrismaticBifurcation.Numerical.DFA.fluctuation_function(data, [16, 32, 64], 1)
      iex> f16 < f32 and f32 < f64
      true

      iex> PrismaticBifurcation.Numerical.DFA.fluctuation_function([], [16], 1)
      {:error, :insufficient_data}

  """
  @spec fluctuation_function(signal(), [pos_integer()], non_neg_integer()) :: window_result()
  def fluctuation_function(data, window_sizes, poly_order) when is_list(data) and is_list(window_sizes) do
    n = length(data)

    cond do
      n < 4 ->
        {:error, :insufficient_data}

      Enum.empty?(window_sizes) ->
        {:error, :no_window_sizes}

      poly_order < 0 ->
        {:error, :invalid_polynomial_order}

      true ->
        # Step 1: Integrate the signal (cumulative sum of deviations from mean)
        mean = Statistics.mean(data)
        integrated = data
          |> Enum.map(fn x -> x - mean end)
          |> Enum.scan(0.0, &(&1 + &2))

        # Step 2: Compute fluctuation for each window size
        fluctuations = Enum.map(window_sizes, fn window_size ->
          compute_single_fluctuation(integrated, window_size, poly_order)
        end)

        {:ok, fluctuations}
    end
  end

  @doc """
  Detrend a single window by fitting and subtracting a polynomial.

  Fits a polynomial of specified order to the window data and returns
  the residuals (original - fitted values).

  ## Parameters

  - `window` - Data segment to detrend
  - `opts` - Options:
    - `:order` - Polynomial order (default: 1 for linear detrending)

  ## Returns

  `{:ok, residuals}` or `{:error, reason}`

  ## Examples

      iex> # Linear trend should be completely removed
      iex> window = [1.0, 2.0, 3.0, 4.0, 5.0]
      iex> {:ok, residuals} = PrismaticBifurcation.Numerical.DFA.detrend_window(window)
      iex> Enum.all?(residuals, fn r -> abs(r) < 0.001 end)
      true

      iex> # Quadratic detrending removes quadratic trend
      iex> window = for i <- 1..10, do: i * i * 1.0
      iex> {:ok, residuals} = PrismaticBifurcation.Numerical.DFA.detrend_window(window, order: 2)
      iex> Enum.all?(residuals, fn r -> abs(r) < 0.001 end)
      true

      iex> # Empty window
      iex> PrismaticBifurcation.Numerical.DFA.detrend_window([])
      {:error, :insufficient_data}

      iex> # Single point
      iex> PrismaticBifurcation.Numerical.DFA.detrend_window([5.0])
      {:error, :insufficient_data}

  """
  @spec detrend_window(signal(), keyword()) :: {:ok, signal()} | {:error, atom()}
  def detrend_window(window, opts \\ []) when is_list(window) do
    n = length(window)
    order = Keyword.get(opts, :order, @default_polynomial_order)

    cond do
      n < 2 ->
        {:error, :insufficient_data}

      n <= order ->
        {:error, :window_too_small_for_order}

      true ->
        # Fit polynomial using least squares
        case polynomial_fit(window, order) do
          {:ok, coefficients} ->
            # Compute fitted values and residuals
            fitted = for i <- 0..(n - 1) do
              evaluate_polynomial(coefficients, i)
            end

            residuals = window
              |> Enum.zip(fitted)
              |> Enum.map(fn {y, y_fit} -> y - y_fit end)

            {:ok, residuals}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  @doc """
  Calculate the scaling exponent from log-log fluctuation data.

  Performs linear regression on log(n) vs log(F(n)) pairs to determine
  the scaling exponent alpha in the power law relationship F(n) ~ n^alpha.

  ## Parameters

  - `log_pairs` - List of `{log(n), log(F(n))}` tuples

  ## Returns

  `{:ok, alpha}` where alpha is the scaling exponent (slope), or `{:error, reason}`

  ## Examples

      iex> # Perfect power law: F(n) = n^0.5
      iex> pairs = for n <- [10, 20, 40, 80], do: {:math.log(n), :math.log(:math.sqrt(n))}
      iex> {:ok, alpha} = PrismaticBifurcation.Numerical.DFA.scaling_exponent(pairs)
      iex> abs(alpha - 0.5) < 0.001
      true

      iex> # Perfect power law: F(n) = n^1.5
      iex> pairs = for n <- [10, 20, 40, 80], do: {:math.log(n), :math.log(:math.pow(n, 1.5))}
      iex> {:ok, alpha} = PrismaticBifurcation.Numerical.DFA.scaling_exponent(pairs)
      iex> abs(alpha - 1.5) < 0.001
      true

      iex> # Insufficient data points
      iex> PrismaticBifurcation.Numerical.DFA.scaling_exponent([{1.0, 2.0}])
      {:error, :insufficient_data}

      iex> # Empty data
      iex> PrismaticBifurcation.Numerical.DFA.scaling_exponent([])
      {:error, :insufficient_data}

  """
  @spec scaling_exponent([{float(), float()}]) :: result()
  def scaling_exponent(log_pairs) when is_list(log_pairs) do
    n = length(log_pairs)

    cond do
      n < 2 ->
        {:error, :insufficient_data}

      true ->
        # Extract x (log n) and y (log F(n)) values
        {x_vals, y_vals} = Enum.unzip(log_pairs)

        # Perform linear regression: y = alpha * x + beta
        # alpha = (n * sum(xy) - sum(x) * sum(y)) / (n * sum(x^2) - sum(x)^2)
        sum_x = Enum.sum(x_vals)
        sum_y = Enum.sum(y_vals)
        sum_xy = x_vals |> Enum.zip(y_vals) |> Enum.map(fn {x, y} -> x * y end) |> Enum.sum()
        sum_x2 = x_vals |> Enum.map(fn x -> x * x end) |> Enum.sum()

        denominator = n * sum_x2 - sum_x * sum_x

        if abs(denominator) < @epsilon do
          {:error, :singular_matrix}
        else
          alpha = (n * sum_xy - sum_x * sum_y) / denominator
          {:ok, alpha}
        end
    end
  end

  # ============================================================================
  # Extended DFA Analysis Functions
  # ============================================================================

  @doc """
  Perform full DFA analysis returning detailed results.

  Returns the DFA exponent along with intermediate data for visualization
  and further analysis.

  ## Parameters

  - `data` - Time series data
  - `opts` - Same options as `dfa_exponent/2`

  ## Returns

  `{:ok, %{alpha: float, window_sizes: [int], fluctuations: [float], r_squared: float}}`
  or `{:error, reason}`

  ## Examples

      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..256, do: :rand.normal()
      iex> {:ok, result} = PrismaticBifurcation.Numerical.DFA.dfa_full(data, min_window: 8, max_window: 64)
      iex> Map.has_key?(result, :alpha) and Map.has_key?(result, :r_squared)
      true

      iex> :rand.seed(:exsss, {1, 2, 3})
      iex> data = for _ <- 1..256, do: :rand.normal()
      iex> {:ok, result} = PrismaticBifurcation.Numerical.DFA.dfa_full(data, min_window: 8, max_window: 64)
      iex> result.r_squared > 0.8  # Good fit
      true

  """
  @spec dfa_full(signal(), keyword()) :: {:ok, map()} | {:error, atom()}
  def dfa_full(data, opts \\ []) when is_list(data) do
    n = length(data)
    min_window = Keyword.get(opts, :min_window, @default_min_window)
    max_window = Keyword.get(opts, :max_window, max(min_window + 1, trunc(n * @default_max_window_ratio)))
    num_windows = Keyword.get(opts, :num_windows, @default_num_windows)
    poly_order = Keyword.get(opts, :polynomial_order, @default_polynomial_order)

    cond do
      n < 16 ->
        {:error, :insufficient_data}

      min_window < 4 ->
        {:error, :invalid_window_size}

      max_window <= min_window ->
        {:error, :invalid_window_range}

      true ->
        variance = Statistics.variance(data)
        if variance < @epsilon do
          {:error, :zero_variance}
        else
          window_sizes = generate_window_sizes(min_window, max_window, num_windows)
          fluctuations = compute_fluctuations_internal(data, window_sizes, poly_order)

          valid_pairs = window_sizes
            |> Enum.zip(fluctuations)
            |> Enum.filter(fn {_n, f} -> f > @epsilon end)

          if length(valid_pairs) < 3 do
            {:error, :insufficient_valid_windows}
          else
            {valid_windows, valid_flucts} = Enum.unzip(valid_pairs)

            log_pairs = Enum.map(valid_pairs, fn {window_n, f_n} ->
              {:math.log(window_n), :math.log(f_n)}
            end)

            case scaling_exponent(log_pairs) do
              {:ok, alpha} ->
                # Compute R-squared for goodness of fit
                r_squared = compute_r_squared(log_pairs, alpha)

                {:ok, %{
                  alpha: alpha,
                  window_sizes: valid_windows,
                  fluctuations: valid_flucts,
                  log_window_sizes: Enum.map(valid_windows, &:math.log/1),
                  log_fluctuations: Enum.map(valid_flucts, &:math.log/1),
                  r_squared: r_squared,
                  num_windows: length(valid_pairs)
                }}

              {:error, reason} ->
                {:error, reason}
            end
          end
        end
    end
  end

  @doc """
  Classify the signal type based on DFA exponent.

  ## Parameters

  - `alpha` - DFA exponent

  ## Returns

  Atom indicating signal classification

  ## Examples

      iex> PrismaticBifurcation.Numerical.DFA.classify_signal(0.5)
      :white_noise

      iex> PrismaticBifurcation.Numerical.DFA.classify_signal(0.3)
      :anti_persistent

      iex> PrismaticBifurcation.Numerical.DFA.classify_signal(0.75)
      :long_range_correlated

      iex> PrismaticBifurcation.Numerical.DFA.classify_signal(1.0)
      :pink_noise

      iex> PrismaticBifurcation.Numerical.DFA.classify_signal(1.5)
      :brownian_motion

      iex> PrismaticBifurcation.Numerical.DFA.classify_signal(1.8)
      :non_stationary

  """
  @spec classify_signal(float()) :: atom()
  def classify_signal(alpha) when is_float(alpha) or is_integer(alpha) do
    cond do
      alpha < 0.4 -> :anti_persistent
      alpha >= 0.4 and alpha < 0.6 -> :white_noise
      alpha >= 0.6 and alpha < 0.9 -> :long_range_correlated
      alpha >= 0.9 and alpha < 1.1 -> :pink_noise
      alpha >= 1.1 and alpha < 1.6 -> :brownian_motion
      alpha >= 1.6 -> :non_stationary
    end
  end

  @doc """
  Convert DFA exponent to Hurst exponent.

  For stationary signals (0.5 < alpha < 1.0): H = alpha
  For non-stationary signals (alpha > 1.0): H = alpha - 1

  ## Parameters

  - `alpha` - DFA exponent

  ## Returns

  `{:ok, hurst_exponent}` or `{:error, reason}`

  ## Examples

      iex> {:ok, h} = PrismaticBifurcation.Numerical.DFA.alpha_to_hurst(0.7)
      iex> abs(h - 0.7) < 0.001
      true

      iex> {:ok, h} = PrismaticBifurcation.Numerical.DFA.alpha_to_hurst(1.5)
      iex> abs(h - 0.5) < 0.001
      true

      iex> PrismaticBifurcation.Numerical.DFA.alpha_to_hurst(0.3)
      {:error, :invalid_for_hurst_conversion}

  """
  @spec alpha_to_hurst(float()) :: result()
  def alpha_to_hurst(alpha) when is_float(alpha) or is_integer(alpha) do
    cond do
      alpha < 0.5 ->
        {:error, :invalid_for_hurst_conversion}

      alpha >= 0.5 and alpha <= 1.0 ->
        {:ok, alpha * 1.0}

      alpha > 1.0 ->
        {:ok, alpha - 1.0}
    end
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  @spec generate_window_sizes(pos_integer(), pos_integer(), pos_integer()) :: [pos_integer()]
  defp generate_window_sizes(min_window, max_window, num_windows) do
    # Generate logarithmically spaced window sizes
    log_min = :math.log(min_window)
    log_max = :math.log(max_window)
    step = (log_max - log_min) / max(num_windows - 1, 1)

    0..(num_windows - 1)
    |> Enum.map(fn i -> trunc(:math.exp(log_min + i * step)) end)
    |> Enum.uniq()
    |> Enum.filter(fn w -> w >= min_window and w <= max_window end)
  end

  # Internal version that returns bare list (for use in dfa_exponent/dfa_full)
  @spec compute_fluctuations_internal(signal(), [pos_integer()], non_neg_integer()) :: [float()]
  defp compute_fluctuations_internal(data, window_sizes, poly_order) do
    # Integrate the signal
    mean = Statistics.mean(data)
    integrated = data
      |> Enum.map(fn x -> x - mean end)
      |> Enum.scan(0.0, &(&1 + &2))

    Enum.map(window_sizes, fn window_size ->
      compute_single_fluctuation(integrated, window_size, poly_order)
    end)
  end

  @spec compute_single_fluctuation(signal(), pos_integer(), non_neg_integer()) :: float()
  defp compute_single_fluctuation(integrated, window_size, poly_order) do
    n = length(integrated)
    num_windows = div(n, window_size)

    if num_windows == 0 do
      0.0
    else
      # Process windows and compute RMS of detrended residuals
      total_variance = 0..(num_windows - 1)
        |> Enum.reduce(0.0, fn k, acc ->
          start_idx = k * window_size
          window = Enum.slice(integrated, start_idx, window_size)

          case detrend_window(window, order: poly_order) do
            {:ok, residuals} ->
              # Sum of squared residuals
              variance = residuals
                |> Enum.map(fn r -> r * r end)
                |> Enum.sum()
              acc + variance

            {:error, _} ->
              acc
          end
        end)

      # RMS fluctuation
      total_points = num_windows * window_size
      if total_points > 0 do
        :math.sqrt(total_variance / total_points)
      else
        0.0
      end
    end
  end

  @spec polynomial_fit(signal(), non_neg_integer()) :: {:ok, [float()]} | {:error, atom()}
  defp polynomial_fit(data, order) do
    n = length(data)

    if n <= order do
      {:error, :insufficient_data}
    else
      # Build Vandermonde matrix for least squares fit
      # y = c_0 + c_1*x + c_2*x^2 + ... + c_order*x^order
      x_matrix = for i <- 0..(n - 1) do
        for j <- 0..order do
          :math.pow(i, j)
        end
      end

      y_vector = data

      # Solve normal equations: (X^T * X) * c = X^T * y
      x_t = Matrix.transpose(x_matrix)

      case Matrix.multiply(x_t, x_matrix) do
        {:ok, xtx} ->
          case Matrix.multiply_vector(x_t, y_vector) do
            {:ok, xty} ->
              # Solve the linear system
              solve_linear_system(xtx, xty)

            {:error, reason} ->
              {:error, reason}
          end

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @spec solve_linear_system([[float()]], [float()]) :: {:ok, [float()]} | {:error, atom()}
  defp solve_linear_system(matrix, vector) do
    # Use Gaussian elimination with partial pivoting
    n = length(vector)

    # Augmented matrix [A|b]
    augmented = matrix
      |> Enum.zip(vector)
      |> Enum.map(fn {row, b} -> row ++ [b] end)

    # Forward elimination
    case forward_elimination(augmented, n) do
      {:ok, upper} ->
        # Back substitution
        back_substitution(upper, n)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec forward_elimination([[float()]], pos_integer()) :: {:ok, [[float()]]} | {:error, atom()}
  defp forward_elimination(augmented, n) do
    result = Enum.reduce_while(0..(n - 2), augmented, fn k, matrix ->
      # Find pivot
      pivot_row = k..(n - 1)
        |> Enum.max_by(fn i -> abs(Enum.at(Enum.at(matrix, i), k)) end)

      pivot_val = Enum.at(Enum.at(matrix, pivot_row), k)

      if abs(pivot_val) < @epsilon do
        {:halt, {:error, :singular_matrix}}
      else
        # Swap rows
        matrix = swap_rows(matrix, k, pivot_row)

        # Eliminate below pivot
        new_matrix = Enum.with_index(matrix)
          |> Enum.map(fn {row, i} ->
            if i > k do
              factor = Enum.at(row, k) / pivot_val
              pivot_row_vals = Enum.at(matrix, k)
              Enum.zip(row, pivot_row_vals)
              |> Enum.map(fn {a, b} -> a - factor * b end)
            else
              row
            end
          end)

        {:cont, new_matrix}
      end
    end)

    case result do
      {:error, reason} -> {:error, reason}
      matrix -> {:ok, matrix}
    end
  end

  @spec back_substitution([[float()]], pos_integer()) :: {:ok, [float()]} | {:error, atom()}
  defp back_substitution(upper, n) do
    # Start from last row and work backwards
    solution = List.duplicate(0.0, n)

    # Use explicit step for descending range
    result = Enum.reduce_while((n - 1)..0//-1, solution, fn i, sol ->
      row = Enum.at(upper, i)
      diag = Enum.at(row, i)

      if abs(diag) < @epsilon do
        {:halt, {:error, :singular_matrix}}
      else
        # sum of known terms (only if there are terms to sum)
        sum = if i + 1 <= n - 1 do
          (i + 1)..(n - 1)
          |> Enum.reduce(0.0, fn j, acc ->
            acc + Enum.at(row, j) * Enum.at(sol, j)
          end)
        else
          0.0
        end

        b = Enum.at(row, n)  # Right-hand side
        x_i = (b - sum) / diag

        new_sol = List.replace_at(sol, i, x_i)
        {:cont, new_sol}
      end
    end)

    case result do
      {:error, reason} -> {:error, reason}
      solution -> {:ok, solution}
    end
  end

  @spec swap_rows([[float()]], non_neg_integer(), non_neg_integer()) :: [[float()]]
  defp swap_rows(matrix, i, j) when i == j, do: matrix
  defp swap_rows(matrix, i, j) do
    row_i = Enum.at(matrix, i)
    row_j = Enum.at(matrix, j)

    matrix
    |> List.replace_at(i, row_j)
    |> List.replace_at(j, row_i)
  end

  @spec evaluate_polynomial([float()], float()) :: float()
  defp evaluate_polynomial(coefficients, x) do
    # Horner's method for polynomial evaluation
    coefficients
    |> Enum.reverse()
    |> Enum.reduce(0.0, fn c, acc -> acc * x + c end)
  end

  @spec compute_r_squared([{float(), float()}], float()) :: float()
  defp compute_r_squared(log_pairs, alpha) do
    {x_vals, y_vals} = Enum.unzip(log_pairs)
    n = length(log_pairs)

    # Compute beta (intercept)
    mean_x = Enum.sum(x_vals) / n
    mean_y = Enum.sum(y_vals) / n
    beta = mean_y - alpha * mean_x

    # Compute predicted values
    y_pred = Enum.map(x_vals, fn x -> alpha * x + beta end)

    # Total sum of squares
    ss_tot = y_vals
      |> Enum.map(fn y -> (y - mean_y) * (y - mean_y) end)
      |> Enum.sum()

    # Residual sum of squares
    ss_res = y_vals
      |> Enum.zip(y_pred)
      |> Enum.map(fn {y, yp} -> (y - yp) * (y - yp) end)
      |> Enum.sum()

    if ss_tot < @epsilon do
      1.0  # Perfect fit if no variation
    else
      1.0 - ss_res / ss_tot
    end
  end
end
