defmodule PrismaticCore.Bifurcation.Hopf do
  @moduledoc """
  Hopf Bifurcation Analysis.

  Normal Form: dr/dt = μr - r³, dθ/dt = ω + br²
  Supercritical: Stable limit cycle emerges from stable equilibrium
  Subcritical: Unstable limit cycle exists before equilibrium loses stability
  """

  @type parameter :: float()
  @type hopf_type :: :supercritical | :subcritical

  @spec amplitude(parameter(), keyword()) :: {:ok, float() | nil}
  @doc """
  Executes amplitude.

    iex> PrismaticCore.Bifurcation.Hopf.amplitude(arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.Hopf.amplitude(arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.Hopf.amplitude(arg_3, arg_3)
    result
  """
  def amplitude(mu, opts \\ []) do
    type = Keyword.get(opts, :type, :supercritical)
    result = case type do
      :supercritical when mu > 0 -> :math.sqrt(mu)
      :subcritical when mu < 0 -> :math.sqrt(-mu)
      _ -> nil
    end
    {:ok, result}
  end

  @spec period(float(), parameter(), keyword()) :: {:ok, float()} | {:error, term()}
  @doc """
  Executes period.

    iex> PrismaticCore.Bifurcation.Hopf.period(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.Hopf.period(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.Hopf.period(arg_3, arg_3, arg_3)
    result
  """
  def period(omega, mu \\ 0.0, opts \\ []) do
    b = Keyword.get(opts, :frequency_correction, 0.0)
    if omega <= 0 do
      {:error, :invalid_frequency}
    else
      {:ok, amp} = amplitude(mu, opts)
      r_squared = if amp, do: amp * amp, else: 0.0
      effective_omega = omega + b * r_squared
      {:ok, 2 * :math.pi() / effective_omega}
    end
  end

  @spec analyze(parameter(), float(), keyword()) :: map()
  @doc """
  Executes analyze.

    iex> PrismaticCore.Bifurcation.Hopf.analyze(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.Hopf.analyze(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.Hopf.analyze(arg_3, arg_3, arg_3)
    result
  """
  def analyze(mu, omega, opts \\ []) do
    type = Keyword.get(opts, :type, :supercritical)
    b = Keyword.get(opts, :frequency_correction, 0.0)
    {:ok, amp} = amplitude(mu, opts)
    {:ok, per} = if amp, do: period(omega, mu, opts), else: {:ok, nil}
    has_cycle = amp != nil and amp > 0
    equilibrium_stability = case type do
      :supercritical when mu > 0 -> :unstable
      :supercritical -> :stable
      :subcritical when mu > 0 -> :unstable
      :subcritical -> :stable
    end
    cycle_stability = case type do
      :supercritical -> :stable
      :subcritical -> :unstable
    end

    %{
      parameter: mu,
      omega: omega,
      type: type,
      has_limit_cycle: has_cycle,
      amplitude: amp,
      period: per,
      frequency: if(amp, do: omega + b * amp * amp, else: omega),
      equilibrium_stability: equilibrium_stability,
      cycle_stability: if(has_cycle, do: cycle_stability, else: nil),
      bifurcation_distance: abs(mu)
    }
  end

  @spec eigenvalues(parameter(), float()) :: {{float(), float()}, {float(), float()}}
  @doc """
  Executes eigenvalues.

    iex> PrismaticCore.Bifurcation.Hopf.eigenvalues(arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.Hopf.eigenvalues(arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.Hopf.eigenvalues(arg_3, arg_3)
    result
  """
  def eigenvalues(mu, omega) when is_number(mu) and is_number(omega) do
    {{mu, omega}, {mu, -omega}}
  end

  @spec type_from_lyapunov(float()) :: hopf_type()
  @doc """
  Executes type from lyapunov.

    iex> PrismaticCore.Bifurcation.Hopf.type_from_lyapunov(arg_1)
    result

    iex> PrismaticCore.Bifurcation.Hopf.type_from_lyapunov(arg_2)
    result

    iex> PrismaticCore.Bifurcation.Hopf.type_from_lyapunov(arg_3)
    result
  """
  def type_from_lyapunov(l1) when is_number(l1), do: if(l1 < 0, do: :supercritical, else: :subcritical)

  @spec vector_field(float(), float(), parameter(), float()) :: {float(), float()}
  @doc """
  Executes vector field.

    iex> PrismaticCore.Bifurcation.Hopf.vector_field(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.Hopf.vector_field(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.Hopf.vector_field(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def vector_field(x, y, mu, omega) when is_number(x) and is_number(y) and is_number(mu) and is_number(omega) do
    r_squared = x * x + y * y
    {mu * x - omega * y - r_squared * x, omega * x + mu * y - r_squared * y}
  end

  @spec jacobian(float(), float(), parameter(), float()) :: list(list(float()))
  @doc """
  Executes jacobian.

    iex> PrismaticCore.Bifurcation.Hopf.jacobian(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.Hopf.jacobian(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.Hopf.jacobian(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def jacobian(x, y, mu, omega) when is_number(x) and is_number(y) and is_number(mu) and is_number(omega) do
    r_squared = x * x + y * y
    [[mu - r_squared - 2 * x * x, -omega - 2 * x * y], [omega - 2 * x * y, mu - r_squared - 2 * y * y]]
  end
end
