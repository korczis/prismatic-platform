defmodule PrismaticBifurcation.Numerical.FFT do
  @moduledoc """
  Fast Fourier Transform implementation for bifurcation analysis.

  Provides FFT and related signal processing operations required for
  frequency domain analysis in Hopf bifurcation detection.

  ## Algorithm

  Uses the Cooley-Tukey radix-2 decimation-in-time algorithm for
  efficient O(n log n) computation.

  ## Features

  - Forward and inverse FFT
  - Power spectral density estimation
  - Windowing functions (Hanning, Hamming, Blackman)
  - Welch's method for spectral estimation

  ## Examples

      iex> alias PrismaticBifurcation.Numerical.FFT
      iex> {:ok, spectrum} = FFT.fft([1.0, 0.0, 0.0, 0.0])
      iex> length(spectrum)
      4

  """

  @type complex :: %{real: float(), imaginary: float()}
  @type signal :: [float()]
  @type spectrum :: [complex()]

  @pi :math.pi()

  # ============================================================================
  # FFT Core Implementation
  # ============================================================================

  @doc """
  Compute the Fast Fourier Transform of a real signal.

  Input signal is zero-padded to the next power of 2 if necessary.
  Returns complex spectrum.

  ## Examples

      iex> {:ok, spectrum} = PrismaticBifurcation.Numerical.FFT.fft([1.0, 0.0, 1.0, 0.0])
      iex> length(spectrum)
      4

      iex> {:ok, spectrum} = PrismaticBifurcation.Numerical.FFT.fft([1.0, 1.0, 1.0, 1.0])
      iex> %{real: dc_real, imaginary: _} = hd(spectrum)
      iex> abs(dc_real - 4.0) < 0.001
      true

      iex> {:ok, []} = PrismaticBifurcation.Numerical.FFT.fft([])
      {:ok, []}

  """
  @spec fft(signal()) :: {:ok, spectrum()} | {:error, term()}
  def fft([]), do: {:ok, []}
  def fft(signal) when is_list(signal) do
    try do
      # Pad to power of 2
      n = length(signal)
      padded_length = next_power_of_two(n)
      padded = signal ++ List.duplicate(0.0, padded_length - n)

      # Convert to complex
      complex_signal = Enum.map(padded, &%{real: &1, imaginary: 0.0})

      # Apply FFT
      result = fft_recursive(complex_signal)
      {:ok, result}
    rescue
      error -> {:error, {:fft_failed, error}}
    end
  end

  @doc """
  Compute the Inverse Fast Fourier Transform.

  Converts frequency domain spectrum back to time domain signal.

  ## Examples

      iex> signal = [1.0, 2.0, 3.0, 4.0]
      iex> {:ok, spectrum} = PrismaticBifurcation.Numerical.FFT.fft(signal)
      iex> {:ok, recovered} = PrismaticBifurcation.Numerical.FFT.ifft(spectrum)
      iex> Enum.zip(signal, recovered) |> Enum.all?(fn {a, b} -> abs(a - b) < 0.01 end)
      true

      iex> {:ok, []} = PrismaticBifurcation.Numerical.FFT.ifft([])
      {:ok, []}

  """
  @spec ifft(spectrum()) :: {:ok, signal()} | {:error, term()}
  def ifft([]), do: {:ok, []}
  def ifft(spectrum) when is_list(spectrum) do
    try do
      n = length(spectrum)

      # IFFT: conjugate, apply FFT, conjugate, scale by 1/N
      conjugated = Enum.map(spectrum, &complex_conjugate/1)
      transformed = fft_recursive(conjugated)

      # After conjugate-FFT-conjugate, just take real part scaled by 1/N
      result = transformed
               |> Enum.map(fn %{real: r, imaginary: _i} ->
                 r / n
               end)

      {:ok, result}
    rescue
      error -> {:error, {:ifft_failed, error}}
    end
  end

  @spec fft_recursive(spectrum()) :: spectrum()
  defp fft_recursive([x]), do: [x]
  defp fft_recursive(signal) do
    n = length(signal)

    if n == 1 do
      signal
    else
      # Split into even and odd indices
      {evens, odds} = signal
                      |> Enum.with_index()
                      |> Enum.split_with(fn {_, i} -> rem(i, 2) == 0 end)

      even_signal = Enum.map(evens, fn {x, _} -> x end)
      odd_signal = Enum.map(odds, fn {x, _} -> x end)

      # Recursive FFT on each half
      even_fft = fft_recursive(even_signal)
      odd_fft = fft_recursive(odd_signal)

      # Combine using butterfly operations
      half_n = div(n, 2)

      # Build the output by butterfly combination
      # For k < n/2: X[k] = Even[k] + W_n^k * Odd[k]
      # For k >= n/2: X[k] = Even[k - n/2] - W_n^(k - n/2) * Odd[k - n/2]
      first_half = for k <- 0..(half_n - 1) do
        even_k = Enum.at(even_fft, k)
        odd_k = Enum.at(odd_fft, k)
        twiddle = twiddle_factor(k, n)
        twiddle_odd = complex_multiply(twiddle, odd_k)
        complex_add(even_k, twiddle_odd)
      end

      second_half = for k <- 0..(half_n - 1) do
        even_k = Enum.at(even_fft, k)
        odd_k = Enum.at(odd_fft, k)
        twiddle = twiddle_factor(k, n)
        twiddle_odd = complex_multiply(twiddle, odd_k)
        complex_subtract(even_k, twiddle_odd)
      end

      first_half ++ second_half
    end
  end

  @spec twiddle_factor(integer(), pos_integer()) :: complex()
  defp twiddle_factor(k, n) do
    angle = -2 * @pi * k / n
    %{real: :math.cos(angle), imaginary: :math.sin(angle)}
  end

  # ============================================================================
  # Power Spectral Density
  # ============================================================================

  @doc """
  Compute the power spectral density of a signal.

  Returns the squared magnitude of each frequency component.

  ## Examples

      iex> {:ok, psd} = PrismaticBifurcation.Numerical.FFT.power_spectrum([1.0, 0.0, -1.0, 0.0])
      iex> length(psd)
      4

      iex> {:ok, psd} = PrismaticBifurcation.Numerical.FFT.power_spectrum([1.0, 1.0, 1.0, 1.0])
      iex> Enum.all?(psd, fn p -> p >= 0.0 end)
      true

  """
  @spec power_spectrum(signal()) :: {:ok, [float()]} | {:error, term()}
  def power_spectrum(signal) do
    case fft(signal) do
      {:ok, spectrum} ->
        psd = Enum.map(spectrum, fn %{real: r, imaginary: i} ->
          r * r + i * i
        end)
        {:ok, psd}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Compute power spectral density using Welch's method.

  Divides signal into overlapping segments, windows each segment,
  computes periodogram, and averages for reduced variance estimation.

  ## Options

  - `:window_size` - Size of each segment (default: 256)
  - `:overlap` - Fraction of overlap between segments (default: 0.5)
  - `:window` - Window function to apply (:hanning, :hamming, :blackman)

  ## Examples

      iex> signal = for i <- 1..512, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, psd} = PrismaticBifurcation.Numerical.FFT.welch(signal, window_size: 64)
      iex> length(psd) > 0
      true

      iex> {:ok, psd} = PrismaticBifurcation.Numerical.FFT.welch([1.0, 2.0, 3.0, 4.0])
      iex> Enum.all?(psd, fn p -> p >= 0.0 end)
      true

  """
  @spec welch(signal(), keyword()) :: {:ok, [float()]} | {:error, term()}
  def welch(signal, opts \\ []) do
    window_size = Keyword.get(opts, :window_size, 256)
    overlap = Keyword.get(opts, :overlap, 0.5)
    window_type = Keyword.get(opts, :window, :hanning)

    n = length(signal)

    if n < window_size do
      # Fall back to single periodogram
      windowed = apply_window(signal, window_type, n)
      power_spectrum(windowed)
    else
      try do
        step = round(window_size * (1 - overlap))
        segments = segment_signal(signal, window_size, step)

        periodograms = segments
                       |> Enum.map(fn segment ->
                         windowed = apply_window(segment, window_type, window_size)
                         case power_spectrum(windowed) do
                           {:ok, psd} -> psd
                           _ -> List.duplicate(0.0, next_power_of_two(window_size))
                         end
                       end)

        # Average periodograms
        n_segments = length(periodograms)

        if n_segments == 0 do
          {:ok, []}
        else
          psd_length = length(hd(periodograms))

          averaged = for i <- 0..(psd_length - 1) do
            sum = Enum.reduce(periodograms, 0.0, fn psd, acc ->
              acc + Enum.at(psd, i, 0.0)
            end)
            sum / n_segments
          end

          {:ok, averaged}
        end
      rescue
        error -> {:error, {:welch_failed, error}}
      end
    end
  end

  @spec segment_signal(signal(), pos_integer(), pos_integer()) :: [[float()]]
  defp segment_signal(signal, window_size, step) do
    n = length(signal)
    signal_list = signal

    0..max(0, n - window_size)
    |> Enum.take_every(max(1, step))
    |> Enum.map(fn start ->
      signal_list
      |> Enum.drop(start)
      |> Enum.take(window_size)
    end)
    |> Enum.filter(fn segment -> length(segment) == window_size end)
  end

  # ============================================================================
  # Window Functions
  # ============================================================================

  @doc """
  Apply a window function to a signal.

  ## Window Types

  - `:hanning` - Hanning (Hann) window
  - `:hamming` - Hamming window
  - `:blackman` - Blackman window
  - `:rectangular` - No windowing

  ## Examples

      iex> signal = [1.0, 1.0, 1.0, 1.0]
      iex> windowed = PrismaticBifurcation.Numerical.FFT.apply_window(signal, :rectangular, 4)
      iex> windowed
      [1.0, 1.0, 1.0, 1.0]

      iex> signal = [1.0, 1.0, 1.0, 1.0]
      iex> windowed = PrismaticBifurcation.Numerical.FFT.apply_window(signal, :hanning, 4)
      iex> length(windowed)
      4

  """
  @spec apply_window(signal(), atom(), pos_integer()) :: signal()
  def apply_window(signal, window_type, n) do
    window = generate_window(window_type, n)

    Enum.zip(signal, window)
    |> Enum.map(fn {s, w} -> s * w end)
  end

  @doc """
  Generate a window function of specified type and length.

  ## Window Types

  - `:rectangular` - No windowing (all ones)
  - `:hanning` - Hanning (Hann) window - smooth edges
  - `:hamming` - Hamming window - reduced side lobes
  - `:blackman` - Blackman window - best side lobe suppression

  ## Examples

      iex> PrismaticBifurcation.Numerical.FFT.generate_window(:rectangular, 4)
      [1.0, 1.0, 1.0, 1.0]

      iex> hanning = PrismaticBifurcation.Numerical.FFT.generate_window(:hanning, 4)
      iex> abs(hd(hanning)) < 0.001
      true

      iex> length(PrismaticBifurcation.Numerical.FFT.generate_window(:blackman, 8))
      8

  """
  @spec generate_window(atom(), pos_integer()) :: [float()]
  def generate_window(:rectangular, n), do: List.duplicate(1.0, n)

  def generate_window(:hanning, n) do
    for i <- 0..(n - 1) do
      0.5 * (1 - :math.cos(2 * @pi * i / (n - 1)))
    end
  end

  def generate_window(:hamming, n) do
    for i <- 0..(n - 1) do
      0.54 - 0.46 * :math.cos(2 * @pi * i / (n - 1))
    end
  end

  def generate_window(:blackman, n) do
    for i <- 0..(n - 1) do
      0.42 - 0.5 * :math.cos(2 * @pi * i / (n - 1)) +
        0.08 * :math.cos(4 * @pi * i / (n - 1))
    end
  end

  def generate_window(_, n), do: generate_window(:hanning, n)

  # ============================================================================
  # Frequency Analysis Utilities
  # ============================================================================

  @doc """
  Find dominant frequencies in a power spectrum.

  Returns frequencies sorted by power, above the given threshold.

  ## Examples

      iex> psd = [0.1, 1.0, 0.1, 0.5, 0.1]
      iex> peaks = PrismaticBifurcation.Numerical.FFT.find_peaks(psd, 0.3)
      iex> length(peaks) >= 1
      true

      iex> psd = [0.1, 0.5, 1.0, 0.5, 0.1]
      iex> peaks = PrismaticBifurcation.Numerical.FFT.find_peaks(psd, 0.5)
      iex> [{idx, _power} | _] = peaks
      iex> idx
      2

  """
  @spec find_peaks(signal(), float()) :: [{non_neg_integer(), float()}]
  def find_peaks(power_spectrum, threshold \\ 0.1) do
    max_power = Enum.max(power_spectrum)
    threshold_power = max_power * threshold

    power_spectrum
    |> Enum.with_index()
    |> Enum.filter(fn {power, _} -> power > threshold_power end)
    |> Enum.filter(fn {_, idx} ->
      # Check if it's a local maximum
      prev = Enum.at(power_spectrum, idx - 1, 0.0)
      curr = Enum.at(power_spectrum, idx, 0.0)
      next = Enum.at(power_spectrum, idx + 1, 0.0)
      curr > prev and curr >= next
    end)
    |> Enum.map(fn {power, idx} -> {idx, power} end)
    |> Enum.sort_by(fn {_, power} -> -power end)
  end

  @doc """
  Convert bin index to frequency in Hz.

  ## Parameters

  - `bin` - FFT bin index (0 to N-1)
  - `fft_size` - Size of the FFT
  - `sample_rate` - Sampling rate in Hz

  ## Examples

      iex> PrismaticBifurcation.Numerical.FFT.bin_to_frequency(0, 64, 1000.0)
      0.0

      iex> PrismaticBifurcation.Numerical.FFT.bin_to_frequency(32, 64, 1000.0)
      500.0

      iex> PrismaticBifurcation.Numerical.FFT.bin_to_frequency(1, 100, 100.0)
      1.0

  """
  @spec bin_to_frequency(non_neg_integer(), pos_integer(), float()) :: float()
  def bin_to_frequency(bin, fft_size, sample_rate) do
    bin * sample_rate / fft_size
  end

  @doc """
  Compute the spectral centroid (center of mass of spectrum).

  Returns a normalized value (0.0 to 1.0) representing the frequency
  distribution center weighted by power.

  ## Examples

      iex> # Uniform spectrum centered at middle
      iex> psd = [1.0, 1.0, 1.0, 1.0]
      iex> centroid = PrismaticBifurcation.Numerical.FFT.spectral_centroid(psd)
      iex> abs(centroid - 0.375) < 0.01
      true

      iex> PrismaticBifurcation.Numerical.FFT.spectral_centroid([])
      0.0

  """
  @spec spectral_centroid([float()]) :: float()
  def spectral_centroid(power_spectrum) do
    total = Enum.sum(power_spectrum)

    if total > 0 do
      weighted = power_spectrum
                 |> Enum.with_index()
                 |> Enum.map(fn {power, idx} -> power * idx end)
                 |> Enum.sum()

      weighted / total / length(power_spectrum)
    else
      0.0
    end
  end

  @doc """
  Compute the spectral spread (standard deviation around centroid).

  Measures how dispersed the power spectrum is around its center of mass.
  Low spread indicates concentrated power, high spread indicates distributed power.

  ## Examples

      iex> # Concentrated spectrum at center
      iex> psd = [0.0, 0.0, 1.0, 0.0, 0.0]
      iex> centroid = PrismaticBifurcation.Numerical.FFT.spectral_centroid(psd)
      iex> spread = PrismaticBifurcation.Numerical.FFT.spectral_spread(psd, centroid)
      iex> spread >= 0.0
      true

      iex> PrismaticBifurcation.Numerical.FFT.spectral_spread([], 0.0)
      0.0

  """
  @spec spectral_spread([float()], float()) :: float()
  def spectral_spread(power_spectrum, centroid) do
    total = Enum.sum(power_spectrum)
    n = length(power_spectrum)

    if total > 0 and n > 0 do
      variance = power_spectrum
                 |> Enum.with_index()
                 |> Enum.map(fn {power, idx} ->
                   freq = idx / n
                   power * :math.pow(freq - centroid, 2)
                 end)
                 |> Enum.sum()
                 |> Kernel./(total)

      :math.sqrt(variance)
    else
      0.0
    end
  end

  # ============================================================================
  # Complex Number Operations
  # ============================================================================

  @spec complex_add(complex(), complex()) :: complex()
  defp complex_add(%{real: r1, imaginary: i1}, %{real: r2, imaginary: i2}) do
    %{real: r1 + r2, imaginary: i1 + i2}
  end

  @spec complex_subtract(complex(), complex()) :: complex()
  defp complex_subtract(%{real: r1, imaginary: i1}, %{real: r2, imaginary: i2}) do
    %{real: r1 - r2, imaginary: i1 - i2}
  end

  @spec complex_multiply(complex(), complex()) :: complex()
  defp complex_multiply(%{real: r1, imaginary: i1}, %{real: r2, imaginary: i2}) do
    %{
      real: r1 * r2 - i1 * i2,
      imaginary: r1 * i2 + i1 * r2
    }
  end

  @spec complex_conjugate(complex()) :: complex()
  defp complex_conjugate(%{real: r, imaginary: i}) do
    %{real: r, imaginary: -i}
  end

  @doc """
  Compute the magnitude of a complex number.

  ## Examples

      iex> PrismaticBifurcation.Numerical.FFT.complex_magnitude(%{real: 3.0, imaginary: 4.0})
      5.0

      iex> PrismaticBifurcation.Numerical.FFT.complex_magnitude(%{real: 1.0, imaginary: 0.0})
      1.0

      iex> PrismaticBifurcation.Numerical.FFT.complex_magnitude(%{real: 0.0, imaginary: 0.0})
      0.0

  """
  @spec complex_magnitude(complex()) :: float()
  def complex_magnitude(%{real: r, imaginary: i}) do
    :math.sqrt(r * r + i * i)
  end

  @doc """
  Compute the phase angle of a complex number in radians.

  Returns a value between -pi and pi.

  ## Examples

      iex> phase = PrismaticBifurcation.Numerical.FFT.complex_phase(%{real: 1.0, imaginary: 0.0})
      iex> abs(phase) < 0.001
      true

      iex> phase = PrismaticBifurcation.Numerical.FFT.complex_phase(%{real: 0.0, imaginary: 1.0})
      iex> abs(phase - :math.pi() / 2) < 0.001
      true

      iex> phase = PrismaticBifurcation.Numerical.FFT.complex_phase(%{real: 1.0, imaginary: 1.0})
      iex> abs(phase - :math.pi() / 4) < 0.001
      true

  """
  @spec complex_phase(complex()) :: float()
  def complex_phase(%{real: r, imaginary: i}) do
    :math.atan2(i, r)
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @spec next_power_of_two(pos_integer()) :: pos_integer()
  defp next_power_of_two(n) when n <= 1, do: 1
  defp next_power_of_two(n) do
    power = :math.log2(n) |> :math.ceil() |> round()
    round(:math.pow(2, power))
  end
end
