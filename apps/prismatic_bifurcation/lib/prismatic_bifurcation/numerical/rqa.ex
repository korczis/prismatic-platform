defmodule PrismaticBifurcation.Numerical.RQA do
  @moduledoc """
  Recurrence Quantification Analysis (RQA) for dynamical systems analysis.

  Provides comprehensive recurrence plot construction and quantification measures
  essential for detecting chaos-order transitions, regime changes, and synchronization
  in nonlinear dynamical systems.

  ## Mathematical Background

  ### Recurrence Plots

  A recurrence plot (RP) is a two-dimensional binary representation showing when
  a dynamical system revisits states it has previously occupied. For a trajectory
  x(i) in phase space, the recurrence matrix R is defined as:

      R(i,j) = Theta(epsilon - ||x(i) - x(j)||)

  where:
  - Theta is the Heaviside step function
  - epsilon is the threshold (tolerance) distance
  - ||.|| is a norm (typically Euclidean or maximum/Chebyshev)

  R(i,j) = 1 indicates that the system at time j is within epsilon of its state
  at time i, constituting a "recurrence."

  ### Phase Space Reconstruction (Takens' Embedding)

  For scalar time series, phase space is reconstructed using time-delay embedding:

      x(i) = [s(i), s(i+tau), s(i+2*tau), ..., s(i+(m-1)*tau)]

  where:
  - s(i) is the original scalar time series
  - m is the embedding dimension
  - tau is the time delay

  ### RQA Measures

  RQA extracts several measures from the recurrence matrix structure:

  | Measure | Formula | Interpretation |
  |---------|---------|----------------|
  | **RR** (Recurrence Rate) | sum(R)/N^2 | Probability of recurrence |
  | **DET** (Determinism) | sum(l*P(l))/sum(R) for l>=l_min | Predictability |
  | **LAM** (Laminarity) | sum(v*P(v))/sum(R) for v>=v_min | Laminar states |
  | **ENTR** (Entropy) | -sum(p(l)*ln(p(l))) | Complexity of diagonal structures |
  | **L_avg** (Average Diagonal) | sum(l*P(l))/sum(P(l)) | Average predictability time |
  | **L_max** (Longest Diagonal) | max(l) | Maximum predictability time |
  | **TT** (Trapping Time) | sum(v*P(v))/sum(P(v)) | Average laminar duration |
  | **V_max** (Longest Vertical) | max(v) | Maximum laminar duration |

  where:
  - P(l) = histogram of diagonal line lengths
  - P(v) = histogram of vertical line lengths
  - l_min, v_min = minimum line lengths to consider

  ### Diagonal Lines (Determinism)

  Diagonal lines in the recurrence plot represent periods when the system
  evolves similarly. Long diagonal lines indicate:
  - High determinism (DET close to 1)
  - Predictable dynamics
  - Periodic or quasi-periodic motion

  Short or no diagonal lines indicate:
  - Low determinism
  - Stochastic or chaotic dynamics
  - Sensitive dependence on initial conditions

  ### Vertical Lines (Laminarity)

  Vertical lines represent periods when the system remains in a similar state
  (laminar phases). High laminarity indicates:
  - Intermittent dynamics
  - Presence of laminar phases
  - Possible proximity to bifurcation points

  ## Applications in Bifurcation Analysis

  | Application | RQA Measure | Signature |
  |-------------|-------------|-----------|
  | Chaos detection | DET, L_max | Low DET, short L_max |
  | Periodicity | RR, DET | High values, specific patterns |
  | Regime change | ENTR, LAM | Sudden changes at transition |
  | Crisis detection | RR, LAM | Sharp drops/increases |
  | Synchronization | Cross-RQA | Diagonal structures |

  ## Signal Types and Expected RQA Values

  | Signal Type | RR | DET | LAM | ENTR |
  |-------------|-----|------|------|-------|
  | Periodic | High | ~1.0 | Variable | Low |
  | Quasi-periodic | Moderate | High | Moderate | Moderate |
  | Chaotic | Low-Moderate | Low-Moderate | Variable | High |
  | Random noise | Low | ~0 | ~0 | Undefined |
  | Drift/trend | Low | Low | High | Low |

  ## Implementation Details

  - Uses time-delay embedding for phase space reconstruction
  - Supports Euclidean and maximum (Chebyshev) norms
  - Efficient diagonal/vertical line extraction using connected components
  - Configurable minimum line lengths for DET and LAM computation

  ## References

  - Eckmann, J.P., Kamphorst, S.O., Ruelle, D. (1987).
    "Recurrence Plots of Dynamical Systems"
  - Marwan, N., et al. (2007). "Recurrence plots for the analysis of complex systems"
  - Webber, C.L., Zbilut, J.P. (2005). "Recurrence quantification analysis
    of nonlinear dynamical systems"

  ## Examples

      iex> alias PrismaticBifurcation.Numerical.RQA
      iex> # Periodic signal has high determinism
      iex> periodic = for i <- 1..200, do: :math.sin(2 * :math.pi * i / 20)
      iex> {:ok, result} = RQA.analyze(periodic, 0.2, embedding_dim: 2, delay: 1)
      iex> result.determinism > 0.5
      true

      iex> alias PrismaticBifurcation.Numerical.RQA
      iex> # Simple recurrence matrix computation
      iex> signal = [0.0, 1.0, 0.0, 1.0, 0.0]
      iex> {:ok, matrix} = RQA.recurrence_matrix(signal, 0.5)
      iex> is_list(matrix)
      true

  """

  # Dependencies: Matrix and Statistics modules available for future extensions

  @type signal :: [float()]
  @type matrix :: [[0 | 1]]
  @type result :: {:ok, float()} | {:error, atom()}
  @type result_int :: {:ok, integer()} | {:error, atom()}
  @type result_matrix :: {:ok, matrix()} | {:error, atom()}
  @type result_map :: {:ok, map()} | {:error, atom()}

  @epsilon 1.0e-10
  @default_min_line_length 2
  @default_embedding_dim 1
  @default_delay 1

  # ============================================================================
  # Recurrence Matrix Construction
  # ============================================================================

  @doc """
  Construct a recurrence matrix from a time series.

  The recurrence matrix R(i,j) = 1 if the distance between embedded vectors
  x(i) and x(j) is less than the threshold epsilon, otherwise R(i,j) = 0.

  ## Parameters

  - `signal` - Time series data (list of floats)
  - `threshold` - Distance threshold (epsilon) for recurrence detection

  ## Options

  - `:embedding_dim` - Embedding dimension m (default: 1, no embedding)
  - `:delay` - Time delay tau for embedding (default: 1)
  - `:norm` - Distance norm: `:euclidean` or `:maximum` (default: :maximum)

  ## Returns

  `{:ok, recurrence_matrix}` where the matrix is N x N binary matrix,
  or `{:error, reason}` on failure.

  ## Mathematical Details

  For embedding dimension m and delay tau:
  1. Reconstruct phase space: x(i) = [s(i), s(i+tau), ..., s(i+(m-1)*tau)]
  2. Compute distance matrix: D(i,j) = ||x(i) - x(j)||
  3. Apply threshold: R(i,j) = 1 if D(i,j) < epsilon, else 0

  ## Examples

      iex> # Simple signal without embedding
      iex> {:ok, matrix} = PrismaticBifurcation.Numerical.RQA.recurrence_matrix([0.0, 1.0, 0.0, 1.0], 0.5)
      iex> length(matrix) == 4
      true

      iex> # Diagonal is always 1 (self-recurrence)
      iex> {:ok, matrix} = PrismaticBifurcation.Numerical.RQA.recurrence_matrix([1.0, 2.0, 3.0], 0.1)
      iex> Enum.at(Enum.at(matrix, 0), 0) == 1
      true

      iex> # Empty signal
      iex> PrismaticBifurcation.Numerical.RQA.recurrence_matrix([], 0.5)
      {:error, :insufficient_data}

      iex> # Invalid threshold
      iex> PrismaticBifurcation.Numerical.RQA.recurrence_matrix([1.0, 2.0], -0.1)
      {:error, :invalid_threshold}

      iex> # With embedding
      iex> signal = for i <- 1..50, do: :math.sin(i / 5.0)
      iex> {:ok, matrix} = PrismaticBifurcation.Numerical.RQA.recurrence_matrix(signal, 0.3, embedding_dim: 2, delay: 1)
      iex> length(matrix) < length(signal)  # Reduced by embedding
      true

  """
  @spec recurrence_matrix(signal(), float(), keyword()) :: result_matrix()
  def recurrence_matrix(signal, threshold, opts \\ [])
      when is_list(signal) and is_float(threshold) do
    n = length(signal)
    embedding_dim = Keyword.get(opts, :embedding_dim, @default_embedding_dim)
    delay = Keyword.get(opts, :delay, @default_delay)
    norm = Keyword.get(opts, :norm, :maximum)

    min_required = embedding_dim + (embedding_dim - 1) * delay

    cond do
      n < 2 ->
        {:error, :insufficient_data}

      n < min_required ->
        {:error, :insufficient_data_for_embedding}

      threshold <= 0 ->
        {:error, :invalid_threshold}

      embedding_dim < 1 ->
        {:error, :invalid_embedding_dimension}

      delay < 1 ->
        {:error, :invalid_delay}

      true ->
        # Phase space reconstruction
        embedded = embed_signal(signal, embedding_dim, delay, n)
        n_embedded = length(embedded)

        # Distance function
        dist_fn = get_distance_function(norm)

        # Construct recurrence matrix
        matrix = for i <- 0..(n_embedded - 1) do
          vec_i = Enum.at(embedded, i)
          for j <- 0..(n_embedded - 1) do
            vec_j = Enum.at(embedded, j)
            distance = dist_fn.(vec_i, vec_j)
            if distance < threshold, do: 1, else: 0
          end
        end

        {:ok, matrix}
    end
  end

  # ============================================================================
  # Basic RQA Measures
  # ============================================================================

  @doc """
  Compute the Recurrence Rate (RR) from a recurrence matrix.

  RR measures the density of recurrence points in the recurrence plot,
  representing the probability that a state recurs within the threshold.

  Formula: RR = (1/N^2) * sum(R(i,j))

  ## Parameters

  - `matrix` - Binary recurrence matrix (N x N)

  ## Returns

  `{:ok, recurrence_rate}` where 0 <= RR <= 1, or `{:error, reason}`.

  ## Interpretation

  - RR = 1.0: Perfect recurrence (constant signal)
  - RR close to 1: Highly recurrent system
  - RR close to 0: System rarely revisits states

  ## Examples

      iex> # Identity matrix has RR = 1/N (only diagonal)
      iex> identity = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
      iex> {:ok, rr} = PrismaticBifurcation.Numerical.RQA.recurrence_rate(identity)
      iex> abs(rr - 1/3) < 0.01
      true

      iex> # All ones matrix has RR = 1
      iex> all_ones = [[1, 1], [1, 1]]
      iex> {:ok, rr} = PrismaticBifurcation.Numerical.RQA.recurrence_rate(all_ones)
      iex> rr == 1.0
      true

      iex> # Empty matrix
      iex> PrismaticBifurcation.Numerical.RQA.recurrence_rate([])
      {:error, :empty_matrix}

  """
  @spec recurrence_rate(matrix()) :: result()
  def recurrence_rate(matrix) when is_list(matrix) do
    case validate_matrix(matrix) do
      {:ok, n} when n > 0 ->
        total_points = n * n
        recurrence_count = sum_matrix(matrix)
        rr = recurrence_count / total_points
        {:ok, rr}

      {:ok, 0} ->
        {:error, :empty_matrix}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute the Determinism (DET) from a recurrence matrix.

  DET measures the percentage of recurrence points forming diagonal lines
  of at least a minimum length, indicating deterministic dynamics.

  Formula: DET = sum(l * P(l)) / sum(R) for l >= l_min

  where P(l) is the frequency of diagonal lines of length l.

  ## Parameters

  - `matrix` - Binary recurrence matrix (N x N)
  - `min_length` - Minimum diagonal line length to consider (default: 2)

  ## Returns

  `{:ok, determinism}` where 0 <= DET <= 1, or `{:error, reason}`.

  ## Interpretation

  - DET close to 1: Highly deterministic system (periodic/quasi-periodic)
  - DET close to 0: Stochastic system (random noise)
  - Intermediate: Chaotic dynamics

  ## Examples

      iex> # Diagonal matrix has no off-diagonal lines
      iex> diag = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
      iex> {:ok, det} = PrismaticBifurcation.Numerical.RQA.determinism(diag, 2)
      iex> det == 0.0
      true

      iex> # Matrix with clear diagonal lines
      iex> with_lines = [[1, 0, 1, 0], [0, 1, 0, 1], [1, 0, 1, 0], [0, 1, 0, 1]]
      iex> {:ok, det} = PrismaticBifurcation.Numerical.RQA.determinism(with_lines, 2)
      iex> det >= 0.0 and det <= 1.0
      true

      iex> # Empty matrix
      iex> PrismaticBifurcation.Numerical.RQA.determinism([], 2)
      {:error, :empty_matrix}

  """
  @spec determinism(matrix(), pos_integer()) :: result()
  def determinism(matrix, min_length \\ @default_min_line_length)
      when is_list(matrix) and is_integer(min_length) and min_length >= 1 do
    case validate_matrix(matrix) do
      {:ok, n} when n > 0 ->
        total_recurrence = sum_matrix(matrix)

        if total_recurrence == 0 do
          {:ok, 0.0}
        else
          # Extract diagonal line lengths (excluding main diagonal)
          diagonal_lengths = extract_diagonal_lines(matrix, n, min_length)

          # Sum of points in diagonal lines of length >= min_length
          diagonal_points = diagonal_lengths
            |> Enum.filter(&(&1 >= min_length))
            |> Enum.sum()

          det = diagonal_points / total_recurrence
          {:ok, min(det, 1.0)}
        end

      {:ok, 0} ->
        {:error, :empty_matrix}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute the Laminarity (LAM) from a recurrence matrix.

  LAM measures the percentage of recurrence points forming vertical lines
  of at least a minimum length, indicating laminar (slow-varying) states.

  Formula: LAM = sum(v * P(v)) / sum(R) for v >= v_min

  where P(v) is the frequency of vertical lines of length v.

  ## Parameters

  - `matrix` - Binary recurrence matrix (N x N)
  - `min_length` - Minimum vertical line length to consider (default: 2)

  ## Returns

  `{:ok, laminarity}` where 0 <= LAM <= 1, or `{:error, reason}`.

  ## Interpretation

  - High LAM: Presence of laminar phases (system stays in similar states)
  - Low LAM: No laminar phases
  - Transitions in LAM can indicate bifurcations or regime changes

  ## Examples

      iex> # Vertical lines present
      iex> with_vertical = [[1, 1, 0], [1, 1, 0], [1, 1, 0]]
      iex> {:ok, lam} = PrismaticBifurcation.Numerical.RQA.laminarity(with_vertical, 2)
      iex> lam > 0.0
      true

      iex> # No vertical lines (scattered points)
      iex> scattered = [[1, 0, 1], [0, 1, 0], [1, 0, 1]]
      iex> {:ok, lam} = PrismaticBifurcation.Numerical.RQA.laminarity(scattered, 2)
      iex> lam == 0.0
      true

      iex> # Empty matrix
      iex> PrismaticBifurcation.Numerical.RQA.laminarity([], 2)
      {:error, :empty_matrix}

  """
  @spec laminarity(matrix(), pos_integer()) :: result()
  def laminarity(matrix, min_length \\ @default_min_line_length)
      when is_list(matrix) and is_integer(min_length) and min_length >= 1 do
    case validate_matrix(matrix) do
      {:ok, n} when n > 0 ->
        total_recurrence = sum_matrix(matrix)

        if total_recurrence == 0 do
          {:ok, 0.0}
        else
          # Extract vertical line lengths
          vertical_lengths = extract_vertical_lines(matrix, n, min_length)

          # Sum of points in vertical lines of length >= min_length
          vertical_points = vertical_lengths
            |> Enum.filter(&(&1 >= min_length))
            |> Enum.sum()

          lam = vertical_points / total_recurrence
          {:ok, min(lam, 1.0)}
        end

      {:ok, 0} ->
        {:error, :empty_matrix}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute the diagonal line entropy (ENTR) from a recurrence matrix.

  ENTR measures the Shannon entropy of the diagonal line length distribution,
  reflecting the complexity of the deterministic structure.

  Formula: ENTR = -sum(p(l) * ln(p(l)))

  where p(l) = P(l) / sum(P(l)) is the probability of a diagonal line of length l.

  ## Parameters

  - `matrix` - Binary recurrence matrix (N x N)

  ## Options

  - `:min_length` - Minimum line length to include (default: 2)
  - `:normalize` - Normalize by log of number of unique lengths (default: false)

  ## Returns

  `{:ok, entropy}` (non-negative), or `{:error, reason}`.

  ## Interpretation

  - High ENTR: Complex diagonal structure (wide distribution of line lengths)
  - Low ENTR: Simple structure (uniform line lengths)
  - ENTR = 0: Single line length dominates

  ## Examples

      iex> # Matrix with varied diagonal lines
      iex> signal = for i <- 1..100, do: :math.sin(i / 10.0)
      iex> {:ok, matrix} = PrismaticBifurcation.Numerical.RQA.recurrence_matrix(signal, 0.3)
      iex> {:ok, entr} = PrismaticBifurcation.Numerical.RQA.entropy(matrix)
      iex> entr >= 0.0
      true

      iex> # Empty matrix
      iex> PrismaticBifurcation.Numerical.RQA.entropy([])
      {:error, :empty_matrix}

  """
  @spec entropy(matrix(), keyword()) :: result()
  def entropy(matrix, opts \\ []) when is_list(matrix) do
    min_length = Keyword.get(opts, :min_length, @default_min_line_length)
    normalize = Keyword.get(opts, :normalize, false)

    case validate_matrix(matrix) do
      {:ok, n} when n > 0 ->
        # Extract diagonal line lengths
        diagonal_lengths = extract_diagonal_lines(matrix, n, min_length)
          |> Enum.filter(&(&1 >= min_length))

        if Enum.empty?(diagonal_lengths) do
          {:ok, 0.0}
        else
          # Compute line length histogram
          histogram = Enum.frequencies(diagonal_lengths)
          total_lines = Enum.sum(Map.values(histogram))

          # Shannon entropy
          entropy_val = histogram
            |> Map.values()
            |> Enum.map(fn count ->
              p = count / total_lines
              if p > @epsilon, do: -p * :math.log(p), else: 0.0
            end)
            |> Enum.sum()

          result = if normalize and map_size(histogram) > 1 do
            max_entropy = :math.log(map_size(histogram))
            entropy_val / max(max_entropy, @epsilon)
          else
            entropy_val
          end

          {:ok, result}
        end

      {:ok, 0} ->
        {:error, :empty_matrix}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Extended RQA Measures
  # ============================================================================

  @doc """
  Compute the average diagonal line length (L_avg).

  L_avg represents the average time the system behaves similarly to a previous
  state, indicating the average prediction horizon.

  Formula: L_avg = sum(l * P(l)) / sum(P(l)) for l >= l_min

  ## Parameters

  - `matrix` - Binary recurrence matrix (N x N)
  - `min_length` - Minimum line length to consider (default: 2)

  ## Returns

  `{:ok, average_length}` or `{:error, reason}`.

  ## Interpretation

  - High L_avg: Long predictability time (periodic/quasi-periodic)
  - Low L_avg: Short predictability time (chaotic/random)
  - Related to Lyapunov exponents for chaotic systems

  ## Examples

      iex> # Periodic signal has long diagonal lines
      iex> periodic = for i <- 1..100, do: :math.sin(2 * :math.pi * i / 10)
      iex> {:ok, matrix} = PrismaticBifurcation.Numerical.RQA.recurrence_matrix(periodic, 0.3)
      iex> {:ok, l_avg} = PrismaticBifurcation.Numerical.RQA.average_diagonal_length(matrix, 2)
      iex> l_avg >= 2.0
      true

      iex> # Empty matrix
      iex> PrismaticBifurcation.Numerical.RQA.average_diagonal_length([], 2)
      {:error, :empty_matrix}

  """
  @spec average_diagonal_length(matrix(), pos_integer()) :: result()
  def average_diagonal_length(matrix, min_length \\ @default_min_line_length)
      when is_list(matrix) and is_integer(min_length) and min_length >= 1 do
    case validate_matrix(matrix) do
      {:ok, n} when n > 0 ->
        diagonal_lengths = extract_diagonal_lines(matrix, n, min_length)
          |> Enum.filter(&(&1 >= min_length))

        if Enum.empty?(diagonal_lengths) do
          {:ok, 0.0}
        else
          total_points = Enum.sum(diagonal_lengths)
          num_lines = length(diagonal_lengths)
          {:ok, total_points / num_lines}
        end

      {:ok, 0} ->
        {:error, :empty_matrix}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute the longest diagonal line length (L_max).

  L_max represents the maximum time the system behaves predictably,
  related to the inverse of the largest positive Lyapunov exponent.

  ## Parameters

  - `matrix` - Binary recurrence matrix (N x N)

  ## Returns

  `{:ok, max_length}` (integer), or `{:error, reason}`.

  ## Interpretation

  - Large L_max: Long predictability (stable dynamics)
  - Small L_max: Short predictability (sensitive dependence on initial conditions)
  - For chaotic systems: L_max ~ 1/lambda_max (largest Lyapunov exponent)

  ## Examples

      iex> # Periodic signal
      iex> periodic = for i <- 1..100, do: :math.sin(2 * :math.pi * i / 10)
      iex> {:ok, matrix} = PrismaticBifurcation.Numerical.RQA.recurrence_matrix(periodic, 0.3)
      iex> {:ok, l_max} = PrismaticBifurcation.Numerical.RQA.longest_diagonal_length(matrix)
      iex> l_max >= 2
      true

      iex> # Identity matrix (only main diagonal)
      iex> PrismaticBifurcation.Numerical.RQA.longest_diagonal_length([[1, 0], [0, 1]])
      {:ok, 0}

      iex> # Empty matrix
      iex> PrismaticBifurcation.Numerical.RQA.longest_diagonal_length([])
      {:error, :empty_matrix}

  """
  @spec longest_diagonal_length(matrix()) :: result_int()
  def longest_diagonal_length(matrix) when is_list(matrix) do
    case validate_matrix(matrix) do
      {:ok, n} when n > 0 ->
        # Extract all diagonal line lengths (excluding main diagonal)
        diagonal_lengths = extract_diagonal_lines(matrix, n, 1)

        l_max = if Enum.empty?(diagonal_lengths) do
          0
        else
          Enum.max(diagonal_lengths)
        end

        {:ok, l_max}

      {:ok, 0} ->
        {:error, :empty_matrix}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute the Trapping Time (TT) from vertical line lengths.

  TT measures the average length of vertical lines, representing the
  average time the system is "trapped" in a similar state.

  Formula: TT = sum(v * P(v)) / sum(P(v)) for v >= v_min

  ## Parameters

  - `matrix` - Binary recurrence matrix (N x N)
  - `min_length` - Minimum vertical line length to consider (default: 2)

  ## Returns

  `{:ok, trapping_time}` or `{:error, reason}`.

  ## Interpretation

  - High TT: System frequently trapped in laminar phases
  - Low TT: System changes rapidly, no prolonged similar states
  - Useful for detecting intermittency and laminar-turbulent transitions

  ## Examples

      iex> # Signal with laminar phases
      iex> signal = List.flatten([List.duplicate(1.0, 20), List.duplicate(0.0, 20), List.duplicate(1.0, 20)])
      iex> {:ok, matrix} = PrismaticBifurcation.Numerical.RQA.recurrence_matrix(signal, 0.5)
      iex> {:ok, tt} = PrismaticBifurcation.Numerical.RQA.trapping_time(matrix, 2)
      iex> tt >= 0.0
      true

      iex> # Empty matrix
      iex> PrismaticBifurcation.Numerical.RQA.trapping_time([], 2)
      {:error, :empty_matrix}

  """
  @spec trapping_time(matrix(), pos_integer()) :: result()
  def trapping_time(matrix, min_length \\ @default_min_line_length)
      when is_list(matrix) and is_integer(min_length) and min_length >= 1 do
    case validate_matrix(matrix) do
      {:ok, n} when n > 0 ->
        vertical_lengths = extract_vertical_lines(matrix, n, min_length)
          |> Enum.filter(&(&1 >= min_length))

        if Enum.empty?(vertical_lengths) do
          {:ok, 0.0}
        else
          total_points = Enum.sum(vertical_lengths)
          num_lines = length(vertical_lengths)
          {:ok, total_points / num_lines}
        end

      {:ok, 0} ->
        {:error, :empty_matrix}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Comprehensive Analysis
  # ============================================================================

  @doc """
  Perform comprehensive RQA on a time series.

  Computes all major RQA measures from a single time series, including
  recurrence matrix construction, line structure extraction, and
  quantification measures.

  ## Parameters

  - `signal` - Time series data (list of floats)
  - `threshold` - Distance threshold for recurrence detection

  ## Options

  - `:embedding_dim` - Embedding dimension m (default: 1)
  - `:delay` - Time delay tau for embedding (default: 1)
  - `:min_line_length` - Minimum line length for DET/LAM (default: 2)
  - `:norm` - Distance norm: `:euclidean` or `:maximum` (default: :maximum)

  ## Returns

  `{:ok, result_map}` containing:
  - `:recurrence_rate` - RR value
  - `:determinism` - DET value
  - `:laminarity` - LAM value
  - `:entropy` - ENTR value
  - `:average_diagonal_length` - L_avg
  - `:longest_diagonal_length` - L_max
  - `:trapping_time` - TT
  - `:matrix_size` - Size of recurrence matrix

  Or `{:error, reason}` on failure.

  ## Examples

      iex> # Complete analysis of periodic signal
      iex> periodic = for i <- 1..100, do: :math.sin(2 * :math.pi * i / 10)
      iex> {:ok, result} = PrismaticBifurcation.Numerical.RQA.analyze(periodic, 0.3)
      iex> Map.has_key?(result, :recurrence_rate)
      true

      iex> # With embedding
      iex> signal = for i <- 1..200, do: :math.sin(i / 10.0) + 0.5 * :math.sin(i / 5.0)
      iex> {:ok, result} = PrismaticBifurcation.Numerical.RQA.analyze(signal, 0.5, embedding_dim: 3, delay: 2)
      iex> result.determinism >= 0.0 and result.determinism <= 1.0
      true

      iex> # Insufficient data
      iex> PrismaticBifurcation.Numerical.RQA.analyze([1.0], 0.5)
      {:error, :insufficient_data}

      iex> # Invalid threshold
      iex> PrismaticBifurcation.Numerical.RQA.analyze([1.0, 2.0, 3.0], 0.0)
      {:error, :invalid_threshold}

  """
  @spec analyze(signal(), float(), keyword()) :: result_map()
  def analyze(signal, threshold, opts \\ [])
      when is_list(signal) and is_float(threshold) do
    min_line_length = Keyword.get(opts, :min_line_length, @default_min_line_length)

    # First construct the recurrence matrix
    case recurrence_matrix(signal, threshold, opts) do
      {:ok, matrix} ->
        n = length(matrix)

        # Compute all measures
        with {:ok, rr} <- recurrence_rate(matrix),
             {:ok, det} <- determinism(matrix, min_line_length),
             {:ok, lam} <- laminarity(matrix, min_line_length),
             {:ok, entr} <- entropy(matrix, min_length: min_line_length),
             {:ok, l_avg} <- average_diagonal_length(matrix, min_line_length),
             {:ok, l_max} <- longest_diagonal_length(matrix),
             {:ok, tt} <- trapping_time(matrix, min_line_length) do

          result = %{
            recurrence_rate: rr,
            determinism: det,
            laminarity: lam,
            entropy: entr,
            average_diagonal_length: l_avg,
            longest_diagonal_length: l_max,
            trapping_time: tt,
            matrix_size: n,
            threshold: threshold,
            embedding_dim: Keyword.get(opts, :embedding_dim, @default_embedding_dim),
            delay: Keyword.get(opts, :delay, @default_delay)
          }

          {:ok, result}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Cross-Recurrence Analysis
  # ============================================================================

  @doc """
  Construct a cross-recurrence matrix between two time series.

  Cross-recurrence analysis compares the dynamics of two different systems
  or the same system at different parameter values.

  ## Parameters

  - `signal_x` - First time series
  - `signal_y` - Second time series
  - `threshold` - Distance threshold for recurrence detection

  ## Options

  Same as `recurrence_matrix/3`

  ## Returns

  `{:ok, cross_recurrence_matrix}` or `{:error, reason}`.

  ## Examples

      iex> # Two identical signals should have full recurrence on diagonal
      iex> signal = [1.0, 2.0, 3.0, 4.0, 5.0]
      iex> {:ok, matrix} = PrismaticBifurcation.Numerical.RQA.cross_recurrence_matrix(signal, signal, 0.1)
      iex> length(matrix) == 5
      true

      iex> # Different length signals
      iex> PrismaticBifurcation.Numerical.RQA.cross_recurrence_matrix([1.0, 2.0], [1.0], 0.5)
      {:error, :length_mismatch}

  """
  @spec cross_recurrence_matrix(signal(), signal(), float(), keyword()) :: result_matrix()
  def cross_recurrence_matrix(signal_x, signal_y, threshold, opts \\ [])
      when is_list(signal_x) and is_list(signal_y) and is_float(threshold) do
    n_x = length(signal_x)
    n_y = length(signal_y)
    embedding_dim = Keyword.get(opts, :embedding_dim, @default_embedding_dim)
    delay = Keyword.get(opts, :delay, @default_delay)
    norm = Keyword.get(opts, :norm, :maximum)

    min_required = embedding_dim + (embedding_dim - 1) * delay

    cond do
      n_x != n_y ->
        {:error, :length_mismatch}

      n_x < 2 ->
        {:error, :insufficient_data}

      n_x < min_required ->
        {:error, :insufficient_data_for_embedding}

      threshold <= 0 ->
        {:error, :invalid_threshold}

      true ->
        # Phase space reconstruction for both signals
        embedded_x = embed_signal(signal_x, embedding_dim, delay, n_x)
        embedded_y = embed_signal(signal_y, embedding_dim, delay, n_y)
        n_embedded = length(embedded_x)

        dist_fn = get_distance_function(norm)

        # Construct cross-recurrence matrix
        matrix = for i <- 0..(n_embedded - 1) do
          vec_x = Enum.at(embedded_x, i)
          for j <- 0..(n_embedded - 1) do
            vec_y = Enum.at(embedded_y, j)
            distance = dist_fn.(vec_x, vec_y)
            if distance < threshold, do: 1, else: 0
          end
        end

        {:ok, matrix}
    end
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  @spec embed_signal(signal(), pos_integer(), pos_integer(), pos_integer()) :: [[float()]]
  defp embed_signal(signal, embedding_dim, delay, n) do
    signal_list = signal
    max_start = n - 1 - (embedding_dim - 1) * delay

    for start <- 0..max_start do
      for d <- 0..(embedding_dim - 1) do
        Enum.at(signal_list, start + d * delay)
      end
    end
  end

  @spec get_distance_function(atom()) :: (([float()], [float()]) -> float())
  defp get_distance_function(:euclidean), do: &euclidean_distance/2
  defp get_distance_function(:maximum), do: &chebyshev_distance/2
  defp get_distance_function(_), do: &chebyshev_distance/2

  @spec euclidean_distance([float()], [float()]) :: float()
  defp euclidean_distance(v1, v2) do
    Enum.zip(v1, v2)
    |> Enum.map(fn {a, b} -> (a - b) * (a - b) end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  @spec chebyshev_distance([float()], [float()]) :: float()
  defp chebyshev_distance(v1, v2) do
    Enum.zip(v1, v2)
    |> Enum.map(fn {a, b} -> abs(a - b) end)
    |> Enum.max(fn -> 0.0 end)
  end

  @spec validate_matrix(matrix()) :: {:ok, non_neg_integer()} | {:error, atom()}
  defp validate_matrix([]), do: {:ok, 0}
  defp validate_matrix([first_row | _] = matrix) do
    n = length(matrix)
    m = length(first_row)

    cond do
      n != m ->
        {:error, :not_square_matrix}

      not Enum.all?(matrix, fn row -> length(row) == n end) ->
        {:error, :inconsistent_dimensions}

      true ->
        {:ok, n}
    end
  end

  @spec sum_matrix(matrix()) :: non_neg_integer()
  defp sum_matrix(matrix) do
    matrix
    |> Enum.flat_map(& &1)
    |> Enum.sum()
  end

  @spec extract_diagonal_lines(matrix(), pos_integer(), pos_integer()) :: [pos_integer()]
  defp extract_diagonal_lines(matrix, n, _min_length) do
    # Extract all diagonal lines EXCLUDING the main diagonal (i == j)
    # Diagonals are indexed by k = j - i
    # k > 0: upper diagonals, k < 0: lower diagonals

    upper_diagonals = for k <- 1..(n - 1) do
      # Diagonal starting at (0, k)
      extract_single_diagonal(matrix, 0, k, n)
    end

    lower_diagonals = for k <- 1..(n - 1) do
      # Diagonal starting at (k, 0)
      extract_single_diagonal(matrix, k, 0, n)
    end

    all_diagonals = upper_diagonals ++ lower_diagonals

    # Extract line lengths from each diagonal
    all_diagonals
    |> Enum.flat_map(&extract_line_lengths/1)
  end

  @spec extract_single_diagonal(matrix(), non_neg_integer(), non_neg_integer(), pos_integer()) :: [0 | 1]
  defp extract_single_diagonal(matrix, start_i, start_j, n) do
    # Walk along diagonal from (start_i, start_j) until out of bounds
    Stream.iterate({start_i, start_j}, fn {i, j} -> {i + 1, j + 1} end)
    |> Stream.take_while(fn {i, j} -> i < n and j < n end)
    |> Enum.map(fn {i, j} ->
      matrix |> Enum.at(i) |> Enum.at(j)
    end)
  end

  @spec extract_line_lengths([0 | 1]) :: [pos_integer()]
  defp extract_line_lengths(line) do
    # Find runs of consecutive 1s
    {lengths, current_run} = Enum.reduce(line, {[], 0}, fn val, {lengths, run} ->
      if val == 1 do
        {lengths, run + 1}
      else
        if run > 0 do
          {[run | lengths], 0}
        else
          {lengths, 0}
        end
      end
    end)

    # Don't forget the last run if it ends with 1s
    final_lengths = if current_run > 0 do
      [current_run | lengths]
    else
      lengths
    end

    Enum.reverse(final_lengths)
  end

  @spec extract_vertical_lines(matrix(), pos_integer(), pos_integer()) :: [pos_integer()]
  defp extract_vertical_lines(matrix, n, _min_length) do
    # Extract vertical lines from each column
    for j <- 0..(n - 1) do
      column = for i <- 0..(n - 1) do
        matrix |> Enum.at(i) |> Enum.at(j)
      end
      extract_line_lengths(column)
    end
    |> Enum.flat_map(& &1)
  end
end
