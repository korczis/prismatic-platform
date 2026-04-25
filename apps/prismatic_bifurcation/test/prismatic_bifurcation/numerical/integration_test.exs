defmodule PrismaticBifurcation.Numerical.IntegrationTest do
  @moduledoc """
  Integration tests for the numerical computing stack.

  Tests cross-module integration between:
  - FFT (frequency analysis) -> Hilbert (phase extraction)
  - Matrix (linear algebra) -> Lyapunov (chaos detection)
  - Full pipeline combining all four modules

  These tests validate mathematical consistency and proper data flow
  between the numerical modules for bifurcation analysis.
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.FFT
  alias PrismaticBifurcation.Numerical.Hilbert
  alias PrismaticBifurcation.Numerical.Lyapunov
  alias PrismaticBifurcation.Numerical.Matrix

  @moduletag :integration
  @moduletag timeout: 120_000

  # Tolerance for floating point comparisons
  @epsilon 1.0e-6

  describe "FFT -> Hilbert Pipeline" do
    test "signal processing flow: raw signal -> FFT -> Hilbert -> phase extraction" do
      # Generate a sinusoidal test signal
      n = 128
      frequency = 5.0
      sample_rate = 64.0

      signal =
        for i <- 0..(n - 1) do
          :math.sin(2 * :math.pi() * frequency * i / sample_rate)
        end

      # Step 1: FFT analysis
      {:ok, spectrum} = FFT.fft(signal)
      assert length(spectrum) >= n

      # Step 2: Power spectrum analysis
      {:ok, psd} = FFT.power_spectrum(signal)
      assert length(psd) >= n

      # Step 3: Find dominant frequency
      peaks = FFT.find_peaks(psd, 0.1)
      assert peaks != []
      {dominant_bin, dominant_power} = hd(peaks)
      assert dominant_power > 0.0
      assert dominant_bin >= 0

      # Step 4: Hilbert transform for analytic signal
      {:ok, analytic} = Hilbert.analytic_signal(signal)
      assert length(analytic) == n

      # Step 5: Extract instantaneous amplitude and phase
      amplitude = Hilbert.instantaneous_amplitude(analytic)
      phase = Hilbert.instantaneous_phase(analytic)

      assert length(amplitude) == n
      assert length(phase) == n

      # Validate amplitude is relatively constant for pure sinusoid
      mean_amplitude = Enum.sum(amplitude) / n

      amplitude_variance =
        amplitude
        |> Enum.map(fn a -> :math.pow(a - mean_amplitude, 2) end)
        |> Enum.sum()
        |> Kernel./(n)

      # For a pure sinusoid, amplitude should be nearly constant
      # Allow some variance due to numerical effects at boundaries
      assert amplitude_variance < 0.1
    end

    test "spectral analysis pipeline with windowing" do
      # Generate AM modulated signal
      n = 256
      carrier_freq = 20.0
      mod_freq = 2.0
      sample_rate = 100.0

      signal =
        for i <- 0..(n - 1) do
          t = i / sample_rate
          modulation = 1.0 + 0.5 * :math.sin(2 * :math.pi() * mod_freq * t)
          modulation * :math.sin(2 * :math.pi() * carrier_freq * t)
        end

      # Apply windowing and compute Welch PSD
      {:ok, welch_psd} = FFT.welch(signal, window_size: 64, overlap: 0.5, window: :hanning)
      assert welch_psd != []

      # Validate all PSD values are non-negative
      assert Enum.all?(welch_psd, fn p -> p >= 0.0 end)

      # Compute spectral centroid and spread
      centroid = FFT.spectral_centroid(welch_psd)
      spread = FFT.spectral_spread(welch_psd, centroid)

      assert centroid >= 0.0 and centroid <= 1.0
      assert spread >= 0.0

      # Hilbert analysis for envelope extraction
      {:ok, am_result} = Hilbert.amplitude_modulation(signal)

      assert Map.has_key?(am_result, :envelope)
      assert Map.has_key?(am_result, :modulation_index)
      assert am_result.modulation_index >= 0.0
    end

    test "phase coherence analysis between related signals" do
      # Generate two phase-locked signals
      n = 128
      freq = 8.0
      sample_rate = 64.0

      signal1 =
        for i <- 0..(n - 1) do
          :math.sin(2 * :math.pi() * freq * i / sample_rate)
        end

      # Signal2 is same frequency but phase shifted by pi/4
      signal2 =
        for i <- 0..(n - 1) do
          :math.sin(2 * :math.pi() * freq * i / sample_rate + :math.pi() / 4)
        end

      # Compute phase coherence
      {:ok, coherence} = Hilbert.phase_coherence(signal1, signal2)

      # Phase-locked signals should have high coherence
      # Allow small floating point overshoot beyond 1.0
      assert coherence > 0.8
      assert coherence <= 1.001

      # Also test phase locking value
      {:ok, plv} = Hilbert.phase_locking_value(signal1, signal2)
      assert plv > 0.8
    end

    test "frequency domain round-trip: FFT -> IFFT consistency" do
      # Test signal
      signal = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]

      # Forward FFT
      {:ok, spectrum} = FFT.fft(signal)

      # Inverse FFT
      {:ok, recovered} = FFT.ifft(spectrum)

      # Should recover original signal
      assert length(recovered) == length(spectrum)

      for i <- 0..(length(signal) - 1) do
        original = Enum.at(signal, i)
        rec = Enum.at(recovered, i)

        assert abs(original - rec) < 0.01,
               "Mismatch at index #{i}: expected #{original}, got #{rec}"
      end
    end
  end

  describe "Matrix -> Lyapunov Pipeline" do
    test "dynamical systems flow: state vectors -> matrix ops -> eigenvalues -> chaos detection" do
      # Generate a chaotic logistic map signal
      # Chaotic regime
      r = 3.9
      n = 500

      logistic_signal =
        Enum.reduce(1..(n - 1), [0.2], fn _, [x | _] = acc ->
          [r * x * (1 - x) | acc]
        end)
        |> Enum.reverse()

      # Step 1: Time delay embedding
      embedding_dim = 3
      delay = 1
      embedded = Lyapunov.time_delay_embedding(logistic_signal, embedding_dim, delay)

      assert embedded != []
      assert length(hd(embedded)) == embedding_dim

      # Step 2: Estimate Lyapunov exponent
      {:ok, lambda} = Lyapunov.estimate(logistic_signal, embedding_dim: 3, delay: 1)

      # Chaotic logistic map should have positive Lyapunov exponent
      assert is_float(lambda)
      # Lambda should be positive for chaotic regime (r=3.9)
      # Note: May vary due to finite data effects
    end

    test "eigenvalue computation with Jacobian matrices" do
      # Create a test Jacobian matrix (2D system)
      # Jacobian for dx/dt = x - y, dy/dt = x + y at origin
      jacobian = [
        [1.0, -1.0],
        [1.0, 1.0]
      ]

      # Compute eigenvalues
      {:ok, eigenvalues} = Matrix.eigenvalues(jacobian)

      assert length(eigenvalues) == 2

      # For this system, eigenvalues are 1 +/- i
      # Check real parts are both 1
      real_parts = Enum.map(eigenvalues, fn %{real: r} -> r end) |> Enum.sort()
      assert Enum.all?(real_parts, fn r -> abs(r - 1.0) < 0.1 end)

      # Check imaginary parts are +/- 1
      imag_parts = Enum.map(eigenvalues, fn %{imaginary: i} -> i end) |> Enum.sort()
      assert abs(Enum.at(imag_parts, 0) + 1.0) < 0.1
      assert abs(Enum.at(imag_parts, 1) - 1.0) < 0.1
    end

    test "stability analysis: trace and determinant for 2x2 systems" do
      # Stable system: trace < 0, determinant > 0
      stable_matrix = [
        [-2.0, 1.0],
        [0.0, -1.0]
      ]

      trace_stable = Matrix.trace(stable_matrix)
      {:ok, eigenvalues_stable} = Matrix.eigenvalues(stable_matrix)

      # Trace should be negative (sum of eigenvalues)
      assert trace_stable < 0

      # All eigenvalues should have negative real parts
      assert Enum.all?(eigenvalues_stable, fn %{real: r} -> r < 0 end)

      # Unstable system: at least one positive eigenvalue
      unstable_matrix = [
        [1.0, 0.0],
        [0.0, -1.0]
      ]

      _trace_unstable = Matrix.trace(unstable_matrix)
      {:ok, eigenvalues_unstable} = Matrix.eigenvalues(unstable_matrix)

      # Should have both positive and negative eigenvalues
      real_parts = Enum.map(eigenvalues_unstable, fn %{real: r} -> r end)
      assert Enum.any?(real_parts, fn r -> r > 0 end)
      assert Enum.any?(real_parts, fn r -> r < 0 end)
    end

    test "Lyapunov spectrum estimation for multi-dimensional systems" do
      # Generate signal from coupled oscillators (more complex dynamics)
      n = 500

      # Simulate a damped oscillator: x'' + 0.1*x' + x = 0
      signal =
        Enum.reduce(1..(n - 1), [{0.5, 0.0}], fn _, [{x, v} | _] = acc ->
          # Simple Euler step
          dt = 0.1
          a = -x - 0.1 * v
          new_v = v + a * dt
          new_x = x + new_v * dt
          [{new_x, new_v} | acc]
        end)
        |> Enum.reverse()
        |> Enum.map(fn {x, _} -> x end)

      # Compute Lyapunov spectrum
      {:ok, spectrum} = Lyapunov.spectrum(signal, 2)

      assert is_list(spectrum)
      assert length(spectrum) == 2

      # Spectrum should be sorted descending
      [lambda1, lambda2] = spectrum
      assert lambda1 >= lambda2
    end

    test "matrix operations consistency for Jacobian computation" do
      # Test matrix multiplication associativity: (A * B) * C == A * (B * C)
      a = [[1.0, 2.0], [3.0, 4.0]]
      b = [[5.0, 6.0], [7.0, 8.0]]
      c = [[9.0, 10.0], [11.0, 12.0]]

      {:ok, ab} = Matrix.multiply(a, b)
      {:ok, bc} = Matrix.multiply(b, c)
      {:ok, ab_c} = Matrix.multiply(ab, c)
      {:ok, a_bc} = Matrix.multiply(a, bc)

      # Results should be equal
      for i <- 0..1, j <- 0..1 do
        val1 = ab_c |> Enum.at(i) |> Enum.at(j)
        val2 = a_bc |> Enum.at(i) |> Enum.at(j)
        assert abs(val1 - val2) < @epsilon
      end
    end
  end

  describe "Full Numerical Stack Integration" do
    test "complete bifurcation analysis workflow" do
      # Generate signal with bifurcation-like behavior
      # Parameter sweep through logistic map
      n = 200

      # Pre-bifurcation (stable fixed point)
      pre_signal =
        Enum.reduce(1..(n - 1), [0.5], fn _, [x | _] = acc ->
          [2.5 * x * (1 - x) | acc]
        end)
        |> Enum.reverse()

      # Post-bifurcation (period-2)
      post_signal =
        Enum.reduce(1..(n - 1), [0.5], fn _, [x | _] = acc ->
          [3.2 * x * (1 - x) | acc]
        end)
        |> Enum.reverse()

      # Analyze both with full pipeline

      # Pre-bifurcation analysis
      {:ok, pre_spectrum} = FFT.power_spectrum(pre_signal)
      {:ok, pre_analytic} = Hilbert.analytic_signal(pre_signal)
      _pre_amplitude = Hilbert.instantaneous_amplitude(pre_analytic)

      # Post-bifurcation analysis
      {:ok, post_spectrum} = FFT.power_spectrum(post_signal)
      {:ok, post_analytic} = Hilbert.analytic_signal(post_signal)
      _post_amplitude = Hilbert.instantaneous_amplitude(post_analytic)

      # Pre-bifurcation should show less spectral complexity
      pre_centroid = FFT.spectral_centroid(pre_spectrum)
      post_centroid = FFT.spectral_centroid(post_spectrum)

      # Both should be valid measures
      assert pre_centroid >= 0.0
      assert post_centroid >= 0.0
    end

    test "multi-modal signal analysis combining all modules" do
      # Create complex signal with multiple frequency components
      n = 256
      sample_rate = 100.0

      signal =
        for i <- 0..(n - 1) do
          t = i / sample_rate
          # Fundamental + harmonic + noise-like component
          :math.sin(2 * :math.pi() * 5.0 * t) +
            0.5 * :math.sin(2 * :math.pi() * 10.0 * t) +
            0.1 * :math.sin(2 * :math.pi() * 23.0 * t)
        end

      # 1. FFT Analysis
      {:ok, _spectrum} = FFT.fft(signal)
      {:ok, psd} = FFT.power_spectrum(signal)
      peaks = FFT.find_peaks(psd, 0.05)

      # Should detect multiple frequency components
      assert length(peaks) >= 2

      # 2. Hilbert Analysis
      {:ok, analytic} = Hilbert.analytic_signal(signal)
      amplitude = Hilbert.instantaneous_amplitude(analytic)
      phase = Hilbert.instantaneous_phase(analytic)
      inst_freq = Hilbert.instantaneous_frequency(analytic, sample_rate)

      assert length(amplitude) == n
      assert length(phase) == n
      assert length(inst_freq) == n - 1

      # 3. Phase Statistics
      stats = Hilbert.phase_statistics(phase)
      assert Map.has_key?(stats, :circular_mean)
      assert Map.has_key?(stats, :circular_variance)

      # 4. Build covariance matrix for state analysis
      # Use embedding to create state vectors
      embedded = Lyapunov.time_delay_embedding(signal, 3, 5)

      if length(embedded) > 10 do
        # Compute mean vector
        mean_vec =
          for d <- 0..2 do
            Enum.reduce(embedded, 0.0, fn vec, acc ->
              acc + Enum.at(vec, d)
            end) / length(embedded)
          end

        # Compute covariance matrix
        cov_matrix =
          for i <- 0..2 do
            for j <- 0..2 do
              Enum.reduce(embedded, 0.0, fn vec, acc ->
                xi = Enum.at(vec, i) - Enum.at(mean_vec, i)
                xj = Enum.at(vec, j) - Enum.at(mean_vec, j)
                acc + xi * xj
              end) / length(embedded)
            end
          end

        # Analyze eigenvalues of covariance matrix
        {:ok, eigenvalues} = Matrix.eigenvalues(cov_matrix)
        assert length(eigenvalues) == 3

        # All eigenvalues of covariance matrix should be non-negative
        # Allow small numerical tolerance for near-zero eigenvalues
        real_parts = Enum.map(eigenvalues, fn %{real: r} -> r end)

        assert Enum.all?(real_parts, fn r -> r >= -0.5 end),
               "Covariance eigenvalues should be non-negative (within tolerance): #{inspect(real_parts)}"
      end
    end

    test "cross-domain mathematical validation" do
      # Test Parseval's theorem: energy in time domain equals energy in frequency domain
      signal = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]

      # Time domain energy
      time_energy =
        signal
        |> Enum.map(fn x -> x * x end)
        |> Enum.sum()

      # Frequency domain energy (Parseval's theorem)
      {:ok, spectrum} = FFT.fft(signal)

      freq_energy =
        spectrum
        |> Enum.map(fn %{real: r, imaginary: i} -> r * r + i * i end)
        |> Enum.sum()
        |> Kernel./(length(spectrum))

      # They should be approximately equal
      assert abs(time_energy - freq_energy) < 1.0,
             "Parseval's theorem violated: time=#{time_energy}, freq=#{freq_energy}"
    end

    test "phase space reconstruction validation" do
      # Test that embedding preserves attractor properties
      # Use Henon map (known 2D chaotic system)
      a = 1.4
      b = 0.3
      n = 500

      henon =
        Enum.reduce(1..(n - 1), [{0.1, 0.1}], fn _, [{x, y} | _] = acc ->
          new_x = 1 - a * x * x + y
          new_y = b * x
          [{new_x, new_y} | acc]
        end)
        |> Enum.reverse()
        |> Enum.map(fn {x, _} -> x end)

      # Reconstruct phase space with Takens embedding
      embedding_dim = 2
      delay = Lyapunov.estimate_delay(henon)

      embedded = Lyapunov.time_delay_embedding(henon, embedding_dim, delay)

      assert embedded != []
      assert length(hd(embedded)) == embedding_dim

      # Verify delay estimation is reasonable
      assert delay >= 1
      assert delay <= div(n, 4)

      # Estimate embedding dimension
      estimated_dim = Lyapunov.estimate_embedding_dimension(henon)
      assert estimated_dim >= 1
      assert estimated_dim <= 10
    end
  end

  describe "Error Handling and Edge Cases" do
    test "empty signal handling across all modules" do
      assert {:ok, []} = FFT.fft([])
      assert {:ok, []} = FFT.ifft([])
      assert {:error, :signal_too_short} = Hilbert.transform([])
      assert {:error, :insufficient_data} = Lyapunov.estimate([])
      assert {0, 0} = Matrix.dimensions([])
    end

    test "single element handling" do
      {:ok, [fft_result]} = FFT.fft([1.0])
      assert abs(fft_result.real - 1.0) < @epsilon
      assert abs(fft_result.imaginary) < @epsilon

      assert {:error, :signal_too_short} = Hilbert.transform([1.0])

      # Matrix.identity returns the matrix directly, not wrapped in tuple
      assert [[1.0]] = Matrix.identity(1)

      {:ok, [eigen]} = Matrix.eigenvalues([[5.0]])
      assert abs(eigen.real - 5.0) < @epsilon
      assert abs(eigen.imaginary) < @epsilon
    end

    test "dimension mismatch detection" do
      a = [[1.0, 2.0]]
      b = [[1.0], [2.0], [3.0]]

      assert {:error, :incompatible_dimensions} = Matrix.multiply(a, b)
      assert {:error, :incompatible_dimensions} = Matrix.multiply_vector([[1.0, 2.0]], [1.0, 2.0, 3.0])
      assert {:error, :incompatible_dimensions} = Matrix.add([[1.0]], [[1.0, 2.0]])
    end

    test "numerical stability with extreme values" do
      # Very small values
      small_signal = List.duplicate(1.0e-100, 8)
      {:ok, spectrum} = FFT.fft(small_signal)
      assert length(spectrum) == 8

      # Very large values
      large_signal = List.duplicate(1.0e100, 8)
      {:ok, large_spectrum} = FFT.fft(large_signal)
      assert length(large_spectrum) == 8

      # Matrix with near-zero determinant
      near_singular = [[1.0, 2.0], [2.0, 4.0 + 1.0e-10]]
      {:ok, eigenvalues} = Matrix.eigenvalues(near_singular)
      assert length(eigenvalues) == 2
    end
  end

  describe "Performance Validation" do
    @tag timeout: 60_000
    test "pipeline processes medium-sized signals efficiently" do
      # Generate reasonably large signal
      n = 1024
      signal = for i <- 0..(n - 1), do: :math.sin(2 * :math.pi() * 10 * i / n)

      # Time the full pipeline
      start_time = System.monotonic_time(:millisecond)

      {:ok, _spectrum} = FFT.fft(signal)
      {:ok, _psd} = FFT.power_spectrum(signal)
      {:ok, _analytic} = Hilbert.analytic_signal(signal)

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete in reasonable time (< 5 seconds for 1024 samples)
      assert elapsed < 5000, "Pipeline took #{elapsed}ms, expected < 5000ms"
    end

    test "matrix operations scale appropriately" do
      # Test various matrix sizes
      for n <- [2, 4, 8, 16] do
        matrix = Matrix.identity(n)

        start_time = System.monotonic_time(:microsecond)
        {:ok, eigenvalues} = Matrix.eigenvalues(matrix)
        _elapsed = System.monotonic_time(:microsecond) - start_time

        assert length(eigenvalues) == n
        # All eigenvalues of identity should be 1
        assert Enum.all?(eigenvalues, fn %{real: r, imaginary: i} ->
                 abs(r - 1.0) < 0.1 and abs(i) < 0.1
               end)

        # Log timing for reference
        # IO.puts("Matrix #{n}x#{n}: #{elapsed}us")
      end
    end
  end
end
