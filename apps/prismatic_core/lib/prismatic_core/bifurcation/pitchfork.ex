defmodule PrismaticCore.Bifurcation.Pitchfork do
  @moduledoc """
  Pitchfork Bifurcation Analysis.

  Supercritical: dx/dt = μx - x³
  Subcritical: dx/dt = μx + x³
  """

  @type parameter :: float()
  @type pitchfork_type :: :supercritical | :subcritical

  @spec equilibria(parameter(), pitchfork_type()) :: {:ok, list(float())}
  def equilibria(mu, type \\ :supercritical)
  def equilibria(mu, :supercritical) when is_number(mu) do
    if mu > 0, do: {:ok, [0.0, :math.sqrt(mu), -:math.sqrt(mu)]}, else: {:ok, [0.0]}
  end
  def equilibria(mu, :subcritical) when is_number(mu) do
    if mu < 0, do: {:ok, [0.0, :math.sqrt(-mu), -:math.sqrt(-mu)]}, else: {:ok, [0.0]}
  end
  def equilibria(_, _), do: {:error, :invalid_parameter}

  @spec stability(float(), parameter(), pitchfork_type()) :: :stable | :unstable | :half_stable
  def stability(x, mu, type \\ :supercritical)
  def stability(x, mu, :supercritical) when is_number(x) and is_number(mu) do
    jacobian = mu - 3 * x * x
    cond do
      abs(jacobian) < 1.0e-10 -> :half_stable
      jacobian < 0 -> :stable
      true -> :unstable
    end
  end
  def stability(x, mu, :subcritical) when is_number(x) and is_number(mu) do
    jacobian = mu + 3 * x * x
    cond do
      abs(jacobian) < 1.0e-10 -> :half_stable
      jacobian < 0 -> :stable
      true -> :unstable
    end
  end

  @spec analyze(parameter(), pitchfork_type()) :: map()
  def analyze(mu, type \\ :supercritical)
  def analyze(mu, type) when is_number(mu) do
    {:ok, eqs} = equilibria(mu, type)
    stabilities = Enum.map(eqs, &stability(&1, mu, type))
    stable_branches = eqs |> Enum.zip(stabilities) |> Enum.filter(fn {_, s} -> s == :stable end) |> Enum.map(fn {x, _} -> x end)
    unstable_branches = eqs |> Enum.zip(stabilities) |> Enum.filter(fn {_, s} -> s == :unstable end) |> Enum.map(fn {x, _} -> x end)
    symmetry_broken = case type do
      :supercritical -> mu > 0
      :subcritical -> mu < 0
    end

    %{
      equilibria: eqs,
      stability: stabilities,
      stable_branches: stable_branches,
      unstable_branches: unstable_branches,
      symmetry_broken: symmetry_broken,
      bifurcation_distance: abs(mu),
      type: type,
      parameter: mu
    }
  end

  @spec vector_field(float(), parameter(), pitchfork_type()) :: float()
  def vector_field(x, mu, type \\ :supercritical)
  def vector_field(x, mu, :supercritical) when is_number(x) and is_number(mu), do: mu * x - x * x * x
  def vector_field(x, mu, :subcritical) when is_number(x) and is_number(mu), do: mu * x + x * x * x

  @spec polarization_index(parameter(), pitchfork_type()) :: float()
  def polarization_index(mu, type \\ :supercritical)
  def polarization_index(mu, :supercritical) when is_number(mu), do: if(mu > 0, do: 2 * :math.sqrt(mu), else: 0.0)
  def polarization_index(mu, :subcritical) when is_number(mu), do: if(mu < 0, do: 2 * :math.sqrt(-mu), else: 0.0)
end
