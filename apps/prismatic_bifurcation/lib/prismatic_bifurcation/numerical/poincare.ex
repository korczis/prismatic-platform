# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# Why: Dynamical systems Poincaré bifurcation analysis — numerical algorithm nesting.
defmodule PrismaticBifurcation.Numerical.Poincare do
  @moduledoc """
  Poincare Map Analysis for dynamical systems and bifurcation detection.

  Provides comprehensive tools for analyzing dynamical systems through Poincare
  sections, including intersection detection, first return map computation,
  fixed point analysis, periodic orbit detection, and bifurcation parameter
  variation analysis.

  ## Mathematical Background

  ### Poincare Sections

  A Poincare section is a lower-dimensional subspace transverse to the flow
  of a dynamical system. For an n-dimensional continuous system, the Poincare
  section is typically an (n-1)-dimensional hyperplane. The Poincare map P
  is defined as the mapping of intersection points:

  P: S -> S, where S is the Poincare section

  ### First Return Map

  The first return map records successive intersections of a trajectory with
  the Poincare section:

  x_{n+1} = P(x_n)

  This reduces the analysis of continuous flows to the study of discrete
  iterated maps.

  ### Fixed Points

  Fixed points of the Poincare map correspond to periodic orbits of the
  original continuous system:

  - Fixed point: P(x*) = x*  -> Period-1 orbit
  - Period-2 orbit: P(P(x*)) = x*, P(x*) != x*
  - Period-n orbit: P^n(x*) = x*, P^k(x*) != x* for k < n

  ### Stability Analysis

  The stability of periodic orbits is determined by the eigenvalues of the
  Jacobian of the Poincare map at the fixed point:

  - |eigenvalue| < 1: stable orbit
  - |eigenvalue| > 1: unstable orbit
  - |eigenvalue| = 1: bifurcation point

  ## Applications in Bifurcation Analysis

  - **Period-doubling cascades**: Detected as sequence of period-2^n bifurcations
  - **Hopf bifurcations**: Complex eigenvalues crossing unit circle
  - **Saddle-node bifurcations**: Eigenvalue crossing +1
  - **Period-doubling bifurcations**: Eigenvalue crossing -1
  - **Chaos detection**: Absence of stable periodic orbits, sensitive dependence

  ## Examples

      iex> alias PrismaticBifurcation.Numerical.Poincare
      iex> # Generate a periodic signal
      iex> trajectory = for i <- 0..999, do: [:math.sin(2 * :math.pi() * i / 50), :math.cos(2 * :math.pi() * i / 50)]
      iex> section = Poincare.define_section(:plane, %{normal: [1.0, 0.0], point: [0.0, 0.0]})
      iex> {:ok, _intersections} = Poincare.find_intersections(trajectory, section)
      iex> true
      true

  ## References

  - Strogatz, S.H. (2015). "Nonlinear Dynamics and Chaos."
  - Guckenheimer, J. & Holmes, P. (1983). "Nonlinear Oscillations, Dynamical
    Systems, and Bifurcations of Vector Fields."
  - Kuznetsov, Y.A. (2004). "Elements of Applied Bifurcation Theory."

  """

  @type state :: [float()]
  @type trajectory :: [state()]
  @type section :: map()
  @type intersection :: %{point: state(), time_index: non_neg_integer(), direction: :positive | :negative}
  @type result(t) :: {:ok, t} | {:error, atom()}

  @epsilon 1.0e-10
  @default_tolerance 1.0e-6

  # ============================================================================
  # Section Definition
  # ============================================================================

  @doc """
  Define a Poincare section for trajectory analysis.

  Supports multiple section types:
  - `:plane` - Hyperplane defined by normal vector and point
  - `:coordinate` - Section at constant value of one coordinate
  - `:radial` - Section at constant angle in phase space
  - `:custom` - User-defined section function

  ## Parameters

  - `type` - Section type atom
  - `params` - Parameters specific to section type:
    - `:plane` - `%{normal: [float], point: [float]}`
    - `:coordinate` - `%{index: integer, value: float}`
    - `:radial` - `%{angle: float, center: [float]}` (2D only)
    - `:custom` - `%{function: (state -> float)}`

  ## Returns

  Section definition map usable by other functions.

  ## Examples

      iex> section = PrismaticBifurcation.Numerical.Poincare.define_section(:plane, %{normal: [1.0, 0.0], point: [0.0, 0.0]})
      iex> section.type
      :plane

      iex> section = PrismaticBifurcation.Numerical.Poincare.define_section(:coordinate, %{index: 0, value: 0.5})
      iex> section.type
      :coordinate

      iex> PrismaticBifurcation.Numerical.Poincare.define_section(:unknown, %{})
      {:error, :unknown_section_type}

  """
  @spec define_section(atom(), map()) :: section() | {:error, atom()}
  def define_section(:plane, %{normal: normal, point: point})
      when is_list(normal) and is_list(point) do
    # Normalize the normal vector
    norm = vector_norm(normal)
    if norm < @epsilon do
      {:error, :zero_normal_vector}
    else
      normalized = Enum.map(normal, &(&1 / norm))
      %{
        type: :plane,
        normal: normalized,
        point: point,
        dimension: length(normal)
      }
    end
  end

  def define_section(:coordinate, %{index: index, value: value})
      when is_integer(index) and index >= 0 and is_number(value) do
    %{
      type: :coordinate,
      index: index,
      value: value * 1.0
    }
  end

  def define_section(:radial, %{angle: angle, center: center})
      when is_number(angle) and is_list(center) and length(center) == 2 do
    %{
      type: :radial,
      angle: angle * 1.0,
      center: center
    }
  end

  def define_section(:custom, %{function: func}) when is_function(func, 1) do
    %{
      type: :custom,
      function: func
    }
  end

  def define_section(_type, _params) do
    {:error, :unknown_section_type}
  end

  # ============================================================================
  # Intersection Detection
  # ============================================================================

  @doc """
  Find all intersections of a trajectory with a Poincare section.

  Detects crossings of the section by checking sign changes in the signed
  distance function. Uses linear interpolation for precise intersection
  point estimation.

  ## Parameters

  - `trajectory` - List of state vectors representing the trajectory
  - `section` - Section definition from `define_section/2`
  - `opts` - Options:
    - `:direction` - `:positive`, `:negative`, or `:both` (default: `:both`)
    - `:tolerance` - Tolerance for intersection detection (default: 1.0e-6)

  ## Returns

  `{:ok, [intersection]}` where each intersection contains:
  - `:point` - Interpolated intersection point
  - `:time_index` - Index in trajectory just before intersection
  - `:direction` - Direction of crossing (:positive or :negative)

  ## Examples

      iex> trajectory = for i <- 0..99, do: [:math.sin(2 * :math.pi() * i / 20), :math.cos(2 * :math.pi() * i / 20)]
      iex> section = PrismaticBifurcation.Numerical.Poincare.define_section(:coordinate, %{index: 0, value: 0.0})
      iex> {:ok, intersections} = PrismaticBifurcation.Numerical.Poincare.find_intersections(trajectory, section)
      iex> intersections != []
      true

      iex> PrismaticBifurcation.Numerical.Poincare.find_intersections([], %{type: :coordinate, index: 0, value: 0.0})
      {:error, :insufficient_data}

  """
  @spec find_intersections(trajectory(), section(), keyword()) :: result([intersection()])
  def find_intersections(trajectory, section, opts \\ [])

  def find_intersections(trajectory, section, opts) when is_list(trajectory) do
    n = length(trajectory)

    cond do
      n < 2 ->
        {:error, :insufficient_data}

      not is_map(section) ->
        {:error, :invalid_section}

      true ->
        direction_filter = Keyword.get(opts, :direction, :both)
        tolerance = Keyword.get(opts, :tolerance, @default_tolerance)

        # Compute signed distance for each point
        distances = Enum.map(trajectory, &signed_distance(&1, section))

        # Find sign changes
        intersections = trajectory
          |> Enum.zip(distances)
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.with_index()
          |> Enum.flat_map(fn {[{p1, d1}, {p2, d2}], idx} ->
            crossing_direction = detect_crossing(d1, d2, tolerance)

            if crossing_direction != nil and
               (direction_filter == :both or direction_filter == crossing_direction) do
              # Linear interpolation for intersection point
              t = if abs(d2 - d1) > @epsilon, do: abs(d1) / abs(d2 - d1), else: 0.5
              t = max(0.0, min(1.0, t))

              intersection_point = interpolate_point(p1, p2, t)

              [%{
                point: intersection_point,
                time_index: idx,
                direction: crossing_direction
              }]
            else
              []
            end
          end)

        {:ok, intersections}
    end
  end

  # ============================================================================
  # First Return Map
  # ============================================================================

  @doc """
  Compute the first return map from trajectory intersections.

  The first return map relates successive intersection points:
  x_{n+1} = P(x_n)

  ## Parameters

  - `trajectory` - Trajectory data
  - `section` - Poincare section definition
  - `opts` - Options:
    - `:direction` - Crossing direction filter (default: `:positive`)
    - `:coordinate` - Which coordinate to extract for 1D map (default: 0)

  ## Returns

  `{:ok, %{pairs: [{x_n, x_{n+1}}], map_data: [float]}}` or `{:error, reason}`

  ## Examples

      iex> trajectory = for i <- 0..199, do: [:math.sin(2 * :math.pi() * i / 20), :math.cos(2 * :math.pi() * i / 20)]
      iex> section = PrismaticBifurcation.Numerical.Poincare.define_section(:coordinate, %{index: 0, value: 0.0})
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Poincare.first_return_map(trajectory, section)
      iex> result.pairs != []
      true

  """
  @spec first_return_map(trajectory(), section(), keyword()) :: result(map())
  def first_return_map(trajectory, section, opts \\ []) do
    direction = Keyword.get(opts, :direction, :positive)
    coord_idx = Keyword.get(opts, :coordinate, 0)

    with {:ok, intersections} <- find_intersections(trajectory, section, direction: direction) do
      if length(intersections) < 2 do
        {:error, :insufficient_intersections}
      else
        # Extract coordinate values at intersections
        values = intersections
          |> Enum.map(fn %{point: point} -> Enum.at(point, coord_idx, 0.0) end)

        # Create consecutive pairs
        pairs = values
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [x_n, x_next] -> {x_n, x_next} end)

        {:ok, %{
          pairs: pairs,
          map_data: values,
          num_returns: length(pairs),
          coordinate_index: coord_idx
        }}
      end
    end
  end

  # ============================================================================
  # Fixed Point Analysis
  # ============================================================================

  @doc """
  Find fixed points of the Poincare map.

  Fixed points satisfy P(x*) = x*, corresponding to periodic orbits
  of the original continuous system.

  ## Parameters

  - `trajectory` - Trajectory data
  - `section` - Poincare section definition
  - `opts` - Options:
    - `:tolerance` - Tolerance for fixed point detection (default: 1.0e-6)
    - `:period` - Period to search for (1 = fixed point, 2 = period-2, etc.)

  ## Returns

  `{:ok, [fixed_point]}` where each fixed point contains:
  - `:point` - The fixed point coordinates
  - `:period` - The period (1 for true fixed point)
  - `:residual` - Distance from exact fixed point

  ## Examples

      iex> # Periodic trajectory should have fixed points
      iex> trajectory = for i <- 0..499, do: [:math.sin(2 * :math.pi() * i / 50), :math.cos(2 * :math.pi() * i / 50)]
      iex> section = PrismaticBifurcation.Numerical.Poincare.define_section(:coordinate, %{index: 0, value: 0.0})
      iex> {:ok, fixed_points} = PrismaticBifurcation.Numerical.Poincare.find_fixed_points(trajectory, section)
      iex> fixed_points != []
      true

  """
  @spec find_fixed_points(trajectory(), section(), keyword()) :: result([map()])
  def find_fixed_points(trajectory, section, opts \\ []) do
    tolerance = Keyword.get(opts, :tolerance, @default_tolerance)
    period = Keyword.get(opts, :period, 1)

    with {:ok, intersections} <- find_intersections(trajectory, section, direction: :positive) do
      if length(intersections) < period + 1 do
        {:error, :insufficient_intersections}
      else
        # Extract points
        points = Enum.map(intersections, & &1.point)

        # Find period-n fixed points
        fixed_points = points
          |> Enum.chunk_every(period + 1, 1, :discard)
          |> Enum.map(fn chunk ->
            first_point = hd(chunk)
            return_point = Enum.at(chunk, period)

            residual = euclidean_distance(first_point, return_point)

            %{
              point: first_point,
              return_point: return_point,
              period: period,
              residual: residual,
              is_fixed: residual < tolerance
            }
          end)
          |> Enum.filter(& &1.is_fixed)
          |> Enum.uniq_by(fn fp ->
            # Cluster nearby fixed points
            fp.point |> Enum.map(&Float.round(&1, 4))
          end)

        {:ok, fixed_points}
      end
    end
  end

  @doc """
  Analyze stability of a fixed point using local Jacobian estimation.

  Computes the Jacobian of the Poincare map at a fixed point and
  analyzes its eigenvalues for stability.

  ## Parameters

  - `trajectory` - Trajectory data
  - `section` - Poincare section definition
  - `fixed_point` - The fixed point to analyze
  - `opts` - Options:
    - `:perturbation` - Size of perturbation for Jacobian estimation

  ## Returns

  `{:ok, %{eigenvalues: [complex], stability: atom, jacobian: [[float]]}}`

  ## Examples

      iex> trajectory = for i <- 0..999, do: [:math.sin(2 * :math.pi() * i / 50), :math.cos(2 * :math.pi() * i / 50)]
      iex> section = PrismaticBifurcation.Numerical.Poincare.define_section(:coordinate, %{index: 0, value: 0.0})
      iex> {:ok, fixed_points} = PrismaticBifurcation.Numerical.Poincare.find_fixed_points(trajectory, section)
      iex> case fixed_points do
      ...>   [fp | _] -> {:ok, _} = PrismaticBifurcation.Numerical.Poincare.analyze_stability(trajectory, section, fp.point)
      ...>   [] -> :no_fixed_points
      ...> end != :error
      true

  """
  @spec analyze_stability(trajectory(), section(), state(), keyword()) :: result(map())
  def analyze_stability(trajectory, section, fixed_point, opts \\ []) do
    perturbation = Keyword.get(opts, :perturbation, 1.0e-4)

    with {:ok, intersections} <- find_intersections(trajectory, section, direction: :positive) do
      if length(intersections) < 3 do
        {:error, :insufficient_intersections}
      else
        points = Enum.map(intersections, & &1.point)
        dim = length(fixed_point)

        # Estimate Jacobian using nearby points
        jacobian = estimate_map_jacobian(points, fixed_point, dim, perturbation)

        # Compute eigenvalues (for 1D or 2D)
        eigenvalues = compute_eigenvalues(jacobian)

        # Determine stability
        stability = classify_stability(eigenvalues)

        {:ok, %{
          fixed_point: fixed_point,
          jacobian: jacobian,
          eigenvalues: eigenvalues,
          stability: stability,
          spectral_radius: Enum.map(eigenvalues, &abs_complex/1) |> Enum.max(fn -> 0.0 end)
        }}
      end
    end
  end

  # ============================================================================
  # Periodic Orbit Detection
  # ============================================================================

  @doc """
  Detect periodic orbits up to a specified maximum period.

  Searches for period-1, period-2, ..., period-n orbits by analyzing
  the Poincare map iterates.

  ## Parameters

  - `trajectory` - Trajectory data
  - `section` - Poincare section definition
  - `opts` - Options:
    - `:max_period` - Maximum period to search for (default: 8)
    - `:tolerance` - Tolerance for orbit detection (default: 1.0e-4)

  ## Returns

  `{:ok, [orbit]}` where each orbit contains:
  - `:period` - The orbit period
  - `:points` - Points on the orbit
  - `:residual` - Closure residual

  ## Examples

      iex> # Simple periodic trajectory
      iex> trajectory = for i <- 0..999, do: [:math.sin(2 * :math.pi() * i / 50), :math.cos(2 * :math.pi() * i / 50)]
      iex> section = PrismaticBifurcation.Numerical.Poincare.define_section(:coordinate, %{index: 0, value: 0.0})
      iex> {:ok, orbits} = PrismaticBifurcation.Numerical.Poincare.detect_periodic_orbits(trajectory, section)
      iex> is_list(orbits)
      true

  """
  @spec detect_periodic_orbits(trajectory(), section(), keyword()) :: result([map()])
  def detect_periodic_orbits(trajectory, section, opts \\ []) do
    max_period = Keyword.get(opts, :max_period, 8)
    tolerance = Keyword.get(opts, :tolerance, 1.0e-4)

    with {:ok, intersections} <- find_intersections(trajectory, section, direction: :positive) do
      if length(intersections) < max_period + 1 do
        {:error, :insufficient_intersections}
      else
        points = Enum.map(intersections, & &1.point)

        # Search for orbits of each period
        orbits = for period <- 1..max_period do
          find_orbits_of_period(points, period, tolerance)
        end
        |> List.flatten()
        |> Enum.sort_by(& &1.period)

        {:ok, orbits}
      end
    end
  end

  # ============================================================================
  # Bifurcation Parameter Variation
  # ============================================================================

  @doc """
  Analyze bifurcations by varying a system parameter.

  Computes Poincare map fixed points and their stability across a
  range of parameter values to construct a bifurcation diagram.

  ## Parameters

  - `trajectory_generator` - Function `(parameter -> trajectory)` that generates
    trajectory for given parameter value
  - `section` - Poincare section definition
  - `param_range` - `{min, max, steps}` for parameter sweep
  - `opts` - Options:
    - `:transient_skip` - Number of initial intersections to skip (default: 50)
    - `:sample_count` - Number of intersections to sample (default: 100)
    - `:coordinate` - Coordinate index for bifurcation diagram (default: 0)

  ## Returns

  `{:ok, %{parameter_values: [float], bifurcation_data: [[float]]}}`

  ## Examples

      iex> # Logistic map example
      iex> generator = fn r ->
      ...>   Enum.reduce(1..299, [[0.1]], fn _, [[x | _] = acc] ->
      ...>     [[r * x * (1 - x) | acc]]
      ...>   end) |> hd() |> Enum.reverse() |> Enum.map(&[&1])
      ...> end
      iex> section = PrismaticBifurcation.Numerical.Poincare.define_section(:coordinate, %{index: 0, value: 0.5})
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Poincare.bifurcation_diagram(generator, section, {2.5, 4.0, 10})
      iex> length(result.parameter_values) == 10
      true

  """
  @spec bifurcation_diagram((float() -> trajectory()), section(), {float(), float(), pos_integer()}, keyword()) :: result(map())
  def bifurcation_diagram(trajectory_generator, section, {param_min, param_max, steps}, opts \\ [])
      when is_function(trajectory_generator, 1) and is_number(param_min) and
           is_number(param_max) and is_integer(steps) and steps > 0 do

    transient_skip = Keyword.get(opts, :transient_skip, 50)
    sample_count = Keyword.get(opts, :sample_count, 100)
    coord_idx = Keyword.get(opts, :coordinate, 0)

    step_size = if steps > 1, do: (param_max - param_min) / (steps - 1), else: 0.0

    results = for i <- 0..(steps - 1) do
      param = param_min + i * step_size
      trajectory = trajectory_generator.(param)

      case find_intersections(trajectory, section, direction: :both) do
        {:ok, intersections} when length(intersections) > transient_skip ->
          # Skip transients and sample remaining points
          sampled = intersections
            |> Enum.drop(transient_skip)
            |> Enum.take(sample_count)
            |> Enum.map(fn %{point: point} -> Enum.at(point, coord_idx, 0.0) end)

          {param, sampled}

        _ ->
          {param, []}
      end
    end

    {params, data} = Enum.unzip(results)

    {:ok, %{
      parameter_values: params,
      bifurcation_data: data,
      coordinate_index: coord_idx,
      transient_skip: transient_skip,
      sample_count: sample_count
    }}
  end

  @doc """
  Detect bifurcation points from a bifurcation diagram.

  Analyzes changes in the number and stability of fixed points to
  identify bifurcation locations.

  ## Parameters

  - `bifurcation_result` - Result from `bifurcation_diagram/4`
  - `opts` - Options:
    - `:tolerance` - Tolerance for detecting changes (default: 0.01)

  ## Returns

  `{:ok, [bifurcation]}` where each bifurcation contains:
  - `:parameter` - Parameter value at bifurcation
  - `:type` - Estimated bifurcation type
  - `:period_before` - Apparent period before bifurcation
  - `:period_after` - Apparent period after bifurcation

  ## Examples

      iex> bifurcation_data = %{
      ...>   parameter_values: [2.5, 3.0, 3.5, 4.0],
      ...>   bifurcation_data: [[0.6], [0.6, 0.7], [0.5, 0.8], [0.3, 0.4, 0.7, 0.9]]
      ...> }
      iex> {:ok, bifurcations} = PrismaticBifurcation.Numerical.Poincare.detect_bifurcations(bifurcation_data)
      iex> is_list(bifurcations)
      true

  """
  @spec detect_bifurcations(map(), keyword()) :: result([map()])
  def detect_bifurcations(%{parameter_values: params, bifurcation_data: data}, opts \\ []) do
    tolerance = Keyword.get(opts, :tolerance, 0.01)

    # Analyze period changes
    period_estimates = Enum.map(data, fn values ->
      estimate_period_from_values(values, tolerance)
    end)

    # Find parameter values where period changes
    bifurcations = params
      |> Enum.zip(period_estimates)
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.flat_map(fn [{p1, period1}, {p2, period2}] ->
        if period1 != period2 do
          bifurcation_type = classify_bifurcation(period1, period2)

          [%{
            parameter: (p1 + p2) / 2,
            parameter_range: {p1, p2},
            type: bifurcation_type,
            period_before: period1,
            period_after: period2
          }]
        else
          []
        end
      end)

    {:ok, bifurcations}
  end

  # ============================================================================
  # Return Time Analysis
  # ============================================================================

  @doc """
  Compute statistics of return times to the Poincare section.

  Return times are the intervals between successive crossings of the section.

  ## Parameters

  - `trajectory` - Trajectory data
  - `section` - Poincare section definition
  - `opts` - Options:
    - `:direction` - Crossing direction (default: `:positive`)

  ## Returns

  `{:ok, %{return_times: [int], mean: float, std: float, histogram: map}}`

  ## Examples

      iex> trajectory = for i <- 0..999, do: [:math.sin(2 * :math.pi() * i / 50), :math.cos(2 * :math.pi() * i / 50)]
      iex> section = PrismaticBifurcation.Numerical.Poincare.define_section(:coordinate, %{index: 0, value: 0.0})
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Poincare.return_time_statistics(trajectory, section)
      iex> result.mean > 0
      true

  """
  @spec return_time_statistics(trajectory(), section(), keyword()) :: result(map())
  def return_time_statistics(trajectory, section, opts \\ []) do
    direction = Keyword.get(opts, :direction, :positive)

    with {:ok, intersections} <- find_intersections(trajectory, section, direction: direction) do
      if length(intersections) < 2 do
        {:error, :insufficient_intersections}
      else
        # Compute return times (time indices between intersections)
        time_indices = Enum.map(intersections, & &1.time_index)

        return_times = time_indices
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [t1, t2] -> t2 - t1 end)

        if return_times == [] do
          {:error, :insufficient_intersections}
        else
          mean = Enum.sum(return_times) / length(return_times)
          variance = return_times
            |> Enum.map(fn t -> :math.pow(t - mean, 2) end)
            |> Enum.sum()
            |> Kernel./(length(return_times))
          std = :math.sqrt(variance)

          # Build histogram
          histogram = return_times
            |> Enum.frequencies()
            |> Map.new()

          {:ok, %{
            return_times: return_times,
            mean: mean,
            std: std,
            min: Enum.min(return_times),
            max: Enum.max(return_times),
            histogram: histogram,
            coefficient_of_variation: if(mean > @epsilon, do: std / mean, else: 0.0)
          }}
        end
      end
    end
  end

  # ============================================================================
  # Winding Number Analysis
  # ============================================================================

  @doc """
  Compute the winding number for trajectories on a torus or in 2D phase space.

  The winding number measures the average rotation per return.

  ## Parameters

  - `trajectory` - Trajectory data (2D)
  - `section` - Poincare section definition
  - `center` - Center point for angle measurement (default: [0.0, 0.0])

  ## Returns

  `{:ok, %{winding_number: float, rotation_angles: [float]}}`

  ## Examples

      iex> # Circular trajectory should have rational winding number
      iex> trajectory = for i <- 0..999, do: [:math.sin(2 * :math.pi() * i / 50), :math.cos(2 * :math.pi() * i / 50)]
      iex> section = PrismaticBifurcation.Numerical.Poincare.define_section(:coordinate, %{index: 0, value: 0.0})
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Poincare.winding_number(trajectory, section)
      iex> is_float(result.winding_number)
      true

  """
  @spec winding_number(trajectory(), section(), keyword()) :: result(map())
  def winding_number(trajectory, section, opts \\ []) do
    center = Keyword.get(opts, :center, [0.0, 0.0])

    with {:ok, intersections} <- find_intersections(trajectory, section, direction: :positive) do
      if length(intersections) < 2 do
        {:error, :insufficient_intersections}
      else
        # Compute angles relative to center
        angles = intersections
          |> Enum.map(fn %{point: point} ->
            dx = Enum.at(point, 0, 0.0) - Enum.at(center, 0, 0.0)
            dy = Enum.at(point, 1, 0.0) - Enum.at(center, 1, 0.0)
            :math.atan2(dy, dx)
          end)

        # Unwrap angles to handle 2*pi jumps
        unwrapped = unwrap_angles(angles)

        # Compute rotation per return
        rotations = unwrapped
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [a1, a2] -> a2 - a1 end)

        if rotations == [] do
          {:error, :insufficient_intersections}
        else
          mean_rotation = Enum.sum(rotations) / length(rotations)
          winding = mean_rotation / (2 * :math.pi())

          {:ok, %{
            winding_number: winding,
            mean_rotation: mean_rotation,
            rotation_angles: rotations,
            num_returns: length(rotations)
          }}
        end
      end
    end
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  @spec signed_distance(state(), section()) :: float()
  defp signed_distance(point, %{type: :plane, normal: normal, point: section_point}) do
    # Signed distance from point to plane: (point - section_point) . normal
    diff = vector_subtract(point, section_point)
    dot_product(diff, normal)
  end

  defp signed_distance(point, %{type: :coordinate, index: idx, value: value}) do
    Enum.at(point, idx, 0.0) - value
  end

  defp signed_distance(point, %{type: :radial, angle: angle, center: center}) do
    dx = Enum.at(point, 0, 0.0) - Enum.at(center, 0, 0.0)
    dy = Enum.at(point, 1, 0.0) - Enum.at(center, 1, 0.0)
    point_angle = :math.atan2(dy, dx)
    # Signed angular distance
    normalize_angle(point_angle - angle)
  end

  defp signed_distance(point, %{type: :custom, function: func}) do
    func.(point)
  end

  defp signed_distance(_point, _section), do: 0.0

  @spec detect_crossing(float(), float(), float()) :: :positive | :negative | nil
  defp detect_crossing(d1, d2, tolerance) do
    cond do
      d1 < -tolerance and d2 > tolerance -> :positive
      d1 > tolerance and d2 < -tolerance -> :negative
      d1 <= 0 and d2 > tolerance -> :positive
      d1 >= 0 and d2 < -tolerance -> :negative
      true -> nil
    end
  end

  @spec interpolate_point(state(), state(), float()) :: state()
  defp interpolate_point(p1, p2, t) do
    Enum.zip(p1, p2)
    |> Enum.map(fn {a, b} -> a + t * (b - a) end)
  end

  @spec vector_subtract(state(), state()) :: state()
  defp vector_subtract(v1, v2) do
    v2_padded = v2 ++ List.duplicate(0.0, max(0, length(v1) - length(v2)))
    Enum.zip(v1, v2_padded)
    |> Enum.map(fn {a, b} -> a - b end)
  end

  @spec dot_product(state(), state()) :: float()
  defp dot_product(v1, v2) do
    Enum.zip(v1, v2)
    |> Enum.reduce(0.0, fn {a, b}, acc -> acc + a * b end)
  end

  @spec vector_norm(state()) :: float()
  defp vector_norm(v) do
    v |> Enum.map(&(&1 * &1)) |> Enum.sum() |> :math.sqrt()
  end

  @spec euclidean_distance(state(), state()) :: float()
  defp euclidean_distance(v1, v2) do
    vector_subtract(v1, v2) |> vector_norm()
  end

  @spec normalize_angle(float()) :: float()
  defp normalize_angle(angle) do
    a = :math.fmod(angle + :math.pi(), 2 * :math.pi())
    if a < 0, do: a + :math.pi(), else: a - :math.pi()
  end

  @spec unwrap_angles([float()]) :: [float()]
  defp unwrap_angles([]), do: []
  defp unwrap_angles([first | rest]) do
    {unwrapped, _} = Enum.reduce(rest, {[first], first}, fn angle, {acc, prev} ->
      diff = angle - prev
      # Correct for 2*pi jumps
      corrected = cond do
        diff > :math.pi() -> angle - 2 * :math.pi()
        diff < -:math.pi() -> angle + 2 * :math.pi()
        true -> angle
      end
      {acc ++ [corrected], corrected}
    end)
    unwrapped
  end

  @spec find_orbits_of_period([state()], pos_integer(), float()) :: [map()]
  defp find_orbits_of_period(points, period, tolerance) do
    if length(points) < period + 1 do
      []
    else
      points
      |> Enum.chunk_every(period + 1, 1, :discard)
      |> Enum.filter(fn chunk ->
        first = hd(chunk)
        last = Enum.at(chunk, period)
        euclidean_distance(first, last) < tolerance
      end)
      |> Enum.map(fn chunk ->
        orbit_points = Enum.take(chunk, period)
        residual = euclidean_distance(hd(chunk), Enum.at(chunk, period))

        %{
          period: period,
          points: orbit_points,
          residual: residual
        }
      end)
      |> Enum.uniq_by(fn orbit ->
        # Cluster similar orbits
        orbit.points |> hd() |> Enum.map(&Float.round(&1, 3))
      end)
    end
  end

  @spec estimate_map_jacobian([state()], state(), pos_integer(), float()) :: [[float()]]
  defp estimate_map_jacobian(points, fixed_point, dim, perturbation) do
    # Find points near the fixed point
    near_points = points
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.filter(fn [p, _] ->
        euclidean_distance(p, fixed_point) < perturbation * 10
      end)
      |> Enum.take(dim * 3)

    if length(near_points) < dim do
      # Return identity if not enough data
      identity_matrix(dim)
    else
      # Estimate Jacobian using finite differences
      for i <- 0..(dim - 1) do
        for j <- 0..(dim - 1) do
          deltas = for [p1, p2] <- near_points do
            dx = Enum.at(p1, j, 0.0) - Enum.at(fixed_point, j, 0.0)
            dy = Enum.at(p2, i, 0.0) - Enum.at(p1, i, 0.0)
            if abs(dx) > perturbation, do: dy / dx, else: nil
          end
          |> Enum.reject(&is_nil/1)

          if deltas != [], do: Enum.sum(deltas) / length(deltas), else: 0.0
        end
      end
    end
  end

  @spec compute_eigenvalues([[float()]]) :: [float() | {float(), float()}]
  defp compute_eigenvalues(matrix) do
    case length(matrix) do
      1 ->
        [Enum.at(Enum.at(matrix, 0, [0.0]), 0, 0.0)]

      2 ->
        # 2x2 eigenvalue computation
        [[a, b], [c, d]] = matrix
        trace = a + d
        det = a * d - b * c

        discriminant = trace * trace - 4 * det

        if discriminant >= 0 do
          sqrt_disc = :math.sqrt(discriminant)
          [(trace + sqrt_disc) / 2, (trace - sqrt_disc) / 2]
        else
          # Complex eigenvalues
          real = trace / 2
          imag = :math.sqrt(-discriminant) / 2
          [{real, imag}, {real, -imag}]
        end

      _ ->
        # For higher dimensions, return diagonal approximation
        Enum.with_index(matrix)
        |> Enum.map(fn {row, i} -> Enum.at(row, i, 0.0) end)
    end
  end

  @spec abs_complex(float() | {float(), float()}) :: float()
  defp abs_complex({real, imag}), do: :math.sqrt(real * real + imag * imag)
  defp abs_complex(x) when is_number(x), do: abs(x)

  @spec classify_stability([float() | {float(), float()}]) :: atom()
  defp classify_stability(eigenvalues) do
    magnitudes = Enum.map(eigenvalues, &abs_complex/1)
    max_magnitude = Enum.max(magnitudes, fn -> 0.0 end)

    cond do
      max_magnitude < 1.0 - @default_tolerance -> :stable
      max_magnitude > 1.0 + @default_tolerance -> :unstable
      true -> :marginal
    end
  end

  @spec estimate_period_from_values([float()], float()) :: pos_integer() | :chaos
  defp estimate_period_from_values(values, _tolerance) when length(values) < 2 do
    1
  end

  defp estimate_period_from_values(values, tolerance) do
    unique_values = values
      |> Enum.uniq_by(&Float.round(&1, -round(:math.log10(tolerance))))
      |> length()

    cond do
      unique_values == 1 -> 1
      unique_values == 2 -> 2
      unique_values <= 4 -> unique_values
      unique_values <= 8 -> unique_values
      true -> :chaos
    end
  end

  @spec classify_bifurcation(pos_integer() | :chaos, pos_integer() | :chaos) :: atom()
  defp classify_bifurcation(period1, period2) do
    cond do
      period1 == :chaos or period2 == :chaos -> :crisis
      period2 == period1 * 2 -> :period_doubling
      period1 == period2 * 2 -> :inverse_period_doubling
      period1 == 1 and period2 > 1 -> :hopf
      period2 == 1 and period1 > 1 -> :inverse_hopf
      true -> :unknown
    end
  end

  @spec identity_matrix(pos_integer()) :: [[float()]]
  defp identity_matrix(n) do
    for i <- 0..(n - 1) do
      for j <- 0..(n - 1) do
        if i == j, do: 1.0, else: 0.0
      end
    end
  end
end
