defmodule PrismaticCore.Bifurcation.Transcritical do
  @moduledoc """
  Transcritical Bifurcation Analysis.

  Normal Form: dx/dt = μx - x²
  Always two equilibria: x = 0 and x = μ, with stability exchange at μ = 0.
  """

  @type parameter :: float()

  @spec equilibria(parameter()) :: {:ok, list(float())}
  @doc """
  Executes equilibria.

    iex> PrismaticCore.Bifurcation.Transcritical.equilibria(arg_1)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.equilibria(arg_2)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.equilibria(arg_3)
    result
  """
  def equilibria(mu) when is_number(mu), do: {:ok, [0.0, mu * 1.0]}
  def equilibria(_), do: {:error, :invalid_parameter}

  @spec stability(float(), parameter()) :: :stable | :unstable | :half_stable
  @doc """
  Executes stability.

    iex> PrismaticCore.Bifurcation.Transcritical.stability(arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.stability(arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.stability(arg_3, arg_3)
    result
  """
  def stability(x, mu) when is_number(x) and is_number(mu) do
    jacobian = mu - 2 * x
    cond do
      abs(jacobian) < 1.0e-10 -> :half_stable
      jacobian < 0 -> :stable
      true -> :unstable
    end
  end

  @spec analyze(parameter()) :: map()
  @doc """
  Executes analyze.

    iex> PrismaticCore.Bifurcation.Transcritical.analyze(arg_1)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.analyze(arg_2)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.analyze(arg_3)
    result
  """
  def analyze(mu) when is_number(mu) do
    {:ok, eqs} = equilibria(mu)
    stab_zero = stability(0.0, mu)
    stab_mu = stability(mu, mu)

    %{
      equilibria: eqs,
      stability_of_zero: stab_zero,
      stability_of_mu: stab_mu,
      bifurcation_distance: abs(mu),
      has_exchanged: mu > 0,
      regime: if(mu > 0, do: :endemic, else: :trivial),
      jacobian_at_zero: mu,
      jacobian_at_mu: -mu,
      parameter: mu
    }
  end

  @spec vector_field(float(), parameter()) :: float()
  @doc """
  Executes vector field.

    iex> PrismaticCore.Bifurcation.Transcritical.vector_field(arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.vector_field(arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.vector_field(arg_3, arg_3)
    result
  """
  def vector_field(x, mu) when is_number(x) and is_number(mu), do: mu * x - x * x

  @spec jacobian(float(), parameter()) :: float()
  @doc """
  Executes jacobian.

    iex> PrismaticCore.Bifurcation.Transcritical.jacobian(arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.jacobian(arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.jacobian(arg_3, arg_3)
    result
  """
  def jacobian(x, mu) when is_number(x) and is_number(mu), do: mu - 2 * x

  @spec epidemic_analysis(float(), float(), float()) :: map()
  @doc """
  Executes epidemic analysis.

    iex> PrismaticCore.Bifurcation.Transcritical.epidemic_analysis(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.epidemic_analysis(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.Transcritical.epidemic_analysis(arg_3, arg_3, arg_3)
    result
  """
  def epidemic_analysis(beta, gamma, n) when is_number(beta) and is_number(gamma) and is_number(n) and gamma > 0 do
    r0 = beta * n / gamma
    endemic_level = if r0 > 1, do: n * (1 - 1 / r0), else: 0.0

    %{
      r0: r0,
      mu: r0 - 1,
      epidemic_state: if(r0 > 1, do: :endemic, else: :disease_free),
      endemic_level: endemic_level,
      disease_free_stable: r0 < 1,
      critical_beta: gamma / n
    }
  end
end
