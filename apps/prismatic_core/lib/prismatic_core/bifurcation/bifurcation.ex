defmodule PrismaticCore.Bifurcation do
  @moduledoc """
  Bifurcation Theory Core Module for Prismatic Platform.

  Provides mathematical tools for analyzing qualitative changes in dynamical systems
  as parameters vary. This is a critical component for:

  - Multi-agent stability analysis
  - OSINT intelligence tipping point detection
  - Monte Carlo risk assessment
  - Graph database phase transition analysis

  ## Overview

  Bifurcation theory studies how the structure of a dynamical system changes as
  control parameters cross critical values. This module implements:

  - **Local bifurcations**: Saddle-node, transcritical, pitchfork, Hopf
  - **Stability analysis**: Equilibrium classification via eigenvalues
  - **Bifurcation detection**: Automatic identification of critical points
  - **Normal forms**: Canonical representations of bifurcations

  ## Usage

      # Analyze saddle-node bifurcation
      iex> PrismaticCore.Bifurcation.saddle_node_equilibria(0.25)
      {:ok, [0.5, -0.5]}

      iex> PrismaticCore.Bifurcation.saddle_node_equilibria(-0.25)
      {:ok, []}

      # Classify equilibrium stability
      iex> jacobian = [[0.5, 0.0], [0.0, -1.0]]
      iex> PrismaticCore.Bifurcation.classify_equilibrium(jacobian)
      {:saddle, %{stable_dim: 1, unstable_dim: 1}}

  ## Mathematical Background

  A bifurcation occurs in a parameterized system `dx/dt = f(x, μ)` when the
  qualitative structure of solutions changes as `μ` passes through a critical
  value `μ_c`. The main types are:

  | Type | Normal Form | Behavior |
  |------|-------------|----------|
  | Saddle-node | `μ - x²` | Equilibria created/destroyed |
  | Transcritical | `μx - x²` | Stability exchange |
  | Pitchfork | `μx - x³` | Symmetry breaking |
  | Hopf | `(μ + iω)z + c|z|²z` | Oscillation emergence |

  ## References

  - Kuznetsov, Y. A. (2004). *Elements of Applied Bifurcation Theory*
  - Strogatz, S. H. (2018). *Nonlinear Dynamics and Chaos*

  ## See Also

  - `PrismaticCore.Bifurcation.SaddleNode` - Saddle-node analysis
  - `PrismaticCore.Bifurcation.Hopf` - Hopf bifurcation analysis
  - `PrismaticCore.Bifurcation.Stability` - Stability classification
  - `PrismaticCore.Bifurcation.Detection` - Bifurcation detection
  """

  alias PrismaticCore.Bifurcation.{SaddleNode, Transcritical, Pitchfork, Hopf, Stability}

  @type equilibrium :: list(float())
  @type parameter :: float()
  @type stability_type :: :stable | :unstable | :saddle | :center | :unknown
  @type bifurcation_type :: :saddle_node | :transcritical | :pitchfork | :hopf | :global | :unknown

  @doc """
  Compute equilibria of saddle-node normal form: dx/dt = μ - x².

  ## Parameters

  - `mu` - Bifurcation parameter

  ## Returns

  - `{:ok, equilibria}` - List of equilibrium points (0, 1, or 2)
  - `{:error, reason}` - If computation fails

  ## Examples

      iex> PrismaticCore.Bifurcation.saddle_node_equilibria(1.0)
      {:ok, [1.0, -1.0]}

      iex> PrismaticCore.Bifurcation.saddle_node_equilibria(0.0)
      {:ok, [0.0]}

      iex> PrismaticCore.Bifurcation.saddle_node_equilibria(-1.0)
      {:ok, []}
  """
  @spec saddle_node_equilibria(parameter()) :: {:ok, list(float())} | {:error, term()}
  defdelegate saddle_node_equilibria(mu), to: SaddleNode, as: :equilibria

  @doc """
  Analyze stability of saddle-node equilibria.

  ## Parameters

  - `mu` - Bifurcation parameter

  ## Returns

  Map with equilibria and their stability classifications.

  ## Examples

      iex> result = PrismaticCore.Bifurcation.analyze_saddle_node(1.0)
      iex> result.equilibria
      [1.0, -1.0]
      iex> result.stability
      [:stable, :unstable]
  """
  @spec analyze_saddle_node(parameter()) :: map()
  defdelegate analyze_saddle_node(mu), to: SaddleNode, as: :analyze

  @doc """
  Compute equilibria of transcritical normal form: dx/dt = μx - x².

  Always returns two equilibria: x = 0 and x = μ.

  ## Parameters

  - `mu` - Bifurcation parameter

  ## Returns

  - `{:ok, [0.0, mu]}` - The two equilibria

  ## Examples

      iex> PrismaticCore.Bifurcation.transcritical_equilibria(2.0)
      {:ok, [0.0, 2.0]}
  """
  @spec transcritical_equilibria(parameter()) :: {:ok, list(float())}
  defdelegate transcritical_equilibria(mu), to: Transcritical, as: :equilibria

  @doc """
  Analyze transcritical bifurcation including stability exchange.

  ## Parameters

  - `mu` - Bifurcation parameter

  ## Returns

  Map with equilibria, stability, and exchange information.
  """
  @spec analyze_transcritical(parameter()) :: map()
  defdelegate analyze_transcritical(mu), to: Transcritical, as: :analyze

  @doc """
  Compute equilibria of pitchfork normal form.

  Supercritical: dx/dt = μx - x³
  Subcritical: dx/dt = μx + x³

  ## Parameters

  - `mu` - Bifurcation parameter
  - `type` - `:supercritical` or `:subcritical` (default: `:supercritical`)

  ## Returns

  - `{:ok, equilibria}` - List of equilibrium points

  ## Examples

      iex> PrismaticCore.Bifurcation.pitchfork_equilibria(1.0, :supercritical)
      {:ok, [0.0, 1.0, -1.0]}

      iex> PrismaticCore.Bifurcation.pitchfork_equilibria(-1.0, :supercritical)
      {:ok, [0.0]}
  """
  @spec pitchfork_equilibria(parameter(), :supercritical | :subcritical) ::
          {:ok, list(float())}
  defdelegate pitchfork_equilibria(mu, type \\ :supercritical), to: Pitchfork, as: :equilibria

  @doc """
  Analyze pitchfork bifurcation including symmetry breaking.
  """
  @spec analyze_pitchfork(parameter(), :supercritical | :subcritical) :: map()
  defdelegate analyze_pitchfork(mu, type \\ :supercritical), to: Pitchfork, as: :analyze

  @doc """
  Compute Hopf bifurcation limit cycle amplitude.

  For supercritical Hopf with normal form dr/dt = μr - r³,
  the limit cycle amplitude is √μ for μ > 0.

  ## Parameters

  - `mu` - Bifurcation parameter
  - `opts` - Options including `:type` (default: `:supercritical`)

  ## Returns

  - `{:ok, amplitude}` - Limit cycle amplitude
  - `{:ok, nil}` - No limit cycle exists

  ## Examples

      iex> PrismaticCore.Bifurcation.hopf_amplitude(4.0)
      {:ok, 2.0}

      iex> PrismaticCore.Bifurcation.hopf_amplitude(-1.0)
      {:ok, nil}
  """
  @spec hopf_amplitude(parameter(), keyword()) :: {:ok, float() | nil}
  defdelegate hopf_amplitude(mu, opts \\ []), to: Hopf, as: :amplitude

  @doc """
  Analyze Hopf bifurcation including frequency and stability.
  """
  @spec analyze_hopf(parameter(), float(), keyword()) :: map()
  defdelegate analyze_hopf(mu, omega, opts \\ []), to: Hopf, as: :analyze

  @doc """
  Classify equilibrium stability from Jacobian eigenvalues.

  ## Parameters

  - `jacobian` - Jacobian matrix at equilibrium (list of lists)

  ## Returns

  - `{type, metadata}` - Stability type and additional information

  ## Stability Types

  - `:stable` - All eigenvalues have negative real parts
  - `:unstable` - All eigenvalues have positive real parts
  - `:saddle` - Mixed signs (some positive, some negative)
  - `:center` - Pure imaginary eigenvalues
  - `:unknown` - Cannot determine

  ## Examples

      iex> PrismaticCore.Bifurcation.classify_equilibrium([[-1.0]])
      {:stable, %{eigenvalues: [-1.0], stable_dim: 1, unstable_dim: 0}}

      iex> PrismaticCore.Bifurcation.classify_equilibrium([[1.0, 0.0], [0.0, -1.0]])
      {:saddle, %{eigenvalues: [1.0, -1.0], stable_dim: 1, unstable_dim: 1}}
  """
  @spec classify_equilibrium(list(list(float()))) :: {stability_type(), map()}
  defdelegate classify_equilibrium(jacobian), to: Stability, as: :classify

  @doc """
  Compute stability margin (distance to instability boundary).

  The stability margin is the minimum real part magnitude among eigenvalues.
  A small stability margin indicates the system is near a bifurcation.

  ## Parameters

  - `jacobian` - Jacobian matrix at equilibrium

  ## Returns

  - `{:ok, margin}` - Positive margin indicates stability
  - `{:error, reason}` - If computation fails

  ## Examples

      iex> PrismaticCore.Bifurcation.stability_margin([[-0.1]])
      {:ok, 0.1}
  """
  @spec stability_margin(list(list(float()))) :: {:ok, float()} | {:error, term()}
  defdelegate stability_margin(jacobian), to: Stability, as: :margin

  @doc """
  Detect bifurcation type from eigenvalue configuration.

  ## Parameters

  - `eigenvalues` - List of eigenvalues (real or complex)
  - `tolerance` - Threshold for "on imaginary axis" (default: 1.0e-10)

  ## Returns

  - `{:ok, type, metadata}` - Bifurcation type detected
  - `{:ok, :none, %{}}` - No bifurcation (hyperbolic equilibrium)

  ## Examples

      iex> PrismaticCore.Bifurcation.detect_bifurcation_type([0.0, -1.0])
      {:ok, :static, %{zero_eigenvalues: 1}}

      iex> PrismaticCore.Bifurcation.detect_bifurcation_type([{0.0, 1.0}, {0.0, -1.0}])
      {:ok, :hopf, %{frequency: 1.0}}
  """
  @spec detect_bifurcation_type(list(float() | {float(), float()}), float()) ::
          {:ok, bifurcation_type() | :none | :static, map()}
  defdelegate detect_bifurcation_type(eigenvalues, tolerance \\ 1.0e-10),
    to: Stability,
    as: :detect_bifurcation

  @doc """
  Compute bifurcation diagram data for visualization.

  Traces equilibrium branches as parameter varies, detecting
  bifurcation points and stability changes.

  ## Parameters

  - `dynamics_fn` - Function `(x, mu) -> dx/dt`
  - `jacobian_fn` - Function `(x, mu) -> Jacobian matrix`
  - `mu_range` - Parameter range `{mu_min, mu_max}`
  - `opts` - Options:
    - `:resolution` - Number of parameter values (default: 100)
    - `:x_range` - State space range `{x_min, x_max}` (default: `{-10, 10}`)
    - `:tolerance` - Root-finding tolerance (default: 1.0e-10)

  ## Returns

  Map with:
  - `:points` - List of `{mu, x, stability}` tuples
  - `:bifurcations` - Detected bifurcation points
  - `:branches` - Grouped equilibrium branches

  ## Examples

      iex> dynamics = fn x, mu -> mu - x * x end
      iex> jacobian = fn x, _mu -> [[-2 * x]] end
      iex> result = PrismaticCore.Bifurcation.bifurcation_diagram(dynamics, jacobian, {-1, 2})
      iex> length(result.points) > 0
      true
  """
  @spec bifurcation_diagram(
          (float(), float() -> float()),
          (float(), float() -> list(list(float()))),
          {float(), float()},
          keyword()
        ) :: map()
  def bifurcation_diagram(dynamics_fn, jacobian_fn, {mu_min, mu_max}, opts \\ []) do
    resolution = Keyword.get(opts, :resolution, 100)
    {x_min, x_max} = Keyword.get(opts, :x_range, {-10.0, 10.0})
    tolerance = Keyword.get(opts, :tolerance, 1.0e-10)

    mu_values = linspace(mu_min, mu_max, resolution)

    points =
      mu_values
      |> Enum.flat_map(fn mu ->
        equilibria = find_equilibria(dynamics_fn, mu, {x_min, x_max}, tolerance)

        Enum.map(equilibria, fn x ->
          jacobian = jacobian_fn.(x, mu)
          {stability, _meta} = classify_equilibrium(jacobian)
          %{mu: mu, x: x, stability: stability}
        end)
      end)

    bifurcations = detect_bifurcation_points(points)
    branches = group_into_branches(points)

    %{
      points: points,
      bifurcations: bifurcations,
      branches: branches,
      parameter_range: {mu_min, mu_max},
      resolution: resolution
    }
  end

  @doc """
  Find equilibria of a 1D dynamical system.

  Uses grid search followed by Newton-Raphson refinement.

  ## Parameters

  - `dynamics_fn` - Function `(x, mu) -> dx/dt`
  - `mu` - Parameter value
  - `x_range` - Search range `{x_min, x_max}`
  - `tolerance` - Convergence tolerance

  ## Returns

  List of equilibrium points.
  """
  @spec find_equilibria(
          (float(), float() -> float()),
          float(),
          {float(), float()},
          float()
        ) :: list(float())
  def find_equilibria(dynamics_fn, mu, {x_min, x_max}, tolerance \\ 1.0e-10) do
    # Grid search for sign changes
    grid = linspace(x_min, x_max, 100)

    sign_changes =
      grid
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.filter(fn [x1, x2] ->
        f1 = dynamics_fn.(x1, mu)
        f2 = dynamics_fn.(x2, mu)
        f1 * f2 < 0 or abs(f1) < tolerance or abs(f2) < tolerance
      end)
      |> Enum.map(fn [x1, x2] -> (x1 + x2) / 2 end)

    # Refine with Newton-Raphson
    sign_changes
    |> Enum.map(&newton_raphson(dynamics_fn, mu, &1, tolerance))
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq_by(&Float.round(&1, 8))
    |> Enum.sort()
  end

  # Newton-Raphson root finding
  defp newton_raphson(f, mu, x0, tolerance, max_iter \\ 50) do
    do_newton(f, mu, x0, tolerance, max_iter)
  end

  defp do_newton(_f, _mu, _x, _tol, 0), do: nil

  defp do_newton(f, mu, x, tol, iter) do
    fx = f.(x, mu)

    if abs(fx) < tol do
      x
    else
      # Numerical derivative
      h = 1.0e-8
      dfx = (f.(x + h, mu) - f.(x - h, mu)) / (2 * h)

      if abs(dfx) < 1.0e-14 do
        nil
      else
        x_new = x - fx / dfx
        do_newton(f, mu, x_new, tol, iter - 1)
      end
    end
  end

  # Detect bifurcation points from stability changes
  defp detect_bifurcation_points(points) do
    points
    |> Enum.sort_by(& &1.mu)
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [p1, p2] ->
      p1.stability != p2.stability or abs(p1.x - p2.x) > 0.5
    end)
    |> Enum.map(fn [p1, p2] ->
      %{
        mu: (p1.mu + p2.mu) / 2,
        type: infer_bifurcation_type(p1, p2),
        from_stability: p1.stability,
        to_stability: p2.stability
      }
    end)
  end

  defp infer_bifurcation_type(p1, p2) do
    cond do
      p1.stability == :stable and p2.stability == :unstable -> :possible_hopf_or_static
      p1.stability != p2.stability -> :stability_change
      true -> :branch_change
    end
  end

  # Group points into continuous branches
  defp group_into_branches(points) do
    points
    |> Enum.sort_by(&{&1.mu, &1.x})
    |> Enum.chunk_while(
      [],
      fn point, acc ->
        case acc do
          [] ->
            {:cont, [point]}

          [prev | _] ->
            if abs(point.x - prev.x) < 0.5 and point.mu - prev.mu < 0.1 do
              {:cont, [point | acc]}
            else
              {:cont, Enum.reverse(acc), [point]}
            end
        end
      end,
      fn acc -> {:cont, Enum.reverse(acc), []} end
    )
  end

  @doc """
  Generate linearly spaced values.

  ## Parameters

  - `start` - Start value
  - `stop` - End value
  - `n` - Number of points

  ## Returns

  List of `n` evenly spaced values from `start` to `stop`.

  ## Examples

      iex> PrismaticCore.Bifurcation.linspace(0, 1, 5)
      [0.0, 0.25, 0.5, 0.75, 1.0]
  """
  @spec linspace(number(), number(), pos_integer()) :: list(float())
  def linspace(start, stop, n) when n > 1 do
    step = (stop - start) / (n - 1)
    Enum.map(0..(n - 1), fn i -> start + i * step end)
  end

  def linspace(start, _stop, 1), do: [start * 1.0]
end
