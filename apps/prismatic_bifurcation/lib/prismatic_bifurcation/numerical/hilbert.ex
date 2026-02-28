defmodule PrismaticBifurcation.Numerical.Hilbert do
  @moduledoc """
  Hilbert transform and analytic signal computation.

  The Hilbert transform is used to compute the analytic signal,
  from which instantaneous amplitude, phase, and frequency can
  be extracted. Essential for Hopf bifurcation phase analysis.

  ## Mathematical Background

  For a real signal x(t), the analytic signal is:

      z(t) = x(t) + i * H[x(t)]

  where H[x(t)] is the Hilbert transform.

  The instantaneous amplitude and phase are:

      A(t) = |z(t)|
      φ(t) = arg(z(t))

  ## Usage Example

      alias PrismaticBifurcation.Numerical.Hilbert

      signal = for t <- 1..100, do: :math.sin(2 * :math.pi * 0.1 * t)
      {:ok, analytic} = Hilbert.analytic_signal(signal)
      phase = Hilbert.instantaneous_phase(analytic)

  """

  alias PrismaticBifurcation.Numerical.FFT

  @type complex :: %{real: float(), imaginary: float()}
  @type signal :: [float()]
  @type analytic_signal :: [complex()]

  @epsilon 1.0e-10
  @pi :math.pi()

  # ============================================================================
  # Hilbert Transform
  # ============================================================================

  @doc """
  Compute the Hilbert transform of a signal.

  The Hilbert transform shifts each frequency component by 90 degrees,
  computed via FFT: multiply positive frequencies by -i, negative by +i.

  ## Returns

  The Hilbert transform of the input signal (same length).

  ## Examples

      iex> signal = [1.0, 0.0, -1.0, 0.0]
      iex> {:ok, hilbert} = PrismaticBifurcation.Numerical.Hilbert.transform(signal)
      iex> length(hilbert) == length(signal)
      true

      iex> PrismaticBifurcation.Numerical.Hilbert.transform([1.0])
      {:error, :signal_too_short}

      iex> PrismaticBifurcation.Numerical.Hilbert.transform([])
      {:error, :signal_too_short}

  """
  @spec transform(signal()) :: {:ok, signal()} | {:error, term()}
  def transform(signal) when is_list(signal) do
    n = length(signal)

    if n < 2 do
      {:error, :signal_too_short}
    else
      case FFT.fft(signal) do
        {:ok, spectrum} ->
          # Apply Hilbert multiplier in frequency domain
          fft_size = length(spectrum)
          half = div(fft_size, 2)

          modified = spectrum
                     |> Enum.with_index()
                     |> Enum.map(fn {%{real: r, imaginary: i}, idx} ->
                       cond do
                         idx == 0 or idx == half ->
                           # DC and Nyquist: keep as is
                           %{real: r, imaginary: i}

                         idx < half ->
                           # Positive frequencies: multiply by -i
                           # -i * (r + i*im) = im - i*r
                           %{real: i, imaginary: -r}

                         true ->
                           # Negative frequencies: multiply by +i
                           # i * (r + i*im) = -im + i*r
                           %{real: -i, imaginary: r}
                       end
                     end)

          case FFT.ifft(modified) do
            {:ok, hilbert} ->
              # Take only the first n samples (in case of padding)
              {:ok, Enum.take(hilbert, n)}

            error ->
              error
          end

        error ->
          error
      end
    end
  end

  @doc """
  Compute the analytic signal: x(t) + i * H[x(t)].

  Returns complex-valued analytic signal from which instantaneous
  amplitude and phase can be extracted.

  ## Examples

      iex> signal = [1.0, 0.0, -1.0, 0.0]
      iex> {:ok, analytic} = PrismaticBifurcation.Numerical.Hilbert.analytic_signal(signal)
      iex> length(analytic) == length(signal)
      true

      iex> {:ok, analytic} = PrismaticBifurcation.Numerical.Hilbert.analytic_signal([1.0, 0.0, -1.0, 0.0])
      iex> [first | _] = analytic
      iex> Map.has_key?(first, :real) and Map.has_key?(first, :imaginary)
      true

  """
  @spec analytic_signal(signal()) :: {:ok, analytic_signal()} | {:error, term()}
  def analytic_signal(signal) do
    case transform(signal) do
      {:ok, hilbert} ->
        analytic = Enum.zip(signal, hilbert)
                   |> Enum.map(fn {x, h} ->
                     %{real: x, imaginary: h}
                   end)
        {:ok, analytic}

      error ->
        error
    end
  end

  # ============================================================================
  # Instantaneous Quantities
  # ============================================================================

  @doc """
  Extract instantaneous amplitude (envelope) from analytic signal.

  The amplitude is the magnitude of the complex analytic signal.

  ## Examples

      iex> analytic = [%{real: 3.0, imaginary: 4.0}, %{real: 0.0, imaginary: 1.0}]
      iex> amplitude = PrismaticBifurcation.Numerical.Hilbert.instantaneous_amplitude(analytic)
      iex> [amp1, amp2] = amplitude
      iex> abs(amp1 - 5.0) < 0.001 and abs(amp2 - 1.0) < 0.001
      true

      iex> PrismaticBifurcation.Numerical.Hilbert.instantaneous_amplitude([])
      []

  """
  @spec instantaneous_amplitude(analytic_signal()) :: signal()
  def instantaneous_amplitude(analytic) do
    Enum.map(analytic, fn %{real: r, imaginary: i} ->
      :math.sqrt(r * r + i * i)
    end)
  end

  @doc """
  Extract instantaneous phase from analytic signal.

  The phase is the argument (angle) of the complex analytic signal,
  returned in radians in the range [-π, π].

  ## Examples

      iex> analytic = [%{real: 1.0, imaginary: 0.0}, %{real: 0.0, imaginary: 1.0}]
      iex> phase = PrismaticBifurcation.Numerical.Hilbert.instantaneous_phase(analytic)
      iex> [p1, p2] = phase
      iex> abs(p1 - 0.0) < 0.001 and abs(p2 - :math.pi() / 2) < 0.001
      true

      iex> PrismaticBifurcation.Numerical.Hilbert.instantaneous_phase([])
      []

  """
  @spec instantaneous_phase(analytic_signal()) :: signal()
  def instantaneous_phase(analytic) do
    Enum.map(analytic, fn %{real: r, imaginary: i} ->
      :math.atan2(i, r)
    end)
  end

  @doc """
  Compute unwrapped phase (removes 2π discontinuities).

  Produces a continuous phase signal by adding/subtracting 2π
  at each discontinuity.

  ## Examples

      iex> phase = [0.0, 1.0, 2.0, 3.0]
      iex> unwrapped = PrismaticBifurcation.Numerical.Hilbert.unwrap_phase(phase)
      iex> length(unwrapped) == length(phase)
      true

      iex> PrismaticBifurcation.Numerical.Hilbert.unwrap_phase([])
      []

  """
  @spec unwrap_phase(signal()) :: signal()
  def unwrap_phase(phase) do
    phase
    |> Enum.reduce({[], nil}, fn current, {acc, prev} ->
      case prev do
        nil ->
          {[current], current}

        _ ->
          diff = current - prev
          adjusted = cond do
            diff > @pi -> current - 2 * @pi
            diff < -@pi -> current + 2 * @pi
            true -> current
          end

          # Keep accumulating adjustments
          offset = if acc == [], do: 0.0, else: List.last(acc) - prev
          {acc ++ [adjusted + offset], adjusted}
      end
    end)
    |> elem(0)
    |> then(fn
      [] -> phase
      unwrapped -> unwrapped
    end)
  end

  @doc """
  Compute instantaneous frequency from analytic signal.

  The instantaneous frequency is the derivative of the instantaneous phase,
  computed as the difference between consecutive phase values.

  ## Parameters

  - `analytic` - The analytic signal
  - `sample_rate` - Sampling rate in Hz (default: 1.0)

  ## Returns

  Instantaneous frequency signal (one sample shorter than input).
  """
  @spec instantaneous_frequency(analytic_signal(), float()) :: signal()
  def instantaneous_frequency(analytic, sample_rate \\ 1.0) do
    phase = instantaneous_phase(analytic)
    unwrapped = unwrap_phase(phase)

    unwrapped
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [p1, p2] ->
      (p2 - p1) * sample_rate / (2 * @pi)
    end)
  end

  # ============================================================================
  # Phase Analysis Utilities
  # ============================================================================

  @doc """
  Compute phase coherence between two signals.

  Phase coherence measures how consistent the phase relationship
  is between two signals over time.

  ## Returns

  A value between 0 (no coherence) and 1 (perfect coherence).

  ## Examples

      iex> signal1 = for i <- 0..31, do: :math.sin(2 * :math.pi() * 2 * i / 32)
      iex> signal2 = for i <- 0..31, do: :math.sin(2 * :math.pi() * 2 * i / 32)
      iex> {:ok, coherence} = PrismaticBifurcation.Numerical.Hilbert.phase_coherence(signal1, signal2)
      iex> coherence >= 0.0 and coherence <= 1.001
      true

  """
  @spec phase_coherence(signal(), signal()) :: {:ok, float()} | {:error, term()}
  def phase_coherence(signal1, signal2) do
    with {:ok, analytic1} <- analytic_signal(signal1),
         {:ok, analytic2} <- analytic_signal(signal2) do

      phase1 = instantaneous_phase(analytic1)
      phase2 = instantaneous_phase(analytic2)

      # Compute phase difference
      phase_diff = Enum.zip(phase1, phase2)
                   |> Enum.map(fn {p1, p2} -> p1 - p2 end)

      # Coherence is magnitude of mean complex exponential
      n = length(phase_diff)

      if n == 0 do
        {:ok, 0.0}
      else
        {sum_cos, sum_sin} = Enum.reduce(phase_diff, {0.0, 0.0}, fn pd, {sc, ss} ->
          {sc + :math.cos(pd), ss + :math.sin(pd)}
        end)

        coherence = :math.sqrt(sum_cos * sum_cos + sum_sin * sum_sin) / n
        {:ok, coherence}
      end
    end
  end

  @doc """
  Compute phase locking value (PLV) between signals.

  PLV quantifies the consistency of the phase difference between
  two signals, useful for detecting synchronization.

  ## Examples

      iex> signal1 = for i <- 0..31, do: :math.sin(2 * :math.pi() * 2 * i / 32)
      iex> signal2 = for i <- 0..31, do: :math.sin(2 * :math.pi() * 2 * i / 32)
      iex> {:ok, plv} = PrismaticBifurcation.Numerical.Hilbert.phase_locking_value(signal1, signal2)
      iex> plv >= 0.0
      true

  """
  @spec phase_locking_value(signal(), signal()) :: {:ok, float()} | {:error, term()}
  def phase_locking_value(signal1, signal2) do
    phase_coherence(signal1, signal2)
  end

  @doc """
  Detect phase slips (sudden phase jumps) in a signal.

  Returns indices and magnitudes of detected phase slips.

  ## Examples

      iex> slips = PrismaticBifurcation.Numerical.Hilbert.detect_phase_slips([1.0, 2.0, 3.0, 4.0])
      iex> is_list(slips)
      true

  """
  @spec detect_phase_slips(signal(), float()) :: [%{index: non_neg_integer(), magnitude: float(), direction: atom()}]
  def detect_phase_slips(signal, threshold \\ @pi / 2) do
    case analytic_signal(signal) do
      {:ok, analytic} ->
        phase = instantaneous_phase(analytic)

        phase
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.with_index()
        |> Enum.filter(fn {[p1, p2], _} ->
          diff = normalize_phase(p2 - p1)
          abs(diff) > threshold
        end)
        |> Enum.map(fn {[p1, p2], idx} ->
          diff = normalize_phase(p2 - p1)
          %{
            index: idx,
            magnitude: abs(diff),
            direction: if(diff > 0, do: :forward, else: :backward)
          }
        end)

      _ ->
        []
    end
  end

  @doc """
  Compute circular statistics for phase data.

  Returns circular mean, variance, and other phase statistics.

  ## Examples

      iex> stats = PrismaticBifurcation.Numerical.Hilbert.phase_statistics([0.0, 0.1, 0.2])
      iex> Map.has_key?(stats, :circular_mean)
      true

      iex> stats = PrismaticBifurcation.Numerical.Hilbert.phase_statistics([])
      iex> stats.circular_variance
      0.0

  """
  @spec phase_statistics(signal()) :: map()
  def phase_statistics(phase_signal) do
    n = length(phase_signal)

    if n == 0 do
      %{
        circular_mean: 0.0,
        circular_variance: 0.0,
        resultant_length: 0.0,
        kurtosis: 0.0
      }
    else
      # Compute resultant vector
      {sum_cos, sum_sin} = Enum.reduce(phase_signal, {0.0, 0.0}, fn p, {sc, ss} ->
        {sc + :math.cos(p), ss + :math.sin(p)}
      end)

      mean_cos = sum_cos / n
      mean_sin = sum_sin / n

      # Circular mean (direction of resultant)
      circular_mean = :math.atan2(mean_sin, mean_cos)

      # Resultant length (0 to 1, measure of concentration)
      resultant_length = :math.sqrt(mean_cos * mean_cos + mean_sin * mean_sin)

      # Circular variance (0 to 1)
      circular_variance = 1 - resultant_length

      # Circular kurtosis
      {sum_cos2, sum_sin2} = Enum.reduce(phase_signal, {0.0, 0.0}, fn p, {sc, ss} ->
        {sc + :math.cos(2 * p), ss + :math.sin(2 * p)}
      end)

      rho2 = :math.sqrt(sum_cos2 * sum_cos2 + sum_sin2 * sum_sin2) / n
      kurtosis = (rho2 * :math.cos(2 * circular_mean) - resultant_length * resultant_length) /
                 (1 - resultant_length)

      %{
        circular_mean: circular_mean,
        circular_variance: circular_variance,
        resultant_length: resultant_length,
        kurtosis: if(is_number(kurtosis) and not is_nan_or_inf(kurtosis), do: kurtosis, else: 0.0)
      }
    end
  end

  # ============================================================================
  # Amplitude Modulation Analysis
  # ============================================================================

  @doc """
  Analyze amplitude modulation in a signal.

  Returns the modulation envelope and modulation index.

  ## Examples

      iex> signal = for i <- 0..63, do: :math.sin(2 * :math.pi() * 5 * i / 64)
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Hilbert.amplitude_modulation(signal)
      iex> Map.has_key?(result, :envelope) and Map.has_key?(result, :modulation_index)
      true

  """
  @spec amplitude_modulation(signal()) :: {:ok, map()} | {:error, term()}
  def amplitude_modulation(signal) do
    case analytic_signal(signal) do
      {:ok, analytic} ->
        envelope = instantaneous_amplitude(analytic)

        # Compute modulation statistics
        mean_amp = Enum.sum(envelope) / length(envelope)
        max_amp = Enum.max(envelope)
        min_amp = Enum.min(envelope)

        modulation_index = if mean_amp > @epsilon do
          (max_amp - min_amp) / (2 * mean_amp)
        else
          0.0
        end

        # Compute envelope spectrum for modulation frequency
        case FFT.power_spectrum(envelope) do
          {:ok, envelope_spectrum} ->
            # Find dominant modulation frequency (skip DC)
            peaks = FFT.find_peaks(Enum.drop(envelope_spectrum, 1), 0.1)
            modulation_frequency = case peaks do
              [{idx, _} | _] -> (idx + 1) / length(envelope_spectrum)
              _ -> 0.0
            end

            {:ok, %{
              envelope: envelope,
              mean_amplitude: mean_amp,
              max_amplitude: max_amp,
              min_amplitude: min_amp,
              modulation_index: modulation_index,
              modulation_frequency: modulation_frequency
            }}

          _ ->
            {:ok, %{
              envelope: envelope,
              mean_amplitude: mean_amp,
              max_amplitude: max_amp,
              min_amplitude: min_amp,
              modulation_index: modulation_index,
              modulation_frequency: 0.0
            }}
        end

      error ->
        error
    end
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @spec normalize_phase(float()) :: float()
  defp normalize_phase(phase) do
    # Wrap to [-π, π]
    phase = :math.fmod(phase + @pi, 2 * @pi)
    if phase < 0, do: phase + @pi, else: phase - @pi
  end

  @spec is_nan_or_inf(float()) :: boolean()
  defp is_nan_or_inf(x) when is_float(x) do
    # IEEE 754: NaN != NaN (so x != x means NaN)
    # For infinity check, use the property that 1/0.0 = infinity
    x != x or (x != 0.0 and x == x * 2.0)
  end
  defp is_nan_or_inf(_), do: false
end
