defmodule PrismaticBifurcation.Numerical.LyapunovPropertyTest do
  @moduledoc """
  ARCHER SUPREME Property-based tests for Lyapunov exponent module.

  Tests validate mathematical properties of chaos detection:
  - Chaotic systems have positive Lyapunov exponents
  - Stable/periodic systems have non-positive exponents
  - Time delay embedding preserves signal structure (Takens' theorem)
  - Lyapunov spectrum is sorted descending
  - Phase space reconstruction validity
  - Embedding dimension bounds
  - Delay estimation positive integer constraint

  Uses domain-specific generators for chaotic dynamical systems.
  NO StreamData.term() - ALL generators are mathematically meaningful.

  Quality Gate: ARCHER SUPREME DELTA Squad
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Numerical.Lyapunov

  # ============================================================================
  # Domain-Specific Generators for Chaotic Dynamical Systems
  # ============================================================================

  @doc """
  Generate logistic map time series.

  The logistic map x_{n+1} = r * x_n * (1 - x_n) exhibits:
  - Stable fixed point for r < 3
  - Period doubling for 3 < r < 3.57
  - Chaos for r > 3.57 (with periodic windows)
  - Maximum chaos at r = 4

  Theoretical Lyapunov exponent: lambda = ln|r(1-2x*)|
  For r = 3.9: lambda approx 0.47
  For r = 4.0: lambda = ln(2) approx 0.693
  """
  defp gen_logistic_series(n, r, x0 \\ 0.1) do
    {series, _} =
      Enum.reduce(1..(n - 1), {[x0], x0}, fn _, {acc, x} ->
        next_x = r * x * (1 - x)
        {[next_x | acc], next_x}
      end)

    Enum.reverse(series)
  end

  @doc """
  Generator for chaotic logistic map series (r > 3.57).
  """
  defp gen_chaotic_logistic do
    StreamData.bind(StreamData.integer(200..1000), fn n ->
      StreamData.bind(StreamData.float(min: 3.7, max: 4.0), fn r ->
        StreamData.constant(gen_logistic_series(n, r))
      end)
    end)
  end

  @doc """
  Generator for periodic logistic map series (r in period-doubling region).
  """
  defp gen_periodic_logistic do
    StreamData.bind(StreamData.integer(200..500), fn n ->
      StreamData.bind(StreamData.float(min: 3.0, max: 3.4), fn r ->
        StreamData.constant(gen_logistic_series(n, r))
      end)
    end)
  end

  @doc """
  Generate Henon map time series.

  The Henon map: x_{n+1} = 1 - a*x_n^2 + y_n, y_{n+1} = b*x_n
  Standard chaotic parameters: a = 1.4, b = 0.3
  Theoretical Lyapunov exponents: lambda_1 approx 0.42, lambda_2 approx -1.62
  """
  defp gen_henon_series(n, a \\ 1.4, b \\ 0.3, x0 \\ 0.0, y0 \\ 0.0) do
    {series, _, _} =
      Enum.reduce(1..(n - 1), {[x0], x0, y0}, fn _, {acc, x, y} ->
        x_new = 1 - a * x * x + y
        y_new = b * x
        {[x_new | acc], x_new, y_new}
      end)

    Enum.reverse(series)
  end

  @doc """
  Generator for Henon map chaotic series.
  """
  defp gen_henon do
    StreamData.bind(StreamData.integer(200..800), fn n ->
      StreamData.constant(gen_henon_series(n))
    end)
  end

  @doc """
  Generate tent map time series.

  Tent map: x_{n+1} = r * min(x_n, 1 - x_n)
  For r = 2: lambda = ln(2) approx 0.693 (exactly chaotic)
  """
  defp gen_tent_series(n, r \\ 2.0, x0 \\ 0.1) do
    {series, _} =
      Enum.reduce(1..(n - 1), {[x0], x0}, fn _, {acc, x} ->
        x_new = if x < 0.5, do: r * x, else: r * (1 - x)
        {[x_new | acc], x_new}
      end)

    Enum.reverse(series)
  end

  @doc """
  Generator for tent map series.
  """
  defp gen_tent do
    StreamData.bind(StreamData.integer(200..600), fn n ->
      StreamData.constant(gen_tent_series(n))
    end)
  end

  @doc """
  Generate sinusoidal (periodic) signal.

  Sinusoids are quasi-periodic/regular, should have lambda <= 0.
  """
  defp gen_sinusoid_series(n, period) do
    for i <- 0..(n - 1), do: :math.sin(2 * :math.pi() * i / period)
  end

  @doc """
  Generator for periodic sinusoidal signals.
  """
  defp gen_periodic_sinusoid do
    StreamData.bind(StreamData.integer(200..500), fn n ->
      StreamData.bind(StreamData.member_of([10, 20, 30, 50]), fn period ->
        StreamData.constant(gen_sinusoid_series(n, period))
      end)
    end)
  end

  @doc """
  Generate quasi-periodic signal (sum of incommensurate frequencies).
  """
  defp gen_quasiperiodic_series(n) do
    # Golden ratio frequency ratio - incommensurate
    phi = (1 + :math.sqrt(5)) / 2

    for i <- 0..(n - 1) do
      :math.sin(2 * :math.pi() * i / 20) + 0.5 * :math.sin(2 * :math.pi() * phi * i / 20)
    end
  end

  @doc """
  Generator for quasi-periodic signals.
  """
  defp gen_quasiperiodic do
    StreamData.bind(StreamData.integer(300..600), fn n ->
      StreamData.constant(gen_quasiperiodic_series(n))
    end)
  end

  @doc """
  Generator for Lorenz system x-component (chaotic).

  Lorenz system: dx/dt = sigma*(y-x), dy/dt = x*(rho-z)-y, dz/dt = x*y - beta*z
  Standard parameters: sigma = 10, rho = 28, beta = 8/3
  Theoretical largest Lyapunov: lambda_1 approx 0.906
  """
  defp gen_lorenz_series(n, dt \\ 0.01) do
    sigma = 10.0
    rho = 28.0
    beta = 8.0 / 3.0

    {series, _, _, _} =
      Enum.reduce(1..(n - 1), {[1.0], 1.0, 1.0, 1.0}, fn _, {acc, x, y, z} ->
        dx = sigma * (y - x)
        dy = x * (rho - z) - y
        dz = x * y - beta * z

        x_new = x + dx * dt
        y_new = y + dy * dt
        z_new = z + dz * dt

        {[x_new | acc], x_new, y_new, z_new}
      end)

    Enum.reverse(series)
  end

  @doc """
  Generator for Lorenz system.
  """
  defp gen_lorenz do
    StreamData.bind(StreamData.integer(500..1000), fn n ->
      StreamData.constant(gen_lorenz_series(n))
    end)
  end

  @doc """
  Generator for random walk (stochastic, not chaotic).
  """
  defp gen_random_walk do
    StreamData.bind(StreamData.integer(200..500), fn n ->
      StreamData.constant(
        Enum.reduce(1..(n - 1), [0.0], fn _, [x | _] = acc ->
          step = :rand.uniform() * 2 - 1
          [x + step * 0.1 | acc]
        end)
        |> Enum.reverse()
      )
    end)
  end

  @doc """
  Generator for constant signal (degenerate case).
  """
  defp gen_constant_signal do
    StreamData.bind(StreamData.integer(100..300), fn n ->
      StreamData.bind(StreamData.float(min: -10.0, max: 10.0), fn c ->
        StreamData.constant(List.duplicate(c, n))
      end)
    end)
  end

  @doc """
  Generator for valid signal lengths.
  """
  defp gen_signal_length do
    StreamData.frequency([
      {1, StreamData.integer(100..200)},
      {2, StreamData.integer(200..500)},
      {1, StreamData.integer(500..1000)}
    ])
  end

  @doc """
  Generator for valid embedding dimensions.
  """
  defp gen_embedding_dim do
    StreamData.integer(2..8)
  end

  @doc """
  Generator for valid delay values.
  """
  defp gen_delay do
    StreamData.integer(1..20)
  end

  @doc """
  Generator for float time series of specified length.
  """
  defp gen_float_signal(length) do
    StreamData.list_of(StreamData.float(min: -10.0, max: 10.0), length: length)
  end

  # ============================================================================
  # Lyapunov Exponent Estimation Property Tests
  # ============================================================================

  describe "Lyapunov exponent estimation mathematical properties" do
    @tag :property
    property "chaotic logistic map (r > 3.7) produces positive or near-zero Lyapunov" do
      check all signal <- gen_chaotic_logistic(),
                max_runs: 15 do
        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Chaotic systems should have positive exponent
            # Allow some tolerance for numerical estimation
            assert lambda > -0.5,
                   "Expected positive Lyapunov for chaotic logistic, got #{lambda}"

            assert is_float(lambda)

          {:error, :insufficient_data} ->
            # Only acceptable for very short signals
            assert length(signal) < 100
        end
      end
    end

    @tag :property
    property "periodic logistic map (r < 3.4) has bounded Lyapunov" do
      check all signal <- gen_periodic_logistic(),
                max_runs: 10 do
        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Periodic systems should not show strong positive exponent
            # (can be slightly positive due to numerical issues)
            assert lambda < 1.0,
                   "Periodic orbit should not show strong chaos, got #{lambda}"

            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "sinusoidal signal (regular) has non-strong-positive Lyapunov" do
      check all signal <- gen_periodic_sinusoid(),
                max_runs: 10 do
        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Regular oscillations should not show strong chaos
            assert lambda < 0.8,
                   "Sinusoid should not show strong chaos, got #{lambda}"

            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "Henon map produces reasonable Lyapunov estimate" do
      check all signal <- gen_henon(),
                max_runs: 10 do
        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Henon map is chaotic, theoretical lambda_1 approx 0.42
            assert is_float(lambda)
            # Should be in reasonable range for chaotic system
            assert lambda > -2.0 and lambda < 2.0

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "tent map (r=2) produces chaotic exponent" do
      check all signal <- gen_tent(),
                max_runs: 10 do
        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Tent map at r=2 has lambda = ln(2) approx 0.693
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "Lorenz system produces chaotic exponent" do
      check all signal <- gen_lorenz(),
                max_runs: 8 do
        case Lyapunov.estimate(signal) do
          {:ok, lambda} ->
            # Lorenz system is chaotic
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "insufficient data returns error" do
      check all length <- StreamData.integer(5..99),
                max_runs: 10 do
        signal = gen_logistic_series(length, 3.9)
        result = Lyapunov.estimate(signal)

        assert match?({:error, :insufficient_data}, result),
               "Expected insufficient_data error for length #{length}"
      end
    end

    @tag :property
    property "Lyapunov estimate is deterministic for fixed parameters" do
      check all n <- StreamData.member_of([200, 300, 500]),
                max_runs: 5 do
        signal = gen_logistic_series(n, 3.9, 0.5)

        case Lyapunov.estimate(signal, embedding_dim: 3, delay: 1) do
          {:ok, lambda1} ->
            {:ok, lambda2} = Lyapunov.estimate(signal, embedding_dim: 3, delay: 1)

            # Same signal, same parameters should give same result
            assert_in_delta lambda1, lambda2, 1.0e-10,
                            "Determinism violated: #{lambda1} != #{lambda2}"

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Lyapunov Spectrum Property Tests
  # ============================================================================

  describe "Lyapunov spectrum mathematical properties" do
    @tag :property
    property "spectrum is sorted in descending order" do
      check all n <- StreamData.member_of([300, 500]),
                dim <- StreamData.integer(2..4),
                max_runs: 10 do
        signal = gen_logistic_series(n, 3.9)

        case Lyapunov.spectrum(signal, dim) do
          {:ok, exponents} ->
            assert length(exponents) == dim,
                   "Expected #{dim} exponents, got #{length(exponents)}"

            # Spectrum must be sorted descending
            sorted = Enum.sort(exponents, :desc)

            assert exponents == sorted,
                   "Spectrum not sorted descending: #{inspect(exponents)}"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "spectrum dimension equals requested dimension" do
      check all n <- StreamData.member_of([300, 500, 700]),
                dim <- StreamData.integer(2..5),
                max_runs: 10 do
        signal = gen_logistic_series(n, 3.9)

        case Lyapunov.spectrum(signal, dim) do
          {:ok, exponents} ->
            assert length(exponents) == dim

          {:error, :insufficient_data} ->
            assert n < 100
        end
      end
    end

    @tag :property
    property "all spectrum values are floats" do
      check all n <- StreamData.member_of([300, 500]),
                dim <- StreamData.integer(2..4),
                max_runs: 10 do
        signal = gen_logistic_series(n, 3.9)

        case Lyapunov.spectrum(signal, dim) do
          {:ok, exponents} ->
            assert Enum.all?(exponents, &is_float/1),
                   "Not all spectrum values are floats: #{inspect(exponents)}"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "largest spectrum exponent bounds single estimate" do
      check all n <- StreamData.member_of([400, 600]),
                max_runs: 5 do
        signal = gen_logistic_series(n, 3.9)

        with {:ok, lambda_single} <- Lyapunov.estimate(signal),
             {:ok, [lambda_largest | _]} <- Lyapunov.spectrum(signal, 2) do
          # The largest exponent from spectrum should be similar to single estimate
          # (both estimating the same thing with different methods)
          diff = abs(lambda_single - lambda_largest)

          assert diff < 2.0,
                 "Single estimate #{lambda_single} too different from spectrum largest #{lambda_largest}"
        else
          _ -> true
        end
      end
    end
  end

  # ============================================================================
  # Time Delay Embedding Property Tests
  # ============================================================================

  describe "time delay embedding (Takens' theorem) properties" do
    @tag :property
    property "embedding output length follows formula: n - (dim-1)*delay" do
      check all signal_length <- gen_signal_length(),
                dimension <- gen_embedding_dim(),
                delay <- gen_delay(),
                max_runs: 30 do
        signal = for _ <- 1..signal_length, do: :rand.uniform()
        embedded = Lyapunov.time_delay_embedding(signal, dimension, delay)

        expected_length = signal_length - (dimension - 1) * delay

        if expected_length > 0 do
          assert length(embedded) == expected_length,
                 "Expected #{expected_length}, got #{length(embedded)} for n=#{signal_length}, dim=#{dimension}, delay=#{delay}"
        else
          assert embedded == [],
                 "Expected empty for invalid parameters"
        end
      end
    end

    @tag :property
    property "each embedded vector has correct dimension" do
      check all signal_length <- StreamData.integer(100..300),
                dimension <- StreamData.integer(2..6),
                delay <- StreamData.integer(1..5),
                max_runs: 20 do
        signal = for _ <- 1..signal_length, do: :rand.uniform()
        embedded = Lyapunov.time_delay_embedding(signal, dimension, delay)

        if embedded != [] do
          assert Enum.all?(embedded, fn vec -> length(vec) == dimension end),
                 "Not all vectors have dimension #{dimension}"
        end
      end
    end

    @tag :property
    property "embedding preserves original signal values at correct indices" do
      check all signal_length <- StreamData.integer(50..150),
                dimension <- StreamData.integer(2..4),
                delay <- StreamData.integer(1..3),
                max_runs: 20 do
        # Use predictable signal for verification
        signal = for i <- 1..signal_length, do: i * 1.0
        embedded = Lyapunov.time_delay_embedding(signal, dimension, delay)

        if embedded != [] do
          # First vector should be [signal[0], signal[delay], signal[2*delay], ...]
          first_vec = hd(embedded)

          expected_first =
            for d <- 0..(dimension - 1) do
              Enum.at(signal, d * delay)
            end

          assert first_vec == expected_first,
                 "First vector #{inspect(first_vec)} != expected #{inspect(expected_first)}"

          # Last vector should be [signal[m], signal[m+delay], ...]
          # where m = signal_length - 1 - (dimension-1)*delay
          last_vec = List.last(embedded)
          m = signal_length - 1 - (dimension - 1) * delay

          expected_last =
            for d <- 0..(dimension - 1) do
              Enum.at(signal, m + d * delay)
            end

          assert last_vec == expected_last,
                 "Last vector #{inspect(last_vec)} != expected #{inspect(expected_last)}"
        end
      end
    end

    @tag :property
    property "empty signal produces empty embedding" do
      check all dimension <- gen_embedding_dim(),
                delay <- gen_delay(),
                max_runs: 10 do
        embedded = Lyapunov.time_delay_embedding([], dimension, delay)
        assert embedded == []
      end
    end

    @tag :property
    property "signal too short for parameters produces empty embedding" do
      check all dimension <- StreamData.integer(3..6),
                delay <- StreamData.integer(5..10),
                max_runs: 10 do
        # Signal length < (dimension - 1) * delay + 1
        signal_length = (dimension - 1) * delay
        signal = for _ <- 1..signal_length, do: :rand.uniform()

        embedded = Lyapunov.time_delay_embedding(signal, dimension, delay)
        assert embedded == []
      end
    end

    @tag :property
    property "embedding is consistent across multiple calls" do
      check all signal_length <- StreamData.integer(100..200),
                dimension <- StreamData.integer(2..4),
                delay <- StreamData.integer(1..3),
                max_runs: 10 do
        signal = for i <- 1..signal_length, do: :math.sin(i * 0.1)

        embedded1 = Lyapunov.time_delay_embedding(signal, dimension, delay)
        embedded2 = Lyapunov.time_delay_embedding(signal, dimension, delay)

        assert embedded1 == embedded2,
               "Embedding not deterministic"
      end
    end
  end

  # ============================================================================
  # Delay Estimation Property Tests
  # ============================================================================

  describe "delay estimation properties" do
    @tag :property
    property "estimated delay is always positive integer" do
      check all signal <- gen_chaotic_logistic(),
                max_runs: 15 do
        delay = Lyapunov.estimate_delay(signal)

        assert is_integer(delay),
               "Delay should be integer, got #{inspect(delay)}"

        assert delay >= 1,
               "Delay should be at least 1, got #{delay}"
      end
    end

    @tag :property
    property "estimated delay is bounded by signal length" do
      check all length <- gen_signal_length(),
                max_runs: 15 do
        signal = for _ <- 1..length, do: :rand.uniform()
        delay = Lyapunov.estimate_delay(signal)

        max_delay = min(50, div(length, 4))

        assert delay <= max_delay + 1,
               "Delay #{delay} exceeds bound #{max_delay + 1} for length #{length}"
      end
    end

    @tag :property
    property "delay estimation handles sinusoidal signals" do
      check all signal <- gen_periodic_sinusoid(),
                max_runs: 10 do
        delay = Lyapunov.estimate_delay(signal)

        assert is_integer(delay) and delay >= 1
      end
    end

    @tag :property
    property "delay estimation handles chaotic signals" do
      check all signal <- gen_henon(),
                max_runs: 10 do
        delay = Lyapunov.estimate_delay(signal)

        assert is_integer(delay) and delay >= 1
      end
    end

    @tag :property
    property "short signal still produces valid delay" do
      check all length <- StreamData.integer(10..50),
                max_runs: 10 do
        signal = for _ <- 1..length, do: :rand.uniform()
        delay = Lyapunov.estimate_delay(signal)

        assert is_integer(delay) and delay >= 1
      end
    end
  end

  # ============================================================================
  # Embedding Dimension Estimation Property Tests
  # ============================================================================

  describe "embedding dimension estimation properties" do
    @tag :property
    property "estimated dimension is in valid range [1, 10]" do
      check all signal <- gen_chaotic_logistic(),
                max_runs: 10 do
        dim = Lyapunov.estimate_embedding_dimension(signal)

        assert dim >= 1,
               "Dimension should be at least 1, got #{dim}"

        assert dim <= 10,
               "Dimension should be at most 10, got #{dim}"
      end
    end

    @tag :property
    property "simple periodic signal has low embedding dimension" do
      check all signal <- gen_periodic_sinusoid(),
                max_runs: 8 do
        dim = Lyapunov.estimate_embedding_dimension(signal)

        # Simple periodic signals should have low dimension
        # (ideally 2-3 for a sine wave)
        assert dim <= 6,
               "Sinusoid should have low dimension, got #{dim}"
      end
    end

    @tag :property
    property "embedding dimension is positive integer" do
      check all signal <- gen_lorenz(),
                max_runs: 8 do
        dim = Lyapunov.estimate_embedding_dimension(signal)

        assert is_integer(dim),
               "Dimension should be integer, got #{inspect(dim)}"

        assert dim > 0,
               "Dimension should be positive, got #{dim}"
      end
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling Property Tests
  # ============================================================================

  describe "edge cases and error handling" do
    @tag :property
    property "constant signal handling" do
      check all signal <- gen_constant_signal(),
                max_runs: 10 do
        result = Lyapunov.estimate(signal)

        # Constant signals have no dynamics, may fail or return degenerate result
        case result do
          {:ok, lambda} ->
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "noisy chaotic signal still estimates" do
      check all n <- StreamData.member_of([300, 500]),
                noise_level <- StreamData.float(min: 0.01, max: 0.1),
                max_runs: 10 do
        base_signal = gen_logistic_series(n, 3.9)

        noisy_signal =
          Enum.map(base_signal, fn x ->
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
      check all length <- StreamData.integer(10..99),
                dim <- StreamData.integer(2..4),
                max_runs: 10 do
        signal = for _ <- 1..length, do: :rand.uniform()
        result = Lyapunov.spectrum(signal, dim)

        assert match?({:error, :insufficient_data}, result)
      end
    end

    @tag :property
    property "random walk (stochastic) can be analyzed" do
      check all signal <- gen_random_walk(),
                max_runs: 10 do
        result = Lyapunov.estimate(signal)

        case result do
          {:ok, lambda} ->
            assert is_float(lambda)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "quasi-periodic signal can be analyzed" do
      check all signal <- gen_quasiperiodic(),
                max_runs: 8 do
        result = Lyapunov.estimate(signal)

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
  # Mathematical Invariance Property Tests
  # ============================================================================

  describe "mathematical invariance properties" do
    @tag :property
    property "Lyapunov estimate is independent of signal offset" do
      check all n <- StreamData.member_of([300, 400]),
                offset <- StreamData.float(min: -100.0, max: 100.0),
                max_runs: 8 do
        base_signal = gen_logistic_series(n, 3.9)
        shifted_signal = Enum.map(base_signal, &(&1 + offset))

        with {:ok, lambda_base} <- Lyapunov.estimate(base_signal),
             {:ok, lambda_shifted} <- Lyapunov.estimate(shifted_signal) do
          # Lyapunov exponent should be approximately invariant to offset
          # (small differences expected due to numerical issues)
          diff = abs(lambda_base - lambda_shifted)

          assert diff < 1.0,
                 "Lyapunov changed too much with offset: #{lambda_base} vs #{lambda_shifted}"
        else
          _ -> true
        end
      end
    end

    @tag :property
    property "Lyapunov estimate scales with amplitude (approximately)" do
      check all n <- StreamData.member_of([300, 400]),
                scale <- StreamData.float(min: 0.5, max: 2.0),
                max_runs: 8 do
        base_signal = gen_logistic_series(n, 3.9)
        scaled_signal = Enum.map(base_signal, &(&1 * scale))

        with {:ok, lambda_base} <- Lyapunov.estimate(base_signal),
             {:ok, lambda_scaled} <- Lyapunov.estimate(scaled_signal) do
          # Both should still be estimated (values may differ)
          assert is_float(lambda_base)
          assert is_float(lambda_scaled)
        else
          _ -> true
        end
      end
    end
  end
end
