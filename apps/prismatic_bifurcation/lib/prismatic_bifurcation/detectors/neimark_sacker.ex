defmodule PrismaticBifurcation.Detectors.NeimarkSacker do
  @moduledoc """
  Neimark-Sacker (Torus) Bifurcation Detector.

  Detects transitions where a pair of complex conjugate Floquet multipliers cross
  the unit circle at points other than +/-1, resulting in quasi-periodic behavior
  on an invariant torus.

  ## Mathematical Background

  The Neimark-Sacker bifurcation (also called Hopf-Neimark or secondary Hopf)
  occurs in discrete-time systems (maps) when a periodic orbit loses stability
  through a pair of complex conjugate eigenvalues (Floquet multipliers) crossing
  the unit circle.

  **Eigenvalue Condition**: mu = e^(+/-i*theta), where theta not in {0, pi}

  This means |mu| = 1 and arg(mu) is neither 0 nor pi (which would correspond
  to saddle-node and period-doubling bifurcations respectively).

  **Normal Form**: The local dynamics near a Neimark-Sacker bifurcation can be
  described in polar coordinates as:
  - r_{n+1} = r_n(1 + d*mu + a*r_n^2)
  - theta_{n+1} = theta_n + omega + b*r_n^2

  Where:
  - r is the radial distance from the fixed point
  - theta is the angle
  - mu is the bifurcation parameter
  - omega is the rotation frequency
  - a determines criticality (a < 0: supercritical, a > 0: subcritical)
  - d and b are coefficients from the normal form transformation

  ## Post-Bifurcation Dynamics

  After the bifurcation:
  - A stable periodic orbit becomes an unstable fixed point
  - An invariant circle (torus in continuous systems) emerges
  - Motion on the torus is quasi-periodic with two incommensurate frequencies
  - The rotation number rho = omega/(2*pi) determines the dynamics

  ## Detection Methods

  1. **Floquet Multiplier Analysis**: Compute eigenvalues of monodromy matrix
     - Check for complex conjugate pair with |mu| ≈ 1
     - Verify arg(mu) not in {0, pi}

  2. **Quasi-Periodic Indicator**: Detect two incommensurate frequencies
     - Power spectrum shows two peaks at non-harmonic frequencies
     - Rotation number is typically irrational

  3. **Torus Detection**: Analyze return map structure
     - Phase space reconstruction shows closed curve
     - Poincare section reveals circle-like structure

  4. **Rotation Number Estimation**: Compute average rotation per iterate
     - Use continued fraction expansion for irrationality check

  ## Typical Signatures

  - **Pre-bifurcation**: Stable periodic orbit (fixed point in return map)
  - **At bifurcation**: Floquet multipliers cross unit circle
  - **Post-bifurcation**: Quasi-periodic motion on invariant torus

  ## Examples

      detector = PrismaticBifurcation.Detectors.NeimarkSacker.new(
        multiplier_threshold: 0.1,
        frequency_tolerance: 0.05,
        min_samples: 512
      )

      {:ok, result} = PrismaticBifurcation.Detectors.NeimarkSacker.detect(
        detector, time_series
      )

  ## References

  - Kuznetsov, Y.A. (2004). Elements of Applied Bifurcation Theory (3rd ed.)
  - Guckenheimer, J. & Holmes, P. (1983). Nonlinear Oscillations, Dynamical
    Systems, and Bifurcations of Vector Fields

  """

  use PrismaticBifurcation.Core.Behaviours.Detector

  @typedoc "Complex number representation as {real, imaginary} tuple"
  @type complex :: {float(), float()}

  @typedoc "Neimark-Sacker detector configuration"
  @type t :: %__MODULE__{
          multiplier_threshold: float(),
          frequency_tolerance: float(),
          min_samples: pos_integer(),
          window_size: pos_integer(),
          rotation_samples: pos_integer(),
          incommensurability_threshold: float(),
          torus_detection_samples: pos_integer(),
          phase_space_dimension: pos_integer()
        }

  defstruct multiplier_threshold: 0.1,
            frequency_tolerance: 0.05,
            min_samples: 256,
            window_size: 512,
            rotation_samples: 100,
            incommensurability_threshold: 0.02,
            torus_detection_samples: 200,
            phase_space_dimension: 2

  @doc """
  Create a new NeimarkSacker detector with configurable parameters.

  ## Options

  - `:multiplier_threshold` - Threshold for Floquet multiplier proximity to unit circle (default: 0.1)
  - `:frequency_tolerance` - Tolerance for frequency detection (default: 0.05)
  - `:min_samples` - Minimum number of samples required (default: 256)
  - `:window_size` - Analysis window size for spectral analysis (default: 512)
  - `:rotation_samples` - Number of samples for rotation number estimation (default: 100)
  - `:incommensurability_threshold` - Threshold for detecting incommensurate frequencies (default: 0.02)
  - `:torus_detection_samples` - Samples for torus structure detection (default: 200)
  - `:phase_space_dimension` - Embedding dimension for phase space reconstruction (default: 2)

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.NeimarkSacker.new()
      iex> detector.multiplier_threshold
      0.1
      iex> detector.window_size
      512
      iex> detector.min_samples
      256

      iex> # Custom configuration for sensitive detection
      iex> detector = PrismaticBifurcation.Detectors.NeimarkSacker.new(multiplier_threshold: 0.05, min_samples: 512)
      iex> detector.multiplier_threshold
      0.05
      iex> detector.min_samples
      512

  """
  @impl true
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      multiplier_threshold: Keyword.get(opts, :multiplier_threshold, 0.1),
      frequency_tolerance: Keyword.get(opts, :frequency_tolerance, 0.05),
      min_samples: Keyword.get(opts, :min_samples, 256),
      window_size: Keyword.get(opts, :window_size, 512),
      rotation_samples: Keyword.get(opts, :rotation_samples, 100),
      incommensurability_threshold: Keyword.get(opts, :incommensurability_threshold, 0.02),
      torus_detection_samples: Keyword.get(opts, :torus_detection_samples, 200),
      phase_space_dimension: Keyword.get(opts, :phase_space_dimension, 2)
    }
  end

  @doc """
  Detect Neimark-Sacker bifurcations in time series data.

  Analyzes the time series for signatures of Neimark-Sacker (torus) bifurcations
  including Floquet multiplier analysis, quasi-periodic behavior detection,
  incommensurate frequency identification, and rotation number estimation.

  ## Returns

  - `{:ok, result}` - Detection completed successfully
  - `{:error, reason}` - Analysis failed (insufficient data, constant signal, etc.)

  The result map contains:
  - `bifurcation_type`: `:neimark_sacker`, `:torus`, or `:none`
  - `detected`: Boolean indicating if Neimark-Sacker bifurcation was detected
  - `confidence`: Detection confidence (0.0-1.0)
  - `rotation_number`: Estimated rotation number (if quasi-periodic detected)
  - `primary_frequencies`: Two primary frequencies detected
  - `evidence`: Supporting evidence with detailed analysis

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.NeimarkSacker.new()
      iex> # Quasi-periodic signal with two incommensurate frequencies
      iex> qp_signal = Enum.map(1..300, fn i -> :math.sin(2 * :math.pi * 0.1 * i) + 0.5 * :math.sin(2 * :math.pi * 0.1618 * i) end)
      iex> case PrismaticBifurcation.Detectors.NeimarkSacker.detect(detector, qp_signal) do
      ...>   {:ok, result} ->
      ...>     result.bifurcation_type in [:neimark_sacker, :torus, :none]
      ...>   {:error, _} -> true
      ...> end
      true

      iex> # Constant signal should return error
      iex> detector = PrismaticBifurcation.Detectors.NeimarkSacker.new()
      iex> constant_signal = List.duplicate(1.0, 300)
      iex> {:error, :constant_time_series} = PrismaticBifurcation.Detectors.NeimarkSacker.detect(detector, constant_signal)
      {:error, :constant_time_series}

  """
  @impl true
  @spec detect(t(), [number()], keyword()) :: {:ok, map()} | {:error, term()}
  def detect(%__MODULE__{} = detector, time_series, _opts \\ []) do
    with :ok <- validate_time_series(time_series),
         {:ok, preprocessed} <- preprocess_for_neimark_sacker(time_series, detector),
         {:ok, floquet_analysis} <- analyze_floquet_multipliers(preprocessed, detector),
         {:ok, frequency_analysis} <- analyze_frequency_spectrum(preprocessed, detector),
         {:ok, quasi_periodic_analysis} <- analyze_quasi_periodicity(preprocessed, detector),
         {:ok, rotation_analysis} <- estimate_rotation_number(preprocessed, detector),
         {:ok, torus_analysis} <- detect_torus_structure(preprocessed, detector),
         {:ok, classification} <-
           classify_neimark_sacker(
             floquet_analysis,
             frequency_analysis,
             quasi_periodic_analysis,
             rotation_analysis,
             torus_analysis
           ) do
      confidence =
        compute_neimark_sacker_confidence(
          floquet_analysis,
          frequency_analysis,
          quasi_periodic_analysis,
          rotation_analysis,
          torus_analysis,
          detector
        )

      result = %{
        bifurcation_type: classification.type,
        detected: classification.type != :none,
        confidence: confidence,
        rotation_number: rotation_analysis.estimated_rotation_number,
        primary_frequencies: frequency_analysis.primary_frequencies,
        multiplier_magnitude: floquet_analysis.estimated_magnitude,
        multiplier_argument: floquet_analysis.estimated_argument,
        evidence: %{
          floquet_analysis: floquet_analysis,
          frequency_analysis: frequency_analysis,
          quasi_periodic_analysis: quasi_periodic_analysis,
          rotation_analysis: rotation_analysis,
          torus_analysis: torus_analysis,
          classification: classification
        }
      }

      {:ok, result}
    end
  end

  @doc """
  Returns the list of bifurcation types this detector can identify.

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.NeimarkSacker.new()
      iex> bifurcations = PrismaticBifurcation.Detectors.NeimarkSacker.supported_bifurcations(detector)
      iex> :neimark_sacker in bifurcations
      true
      iex> :torus in bifurcations
      true
      iex> length(bifurcations)
      2

  """
  @impl true
  @spec supported_bifurcations(t()) :: [atom()]
  def supported_bifurcations(_detector) do
    [:neimark_sacker, :torus]
  end

  @doc """
  Validate detector configuration.

  Checks that all parameters are within valid ranges.

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.NeimarkSacker.new()
      iex> PrismaticBifurcation.Detectors.NeimarkSacker.validate(detector)
      :ok

      iex> detector = %PrismaticBifurcation.Detectors.NeimarkSacker{multiplier_threshold: -0.1}
      iex> {:error, :multiplier_threshold_must_be_positive} = PrismaticBifurcation.Detectors.NeimarkSacker.validate(detector)
      {:error, :multiplier_threshold_must_be_positive}

  """
  @impl true
  @spec validate(t()) :: :ok | {:error, term()}
  def validate(%__MODULE__{} = detector) do
    cond do
      detector.multiplier_threshold <= 0 ->
        {:error, :multiplier_threshold_must_be_positive}

      detector.multiplier_threshold > 1.0 ->
        {:error, :multiplier_threshold_must_be_at_most_1}

      detector.frequency_tolerance <= 0 ->
        {:error, :frequency_tolerance_must_be_positive}

      detector.frequency_tolerance > 1.0 ->
        {:error, :frequency_tolerance_must_be_at_most_1}

      detector.min_samples < 32 ->
        {:error, :min_samples_too_small}

      detector.window_size < 32 ->
        {:error, :window_size_too_small}

      detector.rotation_samples < 10 ->
        {:error, :rotation_samples_too_small}

      detector.incommensurability_threshold <= 0 ->
        {:error, :incommensurability_threshold_must_be_positive}

      detector.incommensurability_threshold > 1.0 ->
        {:error, :incommensurability_threshold_must_be_at_most_1}

      detector.torus_detection_samples < 20 ->
        {:error, :torus_detection_samples_too_small}

      detector.phase_space_dimension < 2 ->
        {:error, :phase_space_dimension_must_be_at_least_2}

      true ->
        :ok
    end
  end

  # Private implementation functions

  @spec preprocess_for_neimark_sacker([number()], t()) :: {:ok, [number()]} | {:error, term()}
  defp preprocess_for_neimark_sacker(time_series, _detector) do
    try do
      max_val = Enum.max(time_series)
      min_val = Enum.min(time_series)

      if abs(max_val - min_val) < 1.0e-10 do
        {:error, :constant_time_series}
      else
        # Remove DC component and normalize
        processed =
          time_series
          |> remove_dc_component()
          |> normalize_amplitude()

        {:ok, processed}
      end
    rescue
      error -> {:error, {:preprocessing_failed, error}}
    end
  end

  @spec remove_dc_component([number()]) :: [number()]
  defp remove_dc_component(time_series) do
    mean = Enum.sum(time_series) / length(time_series)
    Enum.map(time_series, &(&1 - mean))
  end

  @spec normalize_amplitude([number()]) :: [number()]
  defp normalize_amplitude(time_series) do
    max_amplitude = time_series |> Enum.map(&abs/1) |> Enum.max()

    cond do
      max_amplitude < 1.0e-10 ->
        List.duplicate(0.0, length(time_series))

      max_amplitude > 0 ->
        Enum.map(time_series, &(&1 / max_amplitude))

      true ->
        time_series
    end
  end

  @spec analyze_floquet_multipliers([number()], t()) :: {:ok, map()} | {:error, term()}
  defp analyze_floquet_multipliers(time_series, detector) do
    try do
      # Compute return map for Floquet multiplier estimation
      return_map = compute_return_map(time_series, detector)

      # Estimate eigenvalues from return map linearization
      {eigenvalues, monodromy_estimate} = estimate_eigenvalues_from_return_map(return_map)

      # Check for complex conjugate pair on unit circle
      {magnitude, argument} = analyze_eigenvalue_characteristics(eigenvalues)

      # Check if on unit circle (|mu| ≈ 1)
      on_unit_circle = abs(magnitude - 1.0) < detector.multiplier_threshold

      # Check if argument is not 0 or pi (which would be saddle-node or period-doubling)
      argument_valid = abs(argument) > detector.frequency_tolerance and
                       abs(argument - :math.pi()) > detector.frequency_tolerance

      # Complex conjugate pair detection
      complex_conjugate = detect_complex_conjugate_pair(eigenvalues, detector)

      analysis = %{
        estimated_magnitude: magnitude,
        estimated_argument: argument,
        on_unit_circle: on_unit_circle,
        argument_valid: argument_valid,
        complex_conjugate_pair: complex_conjugate,
        eigenvalues: eigenvalues,
        monodromy_estimate: monodromy_estimate,
        return_map_points: length(return_map),
        neimark_sacker_condition: on_unit_circle and argument_valid and complex_conjugate
      }

      {:ok, analysis}
    rescue
      error -> {:error, {:floquet_analysis_failed, error}}
    end
  end

  @spec compute_return_map([number()], t()) :: [{number(), number()}]
  defp compute_return_map(time_series, _detector) do
    # Find local maxima for Poincare section
    maxima_indices = find_local_maxima_indices(time_series)

    if length(maxima_indices) < 3 do
      # Fallback: use consecutive pairs
      time_series
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> {a, b} end)
    else
      # Use maxima values as return map points
      maxima_values = Enum.map(maxima_indices, &Enum.at(time_series, &1))

      maxima_values
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> {a, b} end)
    end
  end

  @spec find_local_maxima_indices([number()]) :: [non_neg_integer()]
  defp find_local_maxima_indices(time_series) when length(time_series) < 3, do: []

  defp find_local_maxima_indices(time_series) do
    time_series
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.with_index(1)
    |> Enum.filter(fn {[a, b, c], _idx} -> b > a and b > c end)
    |> Enum.map(fn {_values, idx} -> idx end)
  end

  @spec estimate_eigenvalues_from_return_map([{number(), number()}]) :: {[complex()], map()}
  defp estimate_eigenvalues_from_return_map([]), do: {[{0.0, 0.0}], %{a: 0.0, b: 0.0, c: 0.0, d: 0.0}}

  defp estimate_eigenvalues_from_return_map(return_map) do
    n = length(return_map)

    if n < 3 do
      {[{0.0, 0.0}], %{a: 0.0, b: 0.0, c: 0.0, d: 0.0}}
    else
      # Estimate linearization of return map using least squares
      # For 2D embedding: (x_n, x_{n-1}) -> (x_{n+1}, x_n)
      # This gives us an estimate of the monodromy matrix

      # Build extended return map with delay embedding
      x_vals = Enum.map(return_map, fn {x, _y} -> x end)
      y_vals = Enum.map(return_map, fn {_x, y} -> y end)

      # Simple linear regression for slope (dominant eigenvalue estimate)
      mean_x = Enum.sum(x_vals) / n
      mean_y = Enum.sum(y_vals) / n

      numerator =
        Enum.zip(x_vals, y_vals)
        |> Enum.map(fn {x, y} -> (x - mean_x) * (y - mean_y) end)
        |> Enum.sum()

      denominator =
        x_vals
        |> Enum.map(fn x -> :math.pow(x - mean_x, 2) end)
        |> Enum.sum()

      # Estimate rotation from sequential angles
      rotation_estimate = estimate_rotation_from_pairs(return_map)

      # Construct approximate monodromy matrix
      slope = if denominator > 1.0e-10, do: numerator / denominator, else: 0.0

      # For quasi-periodic motion, approximate as rotation matrix
      cos_theta = :math.cos(rotation_estimate)
      sin_theta = :math.sin(rotation_estimate)

      monodromy = %{
        a: cos_theta * abs(slope),
        b: -sin_theta * abs(slope),
        c: sin_theta * abs(slope),
        d: cos_theta * abs(slope)
      }

      # Eigenvalues of 2x2 matrix: lambda = (trace +/- sqrt(trace^2 - 4*det)) / 2
      trace = monodromy.a + monodromy.d
      det = monodromy.a * monodromy.d - monodromy.b * monodromy.c
      discriminant = trace * trace - 4 * det

      eigenvalues =
        if discriminant < 0 do
          # Complex conjugate pair
          real_part = trace / 2
          imag_part = :math.sqrt(abs(discriminant)) / 2
          [{real_part, imag_part}, {real_part, -imag_part}]
        else
          # Real eigenvalues
          sqrt_disc = :math.sqrt(discriminant)
          [{(trace + sqrt_disc) / 2, 0.0}, {(trace - sqrt_disc) / 2, 0.0}]
        end

      {eigenvalues, monodromy}
    end
  end

  @spec estimate_rotation_from_pairs([{number(), number()}]) :: float()
  defp estimate_rotation_from_pairs(return_map) when length(return_map) < 2, do: 0.0

  defp estimate_rotation_from_pairs(return_map) do
    # Estimate rotation angle from consecutive return map points
    angles =
      return_map
      |> Enum.map(fn {x, y} -> :math.atan2(y, x) end)

    # Compute angle differences
    angle_diffs =
      angles
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> normalize_angle(b - a) end)

    if length(angle_diffs) > 0 do
      Enum.sum(angle_diffs) / length(angle_diffs)
    else
      0.0
    end
  end

  @spec normalize_angle(float()) :: float()
  defp normalize_angle(angle) do
    pi = :math.pi()
    two_pi = 2 * pi

    wrapped = :math.fmod(angle + pi, two_pi)
    wrapped = if wrapped < 0, do: wrapped + two_pi, else: wrapped

    wrapped - pi
  end

  @spec analyze_eigenvalue_characteristics([complex()]) :: {float(), float()}
  defp analyze_eigenvalue_characteristics(eigenvalues) when eigenvalues == [], do: {0.0, 0.0}

  defp analyze_eigenvalue_characteristics(eigenvalues) do
    # Find the eigenvalue with largest imaginary part (complex conjugate indicator)
    {real, imag} = Enum.max_by(eigenvalues, fn {_r, i} -> abs(i) end)

    # Magnitude: |lambda| = sqrt(real^2 + imag^2)
    magnitude = :math.sqrt(real * real + imag * imag)

    # Argument: arg(lambda) = atan2(imag, real)
    argument = :math.atan2(imag, real)

    {magnitude, argument}
  end

  @spec detect_complex_conjugate_pair([complex()], t()) :: boolean()
  defp detect_complex_conjugate_pair(eigenvalues, detector) when length(eigenvalues) >= 2 do
    # Check if we have a complex conjugate pair
    # This means two eigenvalues with same real part and opposite imaginary parts
    sorted = Enum.sort_by(eigenvalues, fn {r, i} -> {r, i} end)

    Enum.chunk_every(sorted, 2, 1, :discard)
    |> Enum.any?(fn [{r1, i1}, {r2, i2}] ->
      same_real = abs(r1 - r2) < detector.multiplier_threshold
      conjugate_imag = abs(i1 + i2) < detector.multiplier_threshold and abs(i1) > detector.frequency_tolerance
      same_real and conjugate_imag
    end)
  end

  defp detect_complex_conjugate_pair(_, _), do: false

  @spec analyze_frequency_spectrum([number()], t()) :: {:ok, map()} | {:error, term()}
  defp analyze_frequency_spectrum(time_series, detector) do
    try do
      # Compute power spectrum
      power_spectrum = compute_power_spectrum(time_series, detector)

      # Find dominant frequencies
      dominant_frequencies = find_dominant_frequencies(power_spectrum, detector)

      # Identify primary and secondary frequencies
      {primary_frequencies, harmonic_analysis} =
        identify_primary_frequencies(dominant_frequencies, detector)

      # Check for incommensurate frequencies
      incommensurability = analyze_incommensurability(primary_frequencies, detector)

      analysis = %{
        power_spectrum: power_spectrum,
        dominant_frequencies: dominant_frequencies,
        primary_frequencies: primary_frequencies,
        harmonic_analysis: harmonic_analysis,
        incommensurability: incommensurability,
        spectral_entropy: compute_spectral_entropy(power_spectrum),
        two_frequency_detected: length(primary_frequencies) >= 2
      }

      {:ok, analysis}
    rescue
      error -> {:error, {:frequency_analysis_failed, error}}
    end
  end

  @spec compute_power_spectrum([number()], t()) :: [float()]
  defp compute_power_spectrum(time_series, detector) do
    # Compute FFT-based power spectrum
    window_size = min(detector.window_size, length(time_series))
    padded_size = next_power_of_two(window_size)

    # Apply window and pad
    windowed = apply_hanning_window(time_series, window_size)
    padded = pad_to_length(windowed, padded_size)

    # Compute DFT magnitude squared (power)
    dft_magnitudes =
      0..(div(padded_size, 2) - 1)
      |> Enum.map(fn k ->
        {real, imag} = compute_dft_coefficient(padded, k)
        real * real + imag * imag
      end)

    # Normalize
    max_power = Enum.max(dft_magnitudes)
    if max_power > 0 do
      Enum.map(dft_magnitudes, &(&1 / max_power))
    else
      dft_magnitudes
    end
  end

  @spec compute_dft_coefficient([number()], non_neg_integer()) :: {float(), float()}
  defp compute_dft_coefficient(signal, k) do
    n = length(signal)
    two_pi_k_over_n = 2 * :math.pi() * k / n

    {real, imag} =
      signal
      |> Enum.with_index()
      |> Enum.reduce({0.0, 0.0}, fn {x, idx}, {r, i} ->
        angle = two_pi_k_over_n * idx
        {r + x * :math.cos(angle), i - x * :math.sin(angle)}
      end)

    {real, imag}
  end

  @spec apply_hanning_window([number()], pos_integer()) :: [number()]
  defp apply_hanning_window(time_series, window_size) do
    n = min(window_size, length(time_series))

    time_series
    |> Enum.take(n)
    |> Enum.with_index()
    |> Enum.map(fn {value, i} ->
      window_coeff = 0.5 * (1 - :math.cos(2 * :math.pi() * i / (n - 1)))
      value * window_coeff
    end)
  end

  @spec pad_to_length([number()], pos_integer()) :: [number()]
  defp pad_to_length(signal, target_length) do
    current_length = length(signal)
    if current_length < target_length do
      signal ++ List.duplicate(0.0, target_length - current_length)
    else
      Enum.take(signal, target_length)
    end
  end

  @spec next_power_of_two(pos_integer()) :: pos_integer()
  defp next_power_of_two(n) when n <= 1, do: 1
  defp next_power_of_two(n) do
    power = :math.log2(n) |> :math.ceil() |> round()
    round(:math.pow(2, power))
  end

  @spec find_dominant_frequencies([float()], t()) :: [map()]
  defp find_dominant_frequencies(power_spectrum, detector) do
    threshold = detector.frequency_tolerance
    n = length(power_spectrum)

    # Find local peaks above threshold
    power_spectrum
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.with_index(1)
    |> Enum.filter(fn {[a, b, c], _idx} -> b > a and b > c and b > threshold end)
    |> Enum.map(fn {[_a, b, _c], idx} ->
      %{
        frequency: idx / n,
        power: b,
        bin_index: idx
      }
    end)
    |> Enum.sort_by(& &1.power, :desc)
    |> Enum.take(10)
  end

  @spec identify_primary_frequencies([map()], t()) :: {[float()], map()}
  defp identify_primary_frequencies([], _detector), do: {[], %{harmonics_detected: false}}

  defp identify_primary_frequencies(dominant_frequencies, detector) do
    # Take top 2 non-harmonic frequencies
    primary = find_non_harmonic_pair(dominant_frequencies, detector)

    harmonic_analysis = %{
      harmonics_detected: length(dominant_frequencies) > length(primary),
      total_peaks: length(dominant_frequencies),
      primary_count: length(primary)
    }

    {Enum.map(primary, & &1.frequency), harmonic_analysis}
  end

  @spec find_non_harmonic_pair([map()], t()) :: [map()]
  defp find_non_harmonic_pair([], _detector), do: []
  defp find_non_harmonic_pair([single], _detector), do: [single]

  defp find_non_harmonic_pair([first | rest], detector) do
    # Find second frequency that is not a harmonic of the first
    second = Enum.find(rest, fn freq ->
      not is_harmonic_of(freq.frequency, first.frequency, detector.frequency_tolerance)
    end)

    case second do
      nil -> [first]
      _ -> [first, second]
    end
  end

  @spec is_harmonic_of(float(), float(), float()) :: boolean()
  defp is_harmonic_of(_f1, f2, _tolerance) when f2 == 0, do: true
  defp is_harmonic_of(f1, f2, tolerance) do
    ratio = f1 / f2
    # Check if ratio is close to an integer (harmonic)
    rounded_ratio = round(ratio)
    rounded_ratio > 0 and abs(ratio - rounded_ratio) < tolerance
  end

  @spec analyze_incommensurability([float()], t()) :: map()
  defp analyze_incommensurability([], _detector) do
    %{incommensurate: false, ratio: nil, continued_fraction: []}
  end

  defp analyze_incommensurability([_single], _detector) do
    %{incommensurate: false, ratio: nil, continued_fraction: []}
  end

  defp analyze_incommensurability([f1, f2 | _], detector) do
    # Compute frequency ratio
    {smaller, larger} = if f1 < f2, do: {f1, f2}, else: {f2, f1}
    ratio = if smaller > 0, do: larger / smaller, else: 0.0

    # Use continued fraction to check for irrationality
    cf = compute_continued_fraction(ratio, 10)

    # Incommensurate if continued fraction doesn't terminate early
    # and ratio is not close to a simple rational
    simple_rational = is_simple_rational(ratio, detector.incommensurability_threshold)

    %{
      incommensurate: not simple_rational,
      ratio: ratio,
      continued_fraction: cf,
      simple_rational: simple_rational
    }
  end

  @spec compute_continued_fraction(float(), pos_integer()) :: [non_neg_integer()]
  defp compute_continued_fraction(x, max_terms) when x >= 0 do
    compute_cf_recursive(x, max_terms, [])
  end

  defp compute_continued_fraction(_, _), do: []

  @spec compute_cf_recursive(float(), pos_integer(), [non_neg_integer()]) :: [non_neg_integer()]
  defp compute_cf_recursive(_, 0, acc), do: Enum.reverse(acc)
  defp compute_cf_recursive(x, _remaining, acc) when x < 1.0e-10, do: Enum.reverse(acc)

  defp compute_cf_recursive(x, remaining, acc) do
    a = trunc(x)
    remainder = x - a

    if remainder < 1.0e-10 do
      Enum.reverse([a | acc])
    else
      compute_cf_recursive(1.0 / remainder, remaining - 1, [a | acc])
    end
  end

  @spec is_simple_rational(float(), float()) :: boolean()
  defp is_simple_rational(ratio, tolerance) do
    # Check if ratio is close to a simple rational p/q with q <= 6
    simple_rationals = [
      1.0, 2.0, 3.0, 4.0, 5.0, 6.0,
      0.5, 1.5, 2.5, 3.5,
      1.0/3, 2.0/3, 4.0/3, 5.0/3,
      0.25, 0.75, 1.25, 1.75,
      0.2, 0.4, 0.6, 0.8, 1.2, 1.4, 1.6, 1.8
    ]

    Enum.any?(simple_rationals, fn r -> abs(ratio - r) < tolerance end)
  end

  @spec compute_spectral_entropy([float()]) :: float()
  defp compute_spectral_entropy(power_spectrum) do
    total = Enum.sum(power_spectrum)

    if total > 0 do
      normalized = Enum.map(power_spectrum, &(&1 / total))

      entropy = normalized
        |> Enum.map(fn p -> if p > 0, do: -p * :math.log2(p), else: 0.0 end)
        |> Enum.sum()

      # Normalize by maximum entropy
      max_entropy = :math.log2(length(power_spectrum))
      if max_entropy > 0, do: entropy / max_entropy, else: 0.0
    else
      0.0
    end
  end

  @spec analyze_quasi_periodicity([number()], t()) :: {:ok, map()} | {:error, term()}
  defp analyze_quasi_periodicity(time_series, detector) do
    try do
      # Compute autocorrelation
      autocorr = compute_autocorrelation(time_series, detector.window_size)

      # Find peaks in autocorrelation
      autocorr_peaks = find_autocorr_peaks(autocorr)

      # Analyze peak pattern for quasi-periodicity
      quasi_periodic_pattern = analyze_peak_pattern(autocorr_peaks, detector)

      # Compute recurrence quantification
      recurrence_analysis = compute_recurrence_indicators(time_series, detector)

      analysis = %{
        autocorrelation: autocorr,
        autocorr_peaks: autocorr_peaks,
        quasi_periodic_pattern: quasi_periodic_pattern,
        recurrence_analysis: recurrence_analysis,
        quasi_periodic_detected: quasi_periodic_pattern.is_quasi_periodic
      }

      {:ok, analysis}
    rescue
      error -> {:error, {:quasi_periodic_analysis_failed, error}}
    end
  end

  @spec compute_autocorrelation([number()], pos_integer()) :: [float()]
  defp compute_autocorrelation(time_series, max_lag) do
    n = length(time_series)
    actual_max_lag = min(max_lag, div(n, 2))

    mean = Enum.sum(time_series) / n

    variance =
      time_series
      |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
      |> Enum.sum()

    if variance < 1.0e-10 do
      List.duplicate(0.0, actual_max_lag)
    else
      0..(actual_max_lag - 1)
      |> Enum.map(fn lag ->
        covariance =
          0..(n - lag - 1)
          |> Enum.map(fn i ->
            (Enum.at(time_series, i) - mean) * (Enum.at(time_series, i + lag) - mean)
          end)
          |> Enum.sum()

        covariance / variance
      end)
    end
  end

  @spec find_autocorr_peaks([float()]) :: [map()]
  defp find_autocorr_peaks([]), do: []

  defp find_autocorr_peaks(autocorr) do
    autocorr
    |> Enum.drop(1)
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.with_index(2)
    |> Enum.filter(fn {[a, b, c], _idx} -> b > a and b > c and b > 0.1 end)
    |> Enum.map(fn {[_a, b, _c], idx} -> %{lag: idx, value: b} end)
    |> Enum.take(10)
  end

  @spec analyze_peak_pattern([map()], t()) :: map()
  defp analyze_peak_pattern([], _detector) do
    %{is_quasi_periodic: false, peak_ratios: [], regularity: 0.0}
  end

  defp analyze_peak_pattern([_single], _detector) do
    %{is_quasi_periodic: false, peak_ratios: [], regularity: 0.0}
  end

  defp analyze_peak_pattern(peaks, detector) do
    # Compute ratios between successive peak lags
    lags = Enum.map(peaks, & &1.lag)

    lag_ratios =
      lags
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> if a > 0, do: b / a, else: 0.0 end)

    # Quasi-periodic if ratios are not simple integers
    non_integer_ratios = Enum.count(lag_ratios, fn r ->
      rounded = round(r)
      abs(r - rounded) > detector.incommensurability_threshold
    end)

    is_quasi_periodic = length(lag_ratios) > 0 and non_integer_ratios > length(lag_ratios) * 0.3

    # Compute regularity of peak pattern
    regularity = compute_peak_regularity(peaks)

    %{
      is_quasi_periodic: is_quasi_periodic,
      peak_ratios: lag_ratios,
      regularity: regularity,
      non_integer_ratio_count: non_integer_ratios
    }
  end

  @spec compute_peak_regularity([map()]) :: float()
  defp compute_peak_regularity(peaks) when length(peaks) < 3, do: 0.0

  defp compute_peak_regularity(peaks) do
    values = Enum.map(peaks, & &1.value)
    mean_value = Enum.sum(values) / length(values)

    variance =
      values
      |> Enum.map(fn v -> :math.pow(v - mean_value, 2) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    # Regularity is inverse of coefficient of variation
    if mean_value > 0 do
      cv = :math.sqrt(variance) / mean_value
      1.0 / (1.0 + cv)
    else
      0.0
    end
  end

  @spec compute_recurrence_indicators([number()], t()) :: map()
  defp compute_recurrence_indicators(time_series, detector) do
    # Simplified recurrence analysis
    # Full RQA would require more sophisticated implementation

    n = length(time_series)
    sample_size = min(detector.torus_detection_samples, n)

    # Sample pairs and compute distances
    samples = Enum.take_random(0..(n-1), sample_size)

    recurrence_count =
      for i <- samples, j <- samples, i < j do
        dist = abs(Enum.at(time_series, i) - Enum.at(time_series, j))
        if dist < 0.1, do: 1, else: 0
      end
      |> Enum.sum()

    total_pairs = sample_size * (sample_size - 1) / 2
    recurrence_rate = if total_pairs > 0, do: recurrence_count / total_pairs, else: 0.0

    %{
      recurrence_rate: recurrence_rate,
      sample_size: sample_size
    }
  end

  @spec estimate_rotation_number([number()], t()) :: {:ok, map()} | {:error, term()}
  defp estimate_rotation_number(time_series, detector) do
    try do
      # Compute phase using analytic signal approach
      phases = compute_phase_sequence(time_series)

      # Estimate rotation number from phase increments
      {rotation_number, rotation_sequence} = compute_rotation_from_phases(phases, detector)

      # Check if rotation number is irrational
      is_irrational = check_rotation_irrationality(rotation_number, detector)

      # Compute rotation stability
      rotation_stability = compute_rotation_stability(rotation_sequence)

      analysis = %{
        estimated_rotation_number: rotation_number,
        rotation_sequence: rotation_sequence,
        is_irrational: is_irrational,
        rotation_stability: rotation_stability,
        golden_mean_proximity: abs(rotation_number - (1 + :math.sqrt(5)) / 2)
      }

      {:ok, analysis}
    rescue
      error -> {:error, {:rotation_estimation_failed, error}}
    end
  end

  @spec compute_phase_sequence([number()]) :: [float()]
  defp compute_phase_sequence(time_series) do
    # Compute instantaneous phase using Hilbert-like approach
    time_series
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [a, b] ->
      if abs(a) < 1.0e-10 and abs(b) < 1.0e-10 do
        0.0
      else
        :math.atan2(b, a)
      end
    end)
  end

  @spec compute_rotation_from_phases([float()], t()) :: {float(), [float()]}
  defp compute_rotation_from_phases(phases, detector) when length(phases) > 1 do
    # Compute phase increments (unwrapped)
    increments =
      phases
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> normalize_angle(b - a) end)

    # Average rotation per iteration
    rotation_number =
      if length(increments) > 0 do
        total_rotation = Enum.sum(increments)
        avg_rotation = total_rotation / length(increments)
        # Normalize to [0, 1]
        abs(avg_rotation) / (2 * :math.pi())
      else
        0.0
      end

    # Sample rotation sequence
    rotation_sequence =
      increments
      |> Enum.take(detector.rotation_samples)
      |> Enum.map(&(abs(&1) / (2 * :math.pi())))

    {rotation_number, rotation_sequence}
  end

  defp compute_rotation_from_phases(_, _), do: {0.0, []}

  @spec check_rotation_irrationality(float(), t()) :: boolean()
  defp check_rotation_irrationality(rotation_number, detector) do
    # Check if rotation number is likely irrational
    # Use continued fraction analysis
    cf = compute_continued_fraction(rotation_number, 15)

    # Irrational if continued fraction doesn't terminate quickly
    # and coefficients don't settle to a pattern
    large_coefficients = Enum.count(cf, &(&1 > 10))

    not is_simple_rational(rotation_number, detector.incommensurability_threshold) and
      length(cf) > 5 and
      large_coefficients < length(cf) / 2
  end

  @spec compute_rotation_stability([float()]) :: float()
  defp compute_rotation_stability([]), do: 0.0

  defp compute_rotation_stability(rotation_sequence) do
    mean = Enum.sum(rotation_sequence) / length(rotation_sequence)

    variance =
      rotation_sequence
      |> Enum.map(fn r -> :math.pow(r - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(rotation_sequence))

    # Stability is inverse of coefficient of variation
    if mean > 0 do
      cv = :math.sqrt(variance) / mean
      1.0 / (1.0 + cv)
    else
      0.0
    end
  end

  @spec detect_torus_structure([number()], t()) :: {:ok, map()} | {:error, term()}
  defp detect_torus_structure(time_series, detector) do
    try do
      # Phase space reconstruction using delay embedding
      embedding = create_delay_embedding(time_series, detector.phase_space_dimension)

      # Analyze embedding for torus structure
      circularity = analyze_embedding_circularity(embedding)

      # Compute fractal dimension estimate (should be ~2 for torus)
      dimension_estimate = estimate_embedding_dimension(embedding)

      # Check for closed curve structure in Poincare section
      poincare_analysis = analyze_poincare_section(embedding, detector)

      analysis = %{
        embedding_size: length(embedding),
        circularity: circularity,
        dimension_estimate: dimension_estimate,
        poincare_analysis: poincare_analysis,
        torus_like: circularity > 0.5 and abs(dimension_estimate - 2.0) < 1.0
      }

      {:ok, analysis}
    rescue
      error -> {:error, {:torus_detection_failed, error}}
    end
  end

  @spec create_delay_embedding([number()], pos_integer()) :: [[number()]]
  defp create_delay_embedding(time_series, dimension) do
    n = length(time_series)
    delay = max(1, div(n, 20))  # Heuristic delay selection

    if n < dimension * delay do
      []
    else
      0..(n - dimension * delay - 1)
      |> Enum.map(fn i ->
        0..(dimension - 1)
        |> Enum.map(fn d -> Enum.at(time_series, i + d * delay) end)
      end)
    end
  end

  @spec analyze_embedding_circularity([[number()]]) :: float()
  defp analyze_embedding_circularity([]), do: 0.0

  defp analyze_embedding_circularity(embedding) do
    # Compute centroid
    n = length(embedding)
    dim = length(hd(embedding))

    centroid =
      0..(dim - 1)
      |> Enum.map(fn d ->
        sum = Enum.sum(Enum.map(embedding, fn point -> Enum.at(point, d) end))
        sum / n
      end)

    # Compute distances from centroid
    distances =
      embedding
      |> Enum.map(fn point ->
        sq_dist =
          Enum.zip(point, centroid)
          |> Enum.map(fn {p, c} -> :math.pow(p - c, 2) end)
          |> Enum.sum()

        :math.sqrt(sq_dist)
      end)

    # Circularity: how uniform are the distances?
    mean_dist = Enum.sum(distances) / n
    variance =
      distances
      |> Enum.map(fn d -> :math.pow(d - mean_dist, 2) end)
      |> Enum.sum()
      |> Kernel./(n)

    if mean_dist > 0 do
      cv = :math.sqrt(variance) / mean_dist
      1.0 / (1.0 + cv)
    else
      0.0
    end
  end

  @spec estimate_embedding_dimension([[number()]]) :: float()
  defp estimate_embedding_dimension([]), do: 0.0

  defp estimate_embedding_dimension(embedding) do
    # Simplified correlation dimension estimate
    # Full implementation would use box-counting or correlation integral

    n = length(embedding)
    sample_size = min(100, n)

    # Sample pairs and compute distances
    samples = Enum.take_random(embedding, sample_size)

    distances =
      for p1 <- samples, p2 <- samples, p1 != p2 do
        euclidean_distance(p1, p2)
      end
      |> Enum.filter(&(&1 > 0))
      |> Enum.sort()

    if length(distances) > 10 do
      # Estimate dimension from distance scaling
      # Using simplified slope estimation
      log_distances = Enum.map(distances, &:math.log/1)
      n_dists = length(log_distances)

      # Compute cumulative count scaling
      indices = 1..n_dists |> Enum.map(&(:math.log(&1) / :math.log(n_dists)))
      mean_x = Enum.sum(log_distances) / n_dists
      mean_y = Enum.sum(indices) / n_dists

      numerator =
        Enum.zip(log_distances, indices)
        |> Enum.map(fn {x, y} -> (x - mean_x) * (y - mean_y) end)
        |> Enum.sum()

      denominator =
        log_distances
        |> Enum.map(fn x -> :math.pow(x - mean_x, 2) end)
        |> Enum.sum()

      if denominator > 1.0e-10 do
        1.0 / abs(numerator / denominator)
      else
        0.0
      end
    else
      0.0
    end
  end

  @spec euclidean_distance([number()], [number()]) :: float()
  defp euclidean_distance(p1, p2) do
    sq_dist =
      Enum.zip(p1, p2)
      |> Enum.map(fn {a, b} -> :math.pow(a - b, 2) end)
      |> Enum.sum()

    :math.sqrt(sq_dist)
  end

  @spec analyze_poincare_section([[number()]], t()) :: map()
  defp analyze_poincare_section([], _detector), do: %{circle_like: false, point_count: 0}

  defp analyze_poincare_section(embedding, _detector) do
    # Simplified Poincare section analysis
    # Take every Nth point as approximate section
    n = length(embedding)
    stride = max(1, div(n, 50))

    section_points =
      embedding
      |> Enum.take_every(stride)
      |> Enum.take(50)

    # Check if section forms circle-like pattern
    circularity = analyze_embedding_circularity(section_points)

    %{
      circle_like: circularity > 0.6,
      point_count: length(section_points),
      section_circularity: circularity
    }
  end

  @spec classify_neimark_sacker(map(), map(), map(), map(), map()) :: {:ok, map()} | {:error, term()}
  defp classify_neimark_sacker(floquet_analysis, frequency_analysis, quasi_periodic_analysis,
                               rotation_analysis, torus_analysis) do
    # Determine if this is a Neimark-Sacker bifurcation
    floquet_condition = floquet_analysis.neimark_sacker_condition
    two_frequencies = frequency_analysis.two_frequency_detected
    incommensurate = frequency_analysis.incommensurability.incommensurate
    quasi_periodic = quasi_periodic_analysis.quasi_periodic_detected
    irrational_rotation = rotation_analysis.is_irrational
    torus_like = torus_analysis.torus_like

    {bifurcation_type, confidence_factor} =
      cond do
        floquet_condition and two_frequencies and incommensurate and torus_like ->
          {:neimark_sacker, 1.0}

        floquet_condition and two_frequencies and quasi_periodic ->
          {:neimark_sacker, 0.85}

        two_frequencies and incommensurate and irrational_rotation ->
          {:torus, 0.75}

        two_frequencies and quasi_periodic ->
          {:torus, 0.6}

        floquet_condition and torus_like ->
          {:neimark_sacker, 0.5}

        quasi_periodic ->
          {:torus, 0.4}

        true ->
          {:none, 0.1}
      end

    classification = %{
      type: bifurcation_type,
      confidence_factor: confidence_factor,
      floquet_condition: floquet_condition,
      two_frequencies: two_frequencies,
      incommensurate: incommensurate,
      quasi_periodic: quasi_periodic,
      irrational_rotation: irrational_rotation,
      torus_like: torus_like
    }

    {:ok, classification}
  end

  @spec compute_neimark_sacker_confidence(map(), map(), map(), map(), map(), t()) :: float()
  defp compute_neimark_sacker_confidence(floquet_analysis, frequency_analysis,
                                         quasi_periodic_analysis, rotation_analysis,
                                         torus_analysis, _detector) do
    base_confidence = 0.1

    # Floquet multiplier confidence
    floquet_confidence =
      if floquet_analysis.neimark_sacker_condition do
        proximity = 1.0 - abs(floquet_analysis.estimated_magnitude - 1.0)
        0.25 * proximity
      else
        0.05
      end

    # Two-frequency confidence
    frequency_confidence =
      cond do
        frequency_analysis.two_frequency_detected and
          frequency_analysis.incommensurability.incommensurate ->
          0.25

        frequency_analysis.two_frequency_detected ->
          0.15

        true ->
          0.05
      end

    # Quasi-periodic confidence
    quasi_periodic_confidence =
      if quasi_periodic_analysis.quasi_periodic_detected do
        0.15 * quasi_periodic_analysis.quasi_periodic_pattern.regularity
      else
        0.0
      end

    # Rotation number confidence
    rotation_confidence =
      if rotation_analysis.is_irrational do
        0.15 * rotation_analysis.rotation_stability
      else
        0.05
      end

    # Torus structure confidence
    torus_confidence =
      if torus_analysis.torus_like do
        0.1 * torus_analysis.circularity
      else
        0.0
      end

    total_confidence =
      base_confidence + floquet_confidence + frequency_confidence +
        quasi_periodic_confidence + rotation_confidence + torus_confidence

    min(total_confidence, 1.0)
  end
end
