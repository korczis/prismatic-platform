defmodule PrismaticCore.Bifurcation.SaddleNode do
  @moduledoc """
  Saddle-Node Bifurcation Analysis.

  The saddle-node bifurcation (also called fold, tangent, or turning point bifurcation)
  is the basic mechanism by which equilibria are created or destroyed in dynamical systems.

  ## Normal Form

      dx/dt = μ - x²

  ## Behavior

  | Parameter | Equilibria | Stability |
  |-----------|------------|-----------|
  | μ < 0 | None | N/A |
  | μ = 0 | One: x* = 0 | Half-stable |
  | μ > 0 | Two: x* = ±√μ | +√μ stable, -√μ unstable |

  ## Examples

      iex> PrismaticCore.Bifurcation.SaddleNode.equilibria(1.0)
      {:ok, [1.0, -1.0]}

      iex> PrismaticCore.Bifurcation.SaddleNode.analyze(4.0)
      %{equilibria: [2.0, -2.0], stability: [:stable, :unstable], ...}
  """

  @type parameter :: float()

  @doc """
  Compute equilibria of saddle-node normal form: dx/dt = μ - x².
  """
  @spec equilibria(parameter()) :: {:ok, list(float())}
  @doc """
  Executes equilibria.

    iex> PrismaticCore.Bifurcation.SaddleNode.equilibria(arg_1)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.equilibria(arg_2)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.equilibria(arg_3)
    result
  """
  def equilibria(mu) when is_number(mu) do
    cond do
      mu > 0 ->
        sqrt_mu = :math.sqrt(mu)
        {:ok, [sqrt_mu, -sqrt_mu]}
      mu == 0 or abs(mu) < 1.0e-15 ->
        {:ok, [0.0]}
      mu < 0 ->
        {:ok, []}
    end
  end
  def equilibria(_), do: {:error, :invalid_parameter}

  @doc """
  Compute stability of equilibrium point.
  """
  @spec stability(float(), parameter()) :: :stable | :unstable | :half_stable
  @doc """
  Executes stability.

    iex> PrismaticCore.Bifurcation.SaddleNode.stability(arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.stability(arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.stability(arg_3, arg_3)
    result
  """
  def stability(x, _mu) when is_number(x) do
    jacobian = -2 * x
    cond do
      abs(jacobian) < 1.0e-10 -> :half_stable
      jacobian < 0 -> :stable
      true -> :unstable
    end
  end

  @doc """
  Full analysis of saddle-node bifurcation.
  """
  @spec analyze(parameter()) :: map()
  @doc """
  Executes analyze.

    iex> PrismaticCore.Bifurcation.SaddleNode.analyze(arg_1)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.analyze(arg_2)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.analyze(arg_3)
    result
  """
  def analyze(mu) when is_number(mu) do
    {:ok, eqs} = equilibria(mu)
    stabilities = Enum.map(eqs, &stability(&1, mu))
    jacobians = Enum.map(eqs, &(-2 * &1))
    regime = cond do
      mu < 0 -> :no_equilibria
      abs(mu) < 1.0e-10 -> :bifurcation_point
      true -> :two_equilibria
    end

    %{
      equilibria: eqs,
      stability: stabilities,
      bifurcation_distance: abs(mu),
      regime: regime,
      jacobians: jacobians,
      parameter: mu
    }
  end

  @spec vector_field(float(), parameter()) :: float()
  @doc """
  Executes vector field.

    iex> PrismaticCore.Bifurcation.SaddleNode.vector_field(arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.vector_field(arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.vector_field(arg_3, arg_3)
    result
  """
  def vector_field(x, mu) when is_number(x) and is_number(mu), do: mu - x * x

  @spec jacobian(float(), parameter()) :: float()
  @doc """
  Executes jacobian.

    iex> PrismaticCore.Bifurcation.SaddleNode.jacobian(arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.jacobian(arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.jacobian(arg_3, arg_3)
    result
  """
  def jacobian(x, _mu) when is_number(x), do: -2 * x

  @spec potential(float(), parameter()) :: float()
  @doc """
  Executes potential.

    iex> PrismaticCore.Bifurcation.SaddleNode.potential(arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.potential(arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.potential(arg_3, arg_3)
    result
  """
  def potential(x, mu) when is_number(x) and is_number(mu), do: -mu * x + x * x * x / 3

  @spec early_warning_signals(parameter(), float()) :: map()
  @doc """
  Executes early warning signals.

    iex> PrismaticCore.Bifurcation.SaddleNode.early_warning_signals(arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.early_warning_signals(arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.SaddleNode.early_warning_signals(arg_3, arg_3)
    result
  """
  def early_warning_signals(mu, x) when is_number(mu) and is_number(x) do
    df_dx = jacobian(x, mu)
    recovery_rate = abs(df_dx)
    variance_amplification = if recovery_rate > 1.0e-10, do: 1.0 / recovery_rate, else: :infinity
    autocorrelation = if recovery_rate > 1.0e-10, do: :math.exp(-recovery_rate), else: 1.0

    %{
      recovery_rate: recovery_rate,
      variance_amplification: variance_amplification,
      autocorrelation_lag1: autocorrelation,
      critical_slowing_down: recovery_rate < 0.1,
      distance_to_bifurcation: mu
    }
  end
end
