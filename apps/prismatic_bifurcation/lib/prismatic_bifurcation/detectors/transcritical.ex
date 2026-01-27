defmodule PrismaticBifurcation.Detectors.Transcritical do
  @moduledoc """
  Transcritical Bifurcation Detector.

  Detects transitions where two fixed points exchange stability as a parameter
  varies. Unlike saddle-node bifurcations where fixed points are created or
  destroyed, transcritical bifurcations preserve the number of fixed points
  while exchanging their stability properties.

  ## Mathematical Background

  **Normal Form**: dx/dt = rx - x^2

  The transcritical bifurcation has two fixed points:
  - x* = 0 (trivial)
  - x* = r (non-trivial)

  At r = 0 (the bifurcation point):
  - For r < 0: x = 0 is stable, x = r is unstable
  - For r > 0: x = 0 is unstable, x = r is stable

  The eigenvalue at each fixed point crosses zero at r = 0, indicating
  the stability exchange.

  ## Detection Algorithm

  1. **Fixed Point Tracking**: Identifies two branches of fixed points
  2. **Eigenvalue Analysis**: Tracks eigenvalues crossing zero
  3. **Stability Exchange Detection**: Detects when stability swaps between branches
  4. **Phase Portrait Analysis**: Analyzes flow direction changes

  ## Typical Signatures

  - **Pre-bifurcation**: One stable, one unstable fixed point
  - **Transition**: Eigenvalues cross zero simultaneously
  - **Post-bifurcation**: Stability exchanged (still one stable, one unstable)

  ## Key Differences from Saddle-Node

  | Property | Saddle-Node | Transcritical |
  |----------|-------------|---------------|
  | Fixed Points | Created/Destroyed | Preserved |
  | Stability | Lost/Gained | Exchanged |
  | Branches | Collide | Cross |
  | Normal Form | mu - x^2 | rx - x^2 |

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Transcritical.new(threshold: 0.1)
      iex> detector.threshold
      0.1
      iex> detector.window_size
      100

      iex> # Stability exchange signal
      iex> detector = PrismaticBifurcation.Detectors.Transcritical.new()
      iex> # Generate signal showing stability exchange
      iex> signal = 1..200 |> Enum.map(fn i -> if i < 100, do: 1.0, else: -1.0 end)
      iex> case PrismaticBifurcation.Detectors.Transcritical.detect(detector, signal) do
      ...>   {:ok, result} -> result.bifurcation_type
      ...>   {:error, _} -> :error
      ...> end
      :transcritical

  """

  use PrismaticBifurcation.Core.Behaviours.Detector

  @type t :: %__MODULE__{
          threshold: float(),
          window_size: pos_integer(),
          min_samples: pos_integer(),
          eigenvalue_tolerance: float(),
          stability_exchange_sensitivity: float()
        }

  defstruct threshold: 0.1,
            window_size: 100,
            min_samples: 50,
            eigenvalue_tolerance: 0.05,
            stability_exchange_sensitivity: 0.8

  @doc """
  Create a new Transcritical detector with configurable parameters.

  ## Options

  - `:threshold` - Minimum eigenvalue change to trigger detection (default: 0.1)
  - `:window_size` - Size of analysis windows (default: 100)
  - `:min_samples` - Minimum samples required for analysis (default: 50)
  - `:eigenvalue_tolerance` - Tolerance for eigenvalue zero-crossing (default: 0.05)
  - `:stability_exchange_sensitivity` - Sensitivity to stability exchange (default: 0.8)

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Transcritical.new()
      iex> detector.threshold
      0.1
      iex> detector.window_size
      100
      iex> detector.min_samples
      50

      iex> # Custom configuration
      iex> detector = PrismaticBifurcation.Detectors.Transcritical.new(
      ...>   threshold: 0.05,
      ...>   window_size: 200,
      ...>   eigenvalue_tolerance: 0.02
      ...> )
      iex> detector.threshold
      0.05
      iex> detector.eigenvalue_tolerance
      0.02

  """
  @impl true
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      threshold: Keyword.get(opts, :threshold, 0.1),
      window_size: Keyword.get(opts, :window_size, 100),
      min_samples: Keyword.get(opts, :min_samples, 50),
      eigenvalue_tolerance: Keyword.get(opts, :eigenvalue_tolerance, 0.05),
      stability_exchange_sensitivity: Keyword.get(opts, :stability_exchange_sensitivity, 0.8)
    }
  end

  @doc """
  Detect transcritical bifurcations in time series data.

  Analyzes the time series for patterns characteristic of transcritical
  bifurcations, specifically looking for:
  - Two distinct fixed point branches
  - Eigenvalue zero-crossing
  - Stability exchange between branches

  ## Parameters

  - `detector` - The configured Transcritical detector
  - `time_series` - List of numeric values representing the system state
  - `opts` - Additional options (optional)

  ## Returns

  - `{:ok, result}` - Detection completed successfully
  - `{:error, reason}` - Analysis failed (insufficient data, non-numeric, etc.)

  The result map contains:
  - `bifurcation_type`: Always `:transcritical`
  - `detected`: Boolean indicating if bifurcation was detected
  - `confidence`: Detection confidence (0.0-1.0)
  - `stability_exchange_score`: Score indicating strength of stability exchange
  - `eigenvalue_crossing_detected`: Boolean for eigenvalue zero-crossing
  - `fixed_point_branches`: Information about the two branches
  - `evidence`: Supporting evidence including analysis details

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Transcritical.new(threshold: 0.1)
      iex> # Create test signal with stability exchange pattern
      iex> signal = Enum.concat(
      ...>   Enum.map(1..100, fn _ -> 1.0 + :rand.uniform() * 0.01 end),
      ...>   Enum.map(1..100, fn _ -> -1.0 + :rand.uniform() * 0.01 end)
      ...> )
      iex> {:ok, result} = PrismaticBifurcation.Detectors.Transcritical.detect(detector, signal)
      iex> result.bifurcation_type
      :transcritical
      iex> is_boolean(result.detected)
      true
      iex> result.confidence >= 0.0 and result.confidence <= 1.0
      true

  """
  @impl true
  @spec detect(t(), [number()], keyword()) :: {:ok, map()} | {:error, term()}
  def detect(%__MODULE__{} = detector, time_series, _opts \\ []) do
    with :ok <- validate_time_series(time_series) do
      result = analyze_transcritical(time_series, detector)
      {:ok, result}
    end
  end

  @doc """
  Returns the list of bifurcation types this detector can identify.

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Transcritical.new()
      iex> PrismaticBifurcation.Detectors.Transcritical.supported_bifurcations(detector)
      [:transcritical]

  """
  @impl true
  @spec supported_bifurcations(t()) :: [atom()]
  def supported_bifurcations(_detector), do: [:transcritical]

  @doc """
  Validate the detector configuration.

  Checks that all parameters are within valid ranges.

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Transcritical.new()
      iex> PrismaticBifurcation.Detectors.Transcritical.validate(detector)
      :ok

  """
  @impl true
  @spec validate(t()) :: :ok | {:error, term()}
  def validate(%__MODULE__{} = detector) do
    cond do
      detector.threshold <= 0.0 ->
        {:error, :invalid_threshold}

      detector.window_size < 10 ->
        {:error, :window_size_too_small}

      detector.min_samples < 5 ->
        {:error, :min_samples_too_small}

      detector.eigenvalue_tolerance <= 0.0 ->
        {:error, :invalid_eigenvalue_tolerance}

      detector.stability_exchange_sensitivity < 0.0 or
          detector.stability_exchange_sensitivity > 1.0 ->
        {:error, :invalid_stability_exchange_sensitivity}

      true ->
        :ok
    end
  end

  # Private analysis functions

  @spec analyze_transcritical([number()], t()) :: map()
  defp analyze_transcritical(time_series, detector) do
    # Divide time series into windows for analysis
    windows =
      Enum.chunk_every(time_series, detector.window_size, div(detector.window_size, 2), :discard)

    # Track fixed points in each window
    fixed_points = Enum.map(windows, &estimate_fixed_point/1)

    # Estimate eigenvalues (linearized stability) for each window
    eigenvalues = Enum.map(windows, &estimate_eigenvalue/1)

    # Detect eigenvalue zero-crossing
    {eigenvalue_crossing, crossing_index} =
      detect_eigenvalue_crossing(eigenvalues, detector.eigenvalue_tolerance)

    # Detect stability exchange between branches
    {stability_exchange, exchange_score} =
      detect_stability_exchange(fixed_points, eigenvalues, detector)

    # Analyze fixed point branches
    branch_analysis = analyze_fixed_point_branches(fixed_points, eigenvalues)

    # Compute overall detection
    detected = eigenvalue_crossing and stability_exchange
    confidence = compute_transcritical_confidence(exchange_score, eigenvalue_crossing, detector)

    %{
      bifurcation_type: :transcritical,
      detected: detected,
      confidence: confidence,
      stability_exchange_score: exchange_score,
      eigenvalue_crossing_detected: eigenvalue_crossing,
      crossing_index: crossing_index,
      fixed_point_branches: branch_analysis,
      evidence: %{
        fixed_points: fixed_points,
        eigenvalues: eigenvalues,
        branch_analysis: branch_analysis,
        exchange_score: exchange_score,
        crossing_index: crossing_index
      }
    }
  end

  @spec estimate_fixed_point([number()]) :: float()
  defp estimate_fixed_point([]), do: 0.0

  defp estimate_fixed_point(window) do
    # Estimate the fixed point as the mean (equilibrium) of the window
    Enum.sum(window) / length(window)
  end

  @spec estimate_eigenvalue([number()]) :: float()
  defp estimate_eigenvalue(window) when length(window) < 3, do: 0.0

  defp estimate_eigenvalue(window) do
    # Estimate the Jacobian eigenvalue using the local derivative
    # For dx/dt = rx - x^2, the eigenvalue at x* is r - 2x*
    # We approximate this by looking at the rate of return to equilibrium

    mean = Enum.sum(window) / length(window)

    # Compute deviations and their time derivatives
    deviations = Enum.map(window, fn x -> x - mean end)

    # Estimate decay rate (eigenvalue) from autocorrelation
    estimate_decay_rate(deviations)
  end

  @spec estimate_decay_rate([number()]) :: float()
  defp estimate_decay_rate(deviations) when length(deviations) < 3, do: 0.0

  defp estimate_decay_rate(deviations) do
    # Use lag-1 autocorrelation to estimate decay rate
    n = length(deviations)
    variance = compute_variance(deviations)

    if variance < 1.0e-10 do
      0.0
    else
      # Compute lag-1 autocovariance
      pairs = Enum.zip(Enum.drop(deviations, -1), Enum.drop(deviations, 1))

      autocov =
        pairs
        |> Enum.map(fn {x1, x2} -> x1 * x2 end)
        |> Enum.sum()
        |> Kernel./(n - 1)

      # Autocorrelation coefficient
      rho = autocov / variance

      # Convert to decay rate (eigenvalue approximation)
      # Stable: rho close to 1 (slow decay, eigenvalue near 0)
      # Unstable: rho diverging (eigenvalue > 0)
      safe_rho = max(min(rho, 0.9999), 0.0001)
      :math.log(safe_rho)
    end
  end

  @spec compute_variance([number()]) :: float()
  defp compute_variance([]), do: 0.0

  defp compute_variance(values) do
    mean = Enum.sum(values) / length(values)

    values
    |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
    |> Enum.sum()
    |> Kernel./(length(values))
  end

  @spec detect_eigenvalue_crossing([float()], float()) :: {boolean(), integer() | nil}
  defp detect_eigenvalue_crossing(eigenvalues, _tolerance) when length(eigenvalues) < 2 do
    {false, nil}
  end

  defp detect_eigenvalue_crossing(eigenvalues, tolerance) do
    # Look for sign changes in eigenvalues (crossing zero)
    pairs = Enum.zip(Enum.drop(eigenvalues, -1), Enum.drop(eigenvalues, 1))

    crossing_indices =
      pairs
      |> Enum.with_index()
      |> Enum.filter(fn {{e1, e2}, _idx} ->
        # Detect sign change with tolerance
        (e1 < -tolerance and e2 > tolerance) or
          (e1 > tolerance and e2 < -tolerance) or
          (abs(e1) < tolerance and abs(e2) > tolerance) or
          (abs(e1) > tolerance and abs(e2) < tolerance)
      end)
      |> Enum.map(fn {_, idx} -> idx end)

    case crossing_indices do
      [] -> {false, nil}
      [first | _] -> {true, first}
    end
  end

  @spec detect_stability_exchange([float()], [float()], t()) :: {boolean(), float()}
  defp detect_stability_exchange(fixed_points, eigenvalues, _detector)
       when length(fixed_points) < 4 or length(eigenvalues) < 4 do
    {false, 0.0}
  end

  defp detect_stability_exchange(fixed_points, eigenvalues, detector) do
    n = length(fixed_points)
    mid = div(n, 2)

    # Split into before and after potential bifurcation
    {before_fp, after_fp} = Enum.split(fixed_points, mid)
    {before_ev, after_ev} = Enum.split(eigenvalues, mid)

    # Compute stability metrics for each half
    before_stability = compute_stability_metric(before_fp, before_ev)
    after_stability = compute_stability_metric(after_fp, after_ev)

    # Detect stability exchange:
    # - Fixed points should swap (sign change in mean)
    # - Eigenvalues should swap signs (stability exchange)

    fp_mean_before = safe_mean(before_fp)
    fp_mean_after = safe_mean(after_fp)
    fp_sign_change = fp_mean_before * fp_mean_after < 0

    ev_mean_before = safe_mean(before_ev)
    ev_mean_after = safe_mean(after_ev)
    ev_sign_change = ev_mean_before * ev_mean_after < 0

    # Compute exchange score
    fp_exchange_score = if fp_sign_change, do: 0.5, else: 0.0
    ev_exchange_score = if ev_sign_change, do: 0.5, else: 0.0

    # Add stability difference component
    stability_diff = abs(before_stability - after_stability)
    stability_score = min(stability_diff / 2.0, 0.3)

    total_score = fp_exchange_score + ev_exchange_score + stability_score

    exchange_detected = total_score >= detector.stability_exchange_sensitivity

    {exchange_detected, total_score}
  end

  @spec safe_mean([number()]) :: float()
  defp safe_mean([]), do: 0.0
  defp safe_mean(values), do: Enum.sum(values) / length(values)

  @spec compute_stability_metric([float()], [float()]) :: float()
  defp compute_stability_metric([], _), do: 0.0
  defp compute_stability_metric(_, []), do: 0.0

  defp compute_stability_metric(fixed_points, eigenvalues) do
    # Combine fixed point variance and mean eigenvalue
    fp_variance = compute_variance(fixed_points)
    ev_mean = safe_mean(eigenvalues)

    # Higher variance = less stable, positive eigenvalue = unstable
    fp_variance + abs(ev_mean)
  end

  @spec analyze_fixed_point_branches([float()], [float()]) :: map()
  defp analyze_fixed_point_branches(fixed_points, eigenvalues) do
    n = length(fixed_points)

    if n < 2 do
      %{
        branch_count: 0,
        branches: [],
        crossing_detected: false
      }
    else
      # Identify distinct branches based on fixed point clustering
      mid = div(n, 2)
      {branch1, branch2} = Enum.split(fixed_points, mid)
      {ev1, ev2} = Enum.split(eigenvalues, mid)

      branch1_mean = safe_mean(branch1)
      branch2_mean = safe_mean(branch2)

      branch1_stability = if safe_mean(ev1) < 0, do: :stable, else: :unstable
      branch2_stability = if safe_mean(ev2) < 0, do: :stable, else: :unstable

      # Detect if branches cross (characteristic of transcritical)
      branches_cross =
        (branch1_mean < 0 and branch2_mean > 0) or
          (branch1_mean > 0 and branch2_mean < 0)

      stability_exchanged = branch1_stability != branch2_stability

      %{
        branch_count: 2,
        branches: [
          %{
            mean: branch1_mean,
            stability: branch1_stability,
            eigenvalue_mean: safe_mean(ev1)
          },
          %{
            mean: branch2_mean,
            stability: branch2_stability,
            eigenvalue_mean: safe_mean(ev2)
          }
        ],
        crossing_detected: branches_cross,
        stability_exchanged: stability_exchanged
      }
    end
  end

  @spec compute_transcritical_confidence(float(), boolean(), t()) :: float()
  defp compute_transcritical_confidence(exchange_score, eigenvalue_crossing, detector) do
    base_confidence =
      if eigenvalue_crossing do
        0.3
      else
        0.0
      end

    # Scale exchange score contribution
    exchange_contribution = exchange_score * 0.7

    total = base_confidence + exchange_contribution

    # Ensure within bounds
    total = min(max(total, 0.0), 1.0)

    # Only report confidence if above threshold
    if total > detector.threshold do
      total
    else
      0.0
    end
  end
end
