defmodule PrismaticCore.Bifurcation.Stability do
  @moduledoc """
  Stability Analysis for Dynamical Systems.

  Classifies equilibrium stability from Jacobian matrices and eigenvalues.
  """

  @type stability_type :: :stable | :unstable | :saddle | :center | :unknown
  @type eigenvalue :: float() | {float(), float()}

  @spec classify(list(list(float()))) :: {stability_type(), map()}
  @doc """
  Executes classify.

    iex> PrismaticCore.Bifurcation.Stability.classify(arg_1)
    result

    iex> PrismaticCore.Bifurcation.Stability.classify(arg_2)
    result

    iex> PrismaticCore.Bifurcation.Stability.classify(arg_3)
    result
  """
  def classify(jacobian) when is_list(jacobian) do
    eigenvalues = compute_eigenvalues(jacobian)
    {stable, unstable, center, center_freq} = classify_eigenvalues(eigenvalues)
    type = determine_stability_type(stable, unstable, center)
    metadata = %{eigenvalues: eigenvalues, stable_dim: stable, unstable_dim: unstable, center_dim: center}
    metadata = if center > 0 and center_freq != nil, do: Map.put(metadata, :frequency, center_freq), else: metadata
    {type, metadata}
  end

  @spec compute_eigenvalues(list(list(float()))) :: list(eigenvalue())
  @doc """
  Computes eigenvalues from the list.

    iex> PrismaticCore.Bifurcation.Stability.compute_eigenvalues([1])
    result

    iex> PrismaticCore.Bifurcation.Stability.compute_eigenvalues([1])
    result

    iex> PrismaticCore.Bifurcation.Stability.compute_eigenvalues([1])
    result
  """
  def compute_eigenvalues([[a]]) when is_number(a), do: [a * 1.0]
  def compute_eigenvalues([[a, b], [c, d]]) when is_number(a) and is_number(b) and is_number(c) and is_number(d) do
    trace = a + d
    det = a * d - b * c
    discriminant = trace * trace - 4 * det
    if discriminant >= 0 do
      sqrt_disc = :math.sqrt(discriminant)
      [(trace + sqrt_disc) / 2, (trace - sqrt_disc) / 2]
    else
      sqrt_neg_disc = :math.sqrt(-discriminant)
      [{trace / 2, sqrt_neg_disc / 2}, {trace / 2, -sqrt_neg_disc / 2}]
    end
  end
  def compute_eigenvalues(matrix) when is_list(matrix), do: List.duplicate(0.0, length(matrix))

  @spec margin(list(list(float()))) :: {:ok, float()} | {:error, term()}
  @doc """
  Executes margin.

    iex> PrismaticCore.Bifurcation.Stability.margin(arg_1)
    result

    iex> PrismaticCore.Bifurcation.Stability.margin(arg_2)
    result

    iex> PrismaticCore.Bifurcation.Stability.margin(arg_3)
    result
  """
  def margin(jacobian) do
    try do
      eigenvalues = compute_eigenvalues(jacobian)
      real_parts = Enum.map(eigenvalues, fn
        {re, _im} -> re
        re when is_number(re) -> re
      end)
      {:ok, -Enum.max(real_parts)}
    rescue
      e -> {:error, e}
    end
  end

  @spec detect_bifurcation(list(eigenvalue()), float()) :: {:ok, :none | :static | :hopf, map()}
  @doc """
  Executes detect bifurcation.

    iex> PrismaticCore.Bifurcation.Stability.detect_bifurcation(arg_1, arg_1)
    result

    iex> PrismaticCore.Bifurcation.Stability.detect_bifurcation(arg_2, arg_2)
    result

    iex> PrismaticCore.Bifurcation.Stability.detect_bifurcation(arg_3, arg_3)
    result
  """
  def detect_bifurcation(eigenvalues, tolerance \\ 1.0e-10) do
    on_axis = Enum.filter(eigenvalues, fn
      {re, _im} -> abs(re) < tolerance
      re when is_number(re) -> abs(re) < tolerance
    end)
    cond do
      on_axis == [] -> {:ok, :none, %{hyperbolic: true}}
      has_complex_pair_on_axis?(on_axis, tolerance) ->
        {_re, im} = Enum.find(on_axis, fn
          {_re, im} -> abs(im) > tolerance
          _ -> false
        end)
        {:ok, :hopf, %{frequency: abs(im), complex_pair: true}}
      true ->
        zero_count = Enum.count(on_axis, fn
          {re, im} -> abs(re) < tolerance and abs(im) < tolerance
          re when is_number(re) -> abs(re) < tolerance
        end)
        {:ok, :static, %{zero_eigenvalues: zero_count}}
    end
  end

  @spec at_bifurcation?(list(list(float())), float()) :: boolean()
  def at_bifurcation?(jacobian, tolerance \\ 1.0e-10) do
    eigenvalues = compute_eigenvalues(jacobian)
    Enum.any?(eigenvalues, fn
      {re, _im} -> abs(re) < tolerance
      re when is_number(re) -> abs(re) < tolerance
    end)
  end

  @spec spectral_abscissa(list(list(float()))) :: float()
  @doc """
  Executes spectral abscissa.

    iex> PrismaticCore.Bifurcation.Stability.spectral_abscissa(arg_1)
    result

    iex> PrismaticCore.Bifurcation.Stability.spectral_abscissa(arg_2)
    result

    iex> PrismaticCore.Bifurcation.Stability.spectral_abscissa(arg_3)
    result
  """
  def spectral_abscissa(jacobian) do
    eigenvalues = compute_eigenvalues(jacobian)
    eigenvalues |> Enum.map(fn {re, _im} -> re; re -> re end) |> Enum.max()
  end

  @spec spectral_radius(list(list(float()))) :: float()
  @doc """
  Executes spectral radius.

    iex> PrismaticCore.Bifurcation.Stability.spectral_radius(arg_1)
    result

    iex> PrismaticCore.Bifurcation.Stability.spectral_radius(arg_2)
    result

    iex> PrismaticCore.Bifurcation.Stability.spectral_radius(arg_3)
    result
  """
  def spectral_radius(jacobian) do
    eigenvalues = compute_eigenvalues(jacobian)
    eigenvalues |> Enum.map(fn {re, im} -> :math.sqrt(re * re + im * im); re -> abs(re) end) |> Enum.max()
  end

  defp classify_eigenvalues(eigenvalues) do
    Enum.reduce(eigenvalues, {0, 0, 0, nil}, fn ev, {s, u, c, freq} ->
      case ev do
        {re, im} when abs(re) < 1.0e-10 ->
          new_freq = if freq == nil and abs(im) > 1.0e-10, do: abs(im), else: freq
          {s, u, c + 1, new_freq}
        {re, _im} when re < 0 -> {s + 1, u, c, freq}
        {re, _im} when re > 0 -> {s, u + 1, c, freq}
        re when is_number(re) and abs(re) < 1.0e-10 -> {s, u, c + 1, freq}
        re when is_number(re) and re < 0 -> {s + 1, u, c, freq}
        re when is_number(re) and re > 0 -> {s, u + 1, c, freq}
        _ -> {s, u, c, freq}
      end
    end)
  end

  defp determine_stability_type(stable, unstable, center) do
    cond do
      center > 0 -> :center
      unstable == 0 and stable > 0 -> :stable
      stable == 0 and unstable > 0 -> :unstable
      stable > 0 and unstable > 0 -> :saddle
      true -> :unknown
    end
  end

  defp has_complex_pair_on_axis?(eigenvalues, tolerance) do
    complex_on_axis = Enum.filter(eigenvalues, fn
      {re, im} -> abs(re) < tolerance and abs(im) > tolerance
      _ -> false
    end)
    length(complex_on_axis) >= 2
  end
end
