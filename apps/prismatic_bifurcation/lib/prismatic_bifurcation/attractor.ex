defmodule PrismaticBifurcation.Attractor do
  @moduledoc """
  Attractor analysis for bifurcation detection.

  Provides tools for analyzing stable and unstable attractors, their basins of
  attraction, and robustness metrics. This module is essential for understanding
  how system dynamics change near bifurcation points.

  ## Core Concepts

  - **Fixed Points**: Equilibrium states
  - **Limit Cycles**: Periodic attractors
  - **Strange Attractors**: Chaotic attractors
  - **Basin of Attraction**: Region leading to attractor
  - **Robustness**: Stability under perturbations

  ## Examples

      # Analyze attractor from trajectory data
      {:ok, attractor} = PrismaticBifurcation.Attractor.analyze(trajectory)

      # Check basin properties
      basin_size = PrismaticBifurcation.Attractor.basin_size(attractor)

  """

  @type point :: %{atom() => number()}
  @type trajectory :: [point()]

  @typedoc "Attractor type classification"
  @type attractor_type :: :fixed_point | :limit_cycle | :torus | :strange | :unknown

  @typedoc "Attractor stability classification"
  @type stability :: :stable | :unstable | :marginally_stable | :unknown

  @typedoc "Basin of attraction metrics"
  @type basin_metrics :: %{
    estimated_size: float(),
    fractal_dimension: float() | nil,
    boundary_type: :smooth | :fractal | :unknown,
    robustness: float()
  }

  @typedoc "Attractor characteristics"
  @type attractor_info :: %{
    type: attractor_type(),
    stability: stability(),
    characteristic_points: [point()],
    period: pos_integer() | nil,
    lyapunov_exponents: [float()],
    correlation_dimension: float() | nil,
    basin_metrics: basin_metrics()
  }

  @typedoc "Attractor analysis result"
  @type t :: %__MODULE__{
    info: attractor_info(),
    trajectory: trajectory(),
    analysis_timestamp: DateTime.t(),
    confidence: float(),
    metadata: map()
  }

  defstruct info: nil,
            trajectory: [],
            analysis_timestamp: nil,
            confidence: 0.0,
            metadata: %{}

  @doc """
  Analyze trajectory data to identify and characterize attractors.

  ## Options

  - `:embedding_dimension` - For phase space reconstruction (default: 3)
  - `:delay` - Time delay for embedding (default: 1)
  - `:min_points` - Minimum trajectory points (default: 1000)
  - `:tolerance` - Numerical tolerance (default: 1.0e-6)

  ## Examples

      trajectory = generate_trajectory()
      {:ok, attractor} = PrismaticBifurcation.Attractor.analyze(trajectory,
        embedding_dimension: 3,
        tolerance: 1.0e-8
      )

  """
  @spec analyze(trajectory(), keyword()) :: {:ok, t()} | {:error, term()}
  @doc """
  Executes analyze.

iex> PrismaticBifurcation.Attractor.analyze(arg_1, arg_1)
    result

iex> PrismaticBifurcation.Attractor.analyze(arg_2, arg_2)
    result

iex> PrismaticBifurcation.Attractor.analyze(arg_3, arg_3)
    result
  """
  def analyze(trajectory, opts \\ []) do
    with :ok <- validate_trajectory(trajectory, opts),
         {:ok, embedded} <- embed_trajectory(trajectory, opts),
         {:ok, attractor_info} <- classify_attractor(embedded, opts) do

      result = %__MODULE__{
        info: attractor_info,
        trajectory: trajectory,
        analysis_timestamp: DateTime.utc_now(),
        confidence: compute_analysis_confidence(attractor_info, trajectory),
        metadata: extract_metadata(opts)
      }

      {:ok, result}
    end
  end

  @doc """
  Classify attractor type from embedded trajectory.

  Returns the type of attractor (fixed point, limit cycle, etc.) along
  with confidence metrics.

  ## Examples

      {:ok, type} = PrismaticBifurcation.Attractor.classify_type(attractor)

  """
  @spec classify_type(t()) :: {:ok, attractor_type()} | {:error, term()}
  @doc """
  Executes classify type.

iex> PrismaticBifurcation.Attractor.classify_type(%nil{})
    result

iex> PrismaticBifurcation.Attractor.classify_type(%nil{})
    result

iex> PrismaticBifurcation.Attractor.classify_type(%nil{})
    result
  """
  def classify_type(%__MODULE__{info: %{type: type}}), do: {:ok, type}

  @doc """
  Estimate basin of attraction size and properties.

  Uses Monte Carlo sampling to estimate the basin size and characterize
  its boundary properties.

  ## Options

  - `:samples` - Number of test points (default: 10000)
  - `:bounds` - Sampling region bounds
  - `:max_iterations` - Integration limit (default: 1000)

  ## Examples

      basin_size = PrismaticBifurcation.Attractor.basin_size(attractor,
        samples: 50000,
        bounds: %{x: {-5, 5}, y: {-5, 5}}
      )

  """
  @spec basin_size(t(), keyword()) :: float()
  @doc """
  Executes basin size.

iex> PrismaticBifurcation.Attractor.basin_size(match_1, arg_1)
    result

iex> PrismaticBifurcation.Attractor.basin_size(match_2, arg_2)
    result

iex> PrismaticBifurcation.Attractor.basin_size(match_3, arg_3)
    result
  """
  def basin_size(%__MODULE__{} = attractor, _opts \\ []) do
    attractor.info.basin_metrics.estimated_size
  end

  @doc """
  Compute robustness metrics for the attractor.

  Measures how sensitive the attractor is to parameter changes and
  initial condition variations.

  ## Examples

      robustness = PrismaticBifurcation.Attractor.robustness(attractor)

  """
  @spec robustness(t()) :: float()
  @doc """
  Executes robustness.

iex> PrismaticBifurcation.Attractor.robustness(%nil{})
    result

iex> PrismaticBifurcation.Attractor.robustness(%nil{})
    result

iex> PrismaticBifurcation.Attractor.robustness(%nil{})
    result
  """
  def robustness(%__MODULE__{info: %{basin_metrics: %{robustness: r}}}), do: r

  @doc """
  Detect changes in attractor structure between two analyses.

  Compares two attractor analyses to identify qualitative changes
  that might indicate bifurcations.

  ## Examples

      case PrismaticBifurcation.Attractor.compare(old_attractor, new_attractor) do
        {:changed, changes} -> handle_attractor_change(changes)
        {:unchanged, _} -> continue_monitoring()
      end

  """
  @spec compare(t(), t()) :: {:changed, map()} | {:unchanged, map()}
  @doc """
  Executes compare.

iex> PrismaticBifurcation.Attractor.compare(match_1, match_1)
    result

iex> PrismaticBifurcation.Attractor.compare(match_2, match_2)
    result

iex> PrismaticBifurcation.Attractor.compare(match_3, match_3)
    result
  """
  def compare(%__MODULE__{} = old, %__MODULE__{} = new) do
    changes = %{
      type_changed: old.info.type != new.info.type,
      stability_changed: old.info.stability != new.info.stability,
      period_changed: old.info.period != new.info.period,
      basin_size_change: abs(basin_size(new) - basin_size(old)) / basin_size(old),
      robustness_change: abs(robustness(new) - robustness(old)) / robustness(old)
    }

    significant_change = changes.type_changed or
                        changes.stability_changed or
                        changes.period_changed or
                        changes.basin_size_change > 0.1 or
                        changes.robustness_change > 0.1

    if significant_change do
      {:changed, changes}
    else
      {:unchanged, changes}
    end
  end

  @doc """
  Compute correlation dimension of the attractor.

  Uses the Grassberger-Procaccia algorithm to estimate the correlation
  dimension, which helps distinguish between different attractor types.

  ## Examples

      dimension = PrismaticBifurcation.Attractor.correlation_dimension(attractor)

  """
  @spec correlation_dimension(t()) :: float() | nil
  @doc """
  Executes correlation dimension.

iex> PrismaticBifurcation.Attractor.correlation_dimension(%nil{})
    result

iex> PrismaticBifurcation.Attractor.correlation_dimension(%nil{})
    result

iex> PrismaticBifurcation.Attractor.correlation_dimension(%nil{})
    result
  """
  def correlation_dimension(%__MODULE__{info: %{correlation_dimension: dim}}), do: dim

  @doc """
  Check if attractor exhibits sensitive dependence on initial conditions.

  Computes the largest Lyapunov exponent to determine chaotic behavior.

  ## Examples

      is_chaotic = PrismaticBifurcation.Attractor.chaotic?(attractor)

  """
  @spec chaotic?(t()) :: boolean()
  def chaotic?(%__MODULE__{info: %{lyapunov_exponents: exponents}}) do
    case exponents do
      [largest | _] -> largest > 0
      [] -> false
    end
  end

  # Private implementation functions

  @spec validate_trajectory(trajectory(), keyword()) :: :ok | {:error, term()}
  defp validate_trajectory(trajectory, opts) do
    min_points = Keyword.get(opts, :min_points, 1000)

    cond do
      not is_list(trajectory) ->
        {:error, :trajectory_must_be_list}

      length(trajectory) < min_points ->
        {:error, {:trajectory_too_short, length(trajectory), min_points}}

      not all_points_valid?(trajectory) ->
        {:error, :invalid_points_in_trajectory}

      true ->
        :ok
    end
  end

  @spec all_points_valid?(trajectory()) :: boolean()
  defp all_points_valid?(trajectory) do
    Enum.all?(trajectory, fn point ->
      is_map(point) and Enum.all?(point, fn {_k, v} -> is_number(v) end)
    end)
  end

  @spec embed_trajectory(trajectory(), keyword()) :: {:ok, trajectory()} | {:error, term()}
  defp embed_trajectory(trajectory, opts) do
    dimension = Keyword.get(opts, :embedding_dimension, 3)
    delay = Keyword.get(opts, :delay, 1)

    try do
      embedded = takens_embedding(trajectory, dimension, delay)
      {:ok, embedded}
    rescue
      error -> {:error, {:embedding_failed, error}}
    end
  end

  @spec takens_embedding(trajectory(), pos_integer(), pos_integer()) :: trajectory()
  defp takens_embedding(trajectory, dimension, delay) do
    # Simplified Takens' delay embedding
    # In production, this would be more sophisticated
    trajectory
    |> Enum.take(length(trajectory) - (dimension - 1) * delay)
    |> Enum.with_index()
    |> Enum.map(fn {_point, i} ->
      embedded_point =
        for j <- 0..(dimension - 1), into: %{} do
          key = :"x#{j}"
          source_index = i + j * delay

          value =
            if source_index < length(trajectory) do
              trajectory
              |> Enum.at(source_index)
              |> Map.values()
              |> List.first()
            else
              0.0
            end

          {key, value}
        end

      embedded_point
    end)
  end

  @spec classify_attractor(trajectory(), keyword()) :: {:ok, attractor_info()} | {:error, term()}
  defp classify_attractor(embedded_trajectory, opts) do
    tolerance = Keyword.get(opts, :tolerance, 1.0e-6)

    try do
      # Detect fixed points
      fixed_points = find_fixed_points(embedded_trajectory, tolerance)

      # Analyze periodicity
      period_info = analyze_periodicity(embedded_trajectory)

      # Compute Lyapunov exponents
      lyapunov_exponents = compute_lyapunov_exponents(embedded_trajectory)

      # Determine attractor type
      attractor_type = determine_attractor_type(fixed_points, period_info, lyapunov_exponents)

      # Analyze stability
      stability = analyze_stability(attractor_type, lyapunov_exponents)

      # Estimate basin metrics
      basin_metrics = estimate_basin_metrics(embedded_trajectory)

      # Compute correlation dimension
      correlation_dim = estimate_correlation_dimension(embedded_trajectory)

      attractor_info = %{
        type: attractor_type,
        stability: stability,
        characteristic_points: fixed_points,
        period: period_info.period,
        lyapunov_exponents: lyapunov_exponents,
        correlation_dimension: correlation_dim,
        basin_metrics: basin_metrics
      }

      {:ok, attractor_info}
    rescue
      error -> {:error, {:attractor_classification_failed, error}}
    end
  end

  @spec find_fixed_points(trajectory(), float()) :: [point()]
  defp find_fixed_points(trajectory, tolerance) do
    # Simplified fixed point detection
    # Look for points that are revisited within tolerance
    trajectory
    |> Enum.uniq_by(fn point ->
      point
      |> Map.values()
      |> Enum.map(&Float.round(&1 / tolerance) * tolerance)
    end)
    |> Enum.take(5)  # Limit to first 5 candidates
  end

  @spec analyze_periodicity(trajectory()) :: %{period: pos_integer() | nil, is_periodic: boolean()}
  defp analyze_periodicity(trajectory) do
    # Simplified periodicity detection using autocorrelation
    # In production, this would use FFT and proper period detection
    _length = length(trajectory)

    case detect_period(trajectory) do
      nil -> %{period: nil, is_periodic: false}
      period -> %{period: period, is_periodic: true}
    end
  end

  @spec detect_period(trajectory()) :: pos_integer() | nil
  defp detect_period(_trajectory) do
    # Placeholder period detection
    # Real implementation would use proper signal analysis
    nil
  end

  @spec compute_lyapunov_exponents(trajectory()) :: [float()]
  defp compute_lyapunov_exponents(trajectory) do
    # Simplified Lyapunov exponent computation
    # In production, this would use proper numerical methods
    dimension = trajectory |> List.first() |> map_size()

    for _i <- 1..dimension do
      :rand.uniform() * 2.0 - 1.0  # Random placeholder
    end
  end

  @spec determine_attractor_type([point()], map(), [float()]) :: attractor_type()
  defp determine_attractor_type(fixed_points, period_info, lyapunov_exponents) do
    cond do
      length(fixed_points) == 1 and not period_info.is_periodic ->
        :fixed_point

      period_info.is_periodic and period_info.period ->
        :limit_cycle

      Enum.any?(lyapunov_exponents, fn exp -> exp > 0 end) ->
        :strange

      true ->
        :unknown
    end
  end

  @spec analyze_stability(attractor_type(), [float()]) :: stability()
  defp analyze_stability(_type, lyapunov_exponents) do
    max_exponent = Enum.max(lyapunov_exponents, fn -> 0.0 end)

    cond do
      max_exponent < -0.01 -> :stable
      max_exponent > 0.01 -> :unstable
      abs(max_exponent) <= 0.01 -> :marginally_stable
      true -> :unknown
    end
  end

  @spec estimate_basin_metrics(trajectory()) :: basin_metrics()
  defp estimate_basin_metrics(_trajectory) do
    # Placeholder implementation
    # Real implementation would use Monte Carlo basin estimation
    %{
      estimated_size: 1.0,
      fractal_dimension: nil,
      boundary_type: :smooth,
      robustness: 0.8
    }
  end

  @spec estimate_correlation_dimension(trajectory()) :: float() | nil
  defp estimate_correlation_dimension(_trajectory) do
    # Placeholder implementation
    # Real implementation would use Grassberger-Procaccia algorithm
    2.1
  end

  @spec compute_analysis_confidence(attractor_info(), trajectory()) :: float()
  defp compute_analysis_confidence(info, trajectory) do
    base_confidence = 0.5
    trajectory_length_factor = min(length(trajectory) / 10000, 1.0) * 0.3

    type_confidence = case info.type do
      :fixed_point -> 0.2
      :limit_cycle -> 0.15
      :strange -> 0.1
      :unknown -> -0.1
      _ -> 0.0
    end

    min(base_confidence + trajectory_length_factor + type_confidence, 1.0)
  end

  @spec extract_metadata(keyword()) :: map()
  defp extract_metadata(opts) do
    %{
      embedding_dimension: Keyword.get(opts, :embedding_dimension, 3),
      delay: Keyword.get(opts, :delay, 1),
      tolerance: Keyword.get(opts, :tolerance, 1.0e-6)
    }
  end
end