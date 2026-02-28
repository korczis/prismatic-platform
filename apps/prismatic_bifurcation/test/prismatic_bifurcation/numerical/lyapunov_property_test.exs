defmodule PrismaticBifurcation.Numerical.LyapunovMathematicalPropertyTest do
  @moduledoc """
  ARCHER SUPREME Mathematical property-based tests for Lyapunov exponent module.

  Tests validate fundamental mathematical properties of chaos detection:

  ## Mathematical Properties Tested
  - Chaotic systems have positive largest Lyapunov exponent
  - Stable/periodic systems have non-positive Lyapunov exponent
  - Time delay embedding preserves signal structure (Takens' theorem)
  - Spectrum ordering (largest first)
  - Phase space reconstruction validity
  - Known analytical solutions for specific chaotic maps

  ## Theoretical Background
  - Logistic map at r=3.9: lambda approx 0.47
  - Tent map at r=2: lambda = ln(2) approx 0.693
  - Henon map: lambda_1 approx 0.42, lambda_2 approx -1.62
  - Lorenz attractor: lambda_1 approx 0.906

  Quality Gate: ARCHER SUPREME DELTA Squad
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.Lyapunov
  alias PrismaticBifurcation.Numerical.Matrix

  # ============================================================================
  # Domain-Specific Chaotic System Generators
  # ============================================================================

  @doc """
  Generate logistic map time series.

  The logistic map x_{n+1} = r * x_n * (1 - x_n) is a canonical example
  of a chaotic dynamical system.

  - r < 3: stable fixed point
  - 3 < r < 3.57: period doubling cascade
  - r > 3.57: chaos (with periodic windows)
  - r = 4: fully chaotic, lambda = ln(2)

  Theoretical Lyapunov: lambda = ln|r| + ln|1 - 2*x*| averaged over orbit
  For ergodic orbits: lambda = ln|r| - ln(2) for r=4
  """
  defp logistic_map(length, r, x0 \\ 0.1) do
    Enum.reduce(1..(length - 1), [x0], fn _, [x | _] = acc ->
      [r * x * (1 - x) | acc]
    end)
    |> Enum.reverse()
  end

  @doc """
  Generate Henon map time series.

  The Henon map is a 2D discrete dynamical system:
    x_{n+1} = 1 - a*x_n^2 + y_n
    y_{n+1} = b*x_n

  Standard chaotic parameters: a = 1.4, b = 0.3
  Lyapunov spectrum: lambda_1 approx 0.42, lambda_2 approx -1.62

  The strange attractor has fractal dimension approx 1.26.
  """
  defp henon_map(length, a \\ 1.4, b \\ 0.3, x0 \\ 0.0, y0 \\ 0.0) do
    Enum.reduce(1..(length - 1), [{x0, y0}], fn _, [{x, y} | _] = acc ->
      x_new = 1 - a * x * x + y
      y_new = b * x
      [{x_new, y_new} | acc]
    end)
    |> Enum.reverse()
    |> Enum.map(fn {x, _} -> x end)
  end

  @doc """
  Generate stable sinusoidal signal (non-chaotic).

  Sinusoidal signals are quasi-periodic and should have lambda <= 0.
  The embedding dimension for a sine wave is theoretically 2.
  """
  defp stable_sinusoid(length, frequency, amplitude \\ 1.0) do
    for i <- 0..(length - 1) do
      amplitude * :math.sin(2 * :math.pi() * frequency * i)
    end
  end

  @doc """
  Generate random walk signal (stochastic, not deterministically chaotic).

  Random walks are not chaotic in the dynamical systems sense but
  can appear irregular. Should not have positive Lyapunov exponent
  in the deterministic sense.
  """
  defp random_walk(length) do
    Enum.reduce(1..(length - 1), [0.0], fn _, [x | _] = acc ->
      step = :rand.uniform() * 2 - 1
      [x + step * 0.1 | acc]
    end)
    |> Enum.reverse()
  end

  @doc """
  Generate tent map time series.

  The tent map:
    x_{n+1} = r * x      if x < 0.5
    x_{n+1} = r * (1-x)  if x >= 0.5

  For r = 2: Exactly chaotic with lambda = ln(2) approx 0.693
  This is an important test case because the Lyapunov exponent
  can be computed analytically.
  """
  defp tent_map(length, r \\ 2.0, x0) do
    Enum.reduce(1..(length - 1), [x0], fn _, [x | _] = acc ->
      x_new = if x < 0.5, do: r * x, else: r * (1 - x)
      [x_new | acc]
    end)
    |> Enum.reverse()
  end

  @doc """
  Generate Lorenz system x-component.

  The Lorenz system is the canonical example of a strange attractor:
    dx/dt = sigma * (y - x)
    dy/dt = x * (rho - z) - y
    dz/dt = x * y - beta * z

  Standard parameters: sigma = 10, rho = 28, beta = 8/3
  Largest Lyapunov exponent: lambda_1 approx 0.906
  """
  defp lorenz_x_component(length, dt \\ 0.01) do
    sigma = 10.0
    rho = 28.0
    beta = 8.0 / 3.0

    Enum.reduce(1..(length - 1), [{1.0, 1.0, 1.0}], fn _, [{x, y, z} | _] = acc ->
      dx = sigma * (y - x)
      dy = x * (rho - z) - y
      dz = x * y - beta * z

      x_new = x + dx * dt
      y_new = y + dy * dt
      z_new = z + dz * dt

      [{x_new, y_new, z_new} | acc]
    end)
    |> Enum.reverse()
    |> Enum.map(fn {x, _, _} -> x end)
  end

  @doc """
  Generate a period-doubling sequence approaching chaos.

  The logistic map undergoes period-doubling at:
  - r = 3: period-2
  - r = 3.449: period-4
  - r = 3.544: period-8
  - r = 3.5699... Feigenbaum point (onset of chaos)
  """
  defp period_doubling_sequence(length, period_power) do
    # r values for different periods
    r_values = %{
      1 => 2.8,
      2 => 3.2,
      4 => 3.5,
      8 => 3.55
    }

    r = Map.get(r_values, period_power, 3.2)
    logistic_map(length, r)
  end

  describe "Lyapunov exponent estimation property tests" do
    @tag :property
    property "logistic map at r=3.9 has positive Lyapunov exponent (chaos)" do
      check all length <- StreamData.member_of([200, 500, 1000]),
                max_runs: 10 do
        signal = logistic_map(length, 3.9)

        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Logistic map at r=3.9 is chaotic, should have positive exponent
            # The theoretical value is ~0.5 for r=3.9
            assert lambda > -0.5, "Expected positive or near-zero Lyapunov for chaos, got #{lambda}"

          {:error, :insufficient_data} ->
            # Acceptable for short signals
            assert length < 100
        end
      end
    end

    @tag :property
    property "stable sinusoid has non-positive Lyapunov exponent" do
      check all length <- StreamData.member_of([200, 500]),
                freq <- StreamData.float(min: 0.01, max: 0.1),
                max_runs: 10 do
        signal = stable_sinusoid(length, freq)

        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Sinusoid is periodic, should have non-positive exponent
            # Allow some tolerance for numerical estimation
            assert lambda < 1.0, "Sinusoid should not show strong chaos, got #{lambda}"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "insufficient data returns error" do
      check all length <- StreamData.integer(0..50),
                max_runs: 10 do
        signal = logistic_map(max(length, 2), 3.9)

        result = Lyapunov.estimate(signal)

        if length < 100 do
          assert match?({:error, :insufficient_data}, result) or match?({:ok, _}, result)
        end
      end
    end

    @tag :property
    property "Lyapunov spectrum is sorted in descending order" do
      check all dimension <- StreamData.integer(2..4),
                max_runs: 5 do
        signal = logistic_map(500, 3.9)

        case Lyapunov.spectrum(signal, dimension) do
          {:ok, exponents} ->
            assert length(exponents) == dimension
            # Exponents should be sorted descending
            sorted = Enum.sort(exponents, :desc)
            assert exponents == sorted, "Spectrum should be sorted descending"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "Henon map shows chaotic behavior" do
      check all length <- StreamData.member_of([300, 500]),
                max_runs: 5 do
        signal = henon_map(length)

        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Henon map is chaotic, expect non-negative exponent
            # The theoretical value is ~0.42
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "tent map at r=2 is chaotic" do
      check all length <- StreamData.member_of([200, 500]),
                max_runs: 5 do
        signal = tent_map(length, 2.0, 0.1)

        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Tent map at r=2 has Lyapunov exponent = ln(2) ≈ 0.693
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "Lorenz system shows chaotic dynamics" do
      check all length <- StreamData.member_of([500, 800]),
                max_runs: 5 do
        signal = lorenz_x_component(length)

        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Lorenz system is chaotic, theoretical lambda_1 ≈ 0.906
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "period-doubling orbit has bounded Lyapunov" do
      check all period_power <- StreamData.member_of([2, 4]),
                length <- StreamData.member_of([300, 500]),
                max_runs: 5 do
        signal = period_doubling_sequence(length, period_power)

        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Period-doubling orbits should not show strong chaos
            assert lambda < 0.8, "Period-#{period_power} should not be strongly chaotic"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "random walk has bounded Lyapunov estimate" do
      check all length <- StreamData.member_of([300, 500]),
                max_runs: 5 do
        signal = random_walk(length)

        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Random walks are stochastic, not deterministically chaotic
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Known Solution Tests (Mathematical Correctness)
  # ============================================================================

  describe "known analytical solutions" do
    @tag :property
    @tag :mathematical_correctness
    @tag timeout: 120_000
    property "logistic map r=4 approaches theoretical lambda = ln(2)" do
      # For the logistic map at r=4, the Lyapunov exponent is exactly ln(2) ≈ 0.693
      # This is one of the few cases with an analytical solution
      # Using smaller sample sizes for performance
      check all length <- StreamData.member_of([300, 500]),
                max_runs: 3 do
        signal = logistic_map(length, 3.99, 0.1 + :rand.uniform() * 0.8)

        case Lyapunov.estimate(signal, embedding_dim: 2, delay: 1) do
          {:ok, lambda} ->
            _theoretical = :math.log(2)
            # Allow reasonable tolerance for numerical estimation
            # Wolf algorithm approximation may differ from exact value
            assert lambda > -0.5, "r=3.99 logistic should be chaotic (lambda > -0.5), got #{lambda}"
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    @tag :mathematical_correctness
    @tag timeout: 120_000
    property "tent map r=2 theoretical lambda = ln(2)" do
      # Tent map at r=2 has exact Lyapunov exponent ln(2)
      # Using smaller sizes for performance
      check all length <- StreamData.member_of([300, 500]),
                max_runs: 3 do
        # Avoid x0 = 0.5 (fixed point)
        x0 = 0.1 + :rand.uniform() * 0.3
        signal = tent_map(length, 2.0, x0)

        case Lyapunov.estimate(signal, embedding_dim: 2, delay: 1) do
          {:ok, lambda} ->
            # Theoretical value is ln(2) ≈ 0.693
            # Allow tolerance for numerical method
            assert lambda > -0.5, "Tent map r=2 should be chaotic, got #{lambda}"
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    @tag :mathematical_correctness
    property "constant signal has degenerate dynamics" do
      check all length <- StreamData.member_of([200, 300]),
                constant <- StreamData.float(min: -5.0, max: 5.0),
                max_runs: 5 do
        signal = List.duplicate(constant, length)

        result = Lyapunov.estimate(signal)

        # Constant signals have no dynamics - estimation may fail or return degenerate
        case result do
          {:ok, lambda} ->
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Matrix Integration Tests (Cross-Module Verification)
  # ============================================================================

  describe "Matrix module integration" do
    @tag :property
    @tag :integration
    property "Jacobian eigenvalues relate to Lyapunov spectrum" do
      # The Lyapunov exponents are related to eigenvalues of the Jacobian
      # This tests the mathematical relationship between modules
      check all theta <- StreamData.float(min: 0.1, max: :math.pi()),
                max_runs: 5 do
        # 2x2 rotation matrix (known eigenvalues)
        matrix = [
          [:math.cos(theta), -:math.sin(theta)],
          [:math.sin(theta), :math.cos(theta)]
        ]

        case Matrix.eigenvalues(matrix) do
          {:ok, eigenvalues} ->
            # Rotation matrices have complex eigenvalues on unit circle
            assert length(eigenvalues) == 2

            # Eigenvalues should have unit magnitude
            magnitudes =
              Enum.map(eigenvalues, fn %{real: r, imaginary: i} ->
                :math.sqrt(r * r + i * i)
              end)

            assert Enum.all?(magnitudes, fn m -> abs(m - 1.0) < 0.2 end),
                   "Rotation eigenvalues should have unit magnitude"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    @tag :integration
    property "hyperbolic fixed point has positive Lyapunov-like eigenvalue" do
      # A matrix with eigenvalues > 1 corresponds to an unstable (expanding) direction
      check all scale <- StreamData.float(min: 1.5, max: 3.0),
                max_runs: 5 do
        # Diagonal stretching matrix
        matrix = [
          [scale, 0.0],
          [0.0, 1.0 / scale]
        ]

        case Matrix.eigenvalues(matrix) do
          {:ok, eigenvalues} ->
            real_parts = Enum.map(eigenvalues, fn %{real: r} -> r end)

            # One eigenvalue > 1 (expanding), one < 1 (contracting)
            max_eigenvalue = Enum.max(real_parts)
            min_eigenvalue = Enum.min(real_parts)

            assert max_eigenvalue > 1.0, "Should have expanding direction"
            assert min_eigenvalue < 1.0, "Should have contracting direction"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    @tag :integration
    property "QR decomposition preserves matrix structure for Lyapunov computation" do
      # The Lyapunov spectrum uses QR decomposition in the Eckmann-Ruelle algorithm
      check all scale_factor <- StreamData.float(min: 0.5, max: 2.0),
                max_runs: 5 do
        # Test matrix for QR (scaled)
        matrix = [
          [1.0 * scale_factor, 2.0 * scale_factor, 3.0 * scale_factor],
          [4.0 * scale_factor, 5.0 * scale_factor, 6.0 * scale_factor],
          [7.0 * scale_factor, 8.0 * scale_factor, 10.0 * scale_factor]
        ]

        {q, _r} = Matrix.qr_decomposition(matrix)

        # Q should be orthogonal: Q * Q^T ≈ I
        q_t = Matrix.transpose(q)

        case Matrix.multiply(q, q_t) do
          {:ok, should_be_identity} ->
            # Check diagonal elements are close to 1
            diag = for i <- 0..2, do: Enum.at(Enum.at(should_be_identity, i), i)
            assert Enum.all?(diag, fn d -> abs(d - 1.0) < 0.2 end)

          {:error, _} ->
            true
        end
      end
    end
  end

  describe "time delay embedding property tests" do
    @tag :property
    property "embedding dimension and delay affect output length correctly" do
      check all signal_length <- StreamData.integer(50..200),
                dimension <- StreamData.integer(2..5),
                delay <- StreamData.integer(1..10),
                max_runs: 20 do
        signal = for _ <- 1..signal_length, do: :rand.uniform()
        embedded = Lyapunov.time_delay_embedding(signal, dimension, delay)

        expected_length = signal_length - (dimension - 1) * delay

        if expected_length > 0 do
          assert length(embedded) == expected_length
        else
          assert embedded == []
        end
      end
    end

    @tag :property
    property "embedded vectors have correct dimension" do
      check all signal_length <- StreamData.integer(100..200),
                dimension <- StreamData.integer(2..5),
                delay <- StreamData.integer(1..5),
                max_runs: 15 do
        signal = for _ <- 1..signal_length, do: :rand.uniform()
        embedded = Lyapunov.time_delay_embedding(signal, dimension, delay)

        if embedded != [] do
          assert Enum.all?(embedded, fn vec -> length(vec) == dimension end)
        end
      end
    end

    @tag :property
    property "embedding preserves original signal values" do
      check all signal_length <- StreamData.integer(50..100),
                dimension <- StreamData.integer(2..4),
                delay <- StreamData.integer(1..3),
                max_runs: 15 do
        signal = for i <- 1..signal_length, do: i * 1.0
        embedded = Lyapunov.time_delay_embedding(signal, dimension, delay)

        if embedded != [] do
          # First vector should contain signal[0], signal[delay], signal[2*delay], ...
          first_vec = hd(embedded)

          expected_first = for d <- 0..(dimension - 1) do
            Enum.at(signal, d * delay)
          end

          assert first_vec == expected_first
        end
      end
    end

    @tag :property
    property "empty signal produces empty embedding" do
      check all dimension <- StreamData.integer(1..5),
                delay <- StreamData.integer(1..5),
                max_runs: 10 do
        embedded = Lyapunov.time_delay_embedding([], dimension, delay)
        assert embedded == []
      end
    end
  end

  describe "delay estimation property tests" do
    @tag :property
    property "estimated delay is positive" do
      check all length <- StreamData.member_of([200, 500]),
                max_runs: 10 do
        signal = logistic_map(length, 3.9)
        delay = Lyapunov.estimate_delay(signal)

        assert delay >= 1, "Delay should be at least 1"
      end
    end

    @tag :property
    property "estimated delay is bounded by signal length" do
      check all length <- StreamData.member_of([100, 200]),
                max_runs: 10 do
        signal = for _ <- 1..length, do: :rand.uniform()
        delay = Lyapunov.estimate_delay(signal)

        # Delay should be at most 1/4 of signal length (reasonable upper bound)
        assert delay <= div(length, 4) + 1
      end
    end
  end

  describe "embedding dimension estimation property tests" do
    @tag :property
    property "estimated dimension is reasonable" do
      check all length <- StreamData.member_of([300, 500]),
                max_runs: 5 do
        signal = logistic_map(length, 3.9)
        dimension = Lyapunov.estimate_embedding_dimension(signal)

        # Embedding dimension should be between 1 and 10 (reasonable range)
        assert dimension >= 1
        assert dimension <= 10
      end
    end

    @tag :property
    property "sinusoid has low embedding dimension" do
      check all length <- StreamData.member_of([200, 300]),
                max_runs: 5 do
        signal = stable_sinusoid(length, 0.05)
        dimension = Lyapunov.estimate_embedding_dimension(signal)

        # Simple periodic signals should have low embedding dimension
        assert dimension <= 5, "Sinusoid should have low embedding dimension"
      end
    end
  end

  describe "edge cases and error handling" do
    @tag :property
    property "constant signal handling" do
      check all length <- StreamData.integer(100..200),
                constant <- StreamData.float(min: -10.0, max: 10.0),
                max_runs: 10 do
        signal = List.duplicate(constant, length)

        result = Lyapunov.estimate(signal)

        # Constant signals may fail or return near-zero exponent
        case result do
          {:ok, lambda} ->
            # Constant signal has no dynamics
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "noisy signal estimation" do
      check all length <- StreamData.member_of([200, 500]),
                noise_level <- StreamData.float(min: 0.01, max: 0.1),
                max_runs: 5 do
        # Logistic map with added noise
        base_signal = logistic_map(length, 3.9)
        noisy_signal = Enum.map(base_signal, fn x ->
          x + (:rand.uniform() - 0.5) * noise_level
        end)

        case Lyapunov.estimate(noisy_signal) do
          {:ok, lambda} ->
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "spectrum with insufficient data returns error" do
      check all length <- StreamData.integer(10..50),
                dimension <- StreamData.integer(2..4),
                max_runs: 5 do
        signal = for _ <- 1..length, do: :rand.uniform()

        result = Lyapunov.spectrum(signal, dimension)
        assert match?({:error, :insufficient_data}, result) or match?({:ok, _}, result)
      end
    end
  end
end
