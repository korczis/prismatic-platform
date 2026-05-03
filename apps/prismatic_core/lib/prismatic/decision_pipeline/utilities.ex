defmodule Prismatic.DecisionPipeline.Utilities do
  @moduledoc """
  Shared helpers used by `Prismatic.DecisionPipeline.Adapters.*` modules.

  Extracted from 6 adapter implementations that each carried near-identical
  copies of `clamp01/1`, `percent/1`, `risk_level_for/1`, etc. Keeping them
  in one module makes verdict-band thresholds adjustable in one place and
  removes 100+ lines of cross-adapter duplication.

  All functions are pure and side-effect free.

  ## Conventions

    * `confidence` is always a float in `[0.0, 1.0]`. Functions that take
      a confidence ASSUME the caller has clamped it. Use `clamp01/1` first
      if you have an unsanitized value.
    * Risk-level thresholds match the DD adapter's bands by default
      (`>= 0.75 → :low`, `>= 0.5 → :medium`, `>= 0.25 → :high`,
      `else → :critical`). Adapters with different semantics (e.g.,
      Threat's inverse-confidence model) should NOT call these helpers
      blindly — they have their own band mapping.
  """

  @typedoc "A confidence value, expected to be in `[0.0, 1.0]`."
  @type confidence :: float()

  @doc """
  Clamp a number into the `[0.0, 1.0]` range and cast to float.

  Non-numeric input returns the supplied default (defaults to `0.5`).

  ## Examples

      iex> Prismatic.DecisionPipeline.Utilities.clamp01(0.7)
      0.7

      iex> Prismatic.DecisionPipeline.Utilities.clamp01(-0.5)
      0.0

      iex> Prismatic.DecisionPipeline.Utilities.clamp01(1.5)
      1.0

      iex> Prismatic.DecisionPipeline.Utilities.clamp01(1)
      1.0

      iex> Prismatic.DecisionPipeline.Utilities.clamp01("oops")
      0.5

      iex> Prismatic.DecisionPipeline.Utilities.clamp01("oops", 0.0)
      0.0
  """
  @spec clamp01(any(), float()) :: float()
  def clamp01(value, default \\ 0.5)
  def clamp01(value, _) when is_number(value) and value < 0.0, do: 0.0
  def clamp01(value, _) when is_number(value) and value > 1.0, do: 1.0
  def clamp01(value, _) when is_number(value), do: value * 1.0
  def clamp01(_, default) when is_number(default), do: default * 1.0

  @doc """
  Convert a confidence in `[0.0, 1.0]` to an integer percentage `[0, 100]`.

  Out-of-range values are clamped before rounding.

  ## Examples

      iex> Prismatic.DecisionPipeline.Utilities.percent(0.876)
      88

      iex> Prismatic.DecisionPipeline.Utilities.percent(0.0)
      0

      iex> Prismatic.DecisionPipeline.Utilities.percent(1.0)
      100

      iex> Prismatic.DecisionPipeline.Utilities.percent(1.5)
      100
  """
  @spec percent(number()) :: 0..100
  def percent(value) when is_number(value) do
    value
    |> clamp01()
    |> Kernel.*(100)
    |> round()
  end

  @doc """
  Map a confidence to a risk-level **string** ("low" / "medium" / "high" /
  "critical").

  Bands (default DD-aligned):
    * `>= 0.75` → "low"
    * `>= 0.5`  → "medium"
    * `>= 0.25` → "high"
    * else      → "critical"

  ## Examples

      iex> Prismatic.DecisionPipeline.Utilities.risk_level_for(0.9)
      "low"

      iex> Prismatic.DecisionPipeline.Utilities.risk_level_for(0.6)
      "medium"

      iex> Prismatic.DecisionPipeline.Utilities.risk_level_for(0.3)
      "high"

      iex> Prismatic.DecisionPipeline.Utilities.risk_level_for(0.1)
      "critical"
  """
  @spec risk_level_for(confidence()) :: String.t()
  def risk_level_for(c) when is_number(c) and c >= 0.75, do: "low"
  def risk_level_for(c) when is_number(c) and c >= 0.5, do: "medium"
  def risk_level_for(c) when is_number(c) and c >= 0.25, do: "high"
  def risk_level_for(_), do: "critical"

  @doc """
  Atom version of `risk_level_for/1`.

  ## Examples

      iex> Prismatic.DecisionPipeline.Utilities.risk_level_atom_for(0.9)
      :low

      iex> Prismatic.DecisionPipeline.Utilities.risk_level_atom_for(0.4)
      :high
  """
  @spec risk_level_atom_for(confidence()) :: :low | :medium | :high | :critical
  def risk_level_atom_for(c) when is_number(c) and c >= 0.75, do: :low
  def risk_level_atom_for(c) when is_number(c) and c >= 0.5, do: :medium
  def risk_level_atom_for(c) when is_number(c) and c >= 0.25, do: :high
  def risk_level_atom_for(_), do: :critical

  @doc """
  Map a confidence label-atom to a numeric strength.

  Used by adapters that receive `:high | :medium | :low` confidence labels
  from upstream OSINT modules (e.g., `SanctionsScreener`'s match
  confidence) and need to convert to canonical signal strength.

  ## Examples

      iex> Prismatic.DecisionPipeline.Utilities.confidence_label_to_strength(:high)
      0.9

      iex> Prismatic.DecisionPipeline.Utilities.confidence_label_to_strength(:medium)
      0.6

      iex> Prismatic.DecisionPipeline.Utilities.confidence_label_to_strength(:low)
      0.4

      iex> Prismatic.DecisionPipeline.Utilities.confidence_label_to_strength(0.85)
      0.85

      iex> Prismatic.DecisionPipeline.Utilities.confidence_label_to_strength(:unknown)
      0.5
  """
  @spec confidence_label_to_strength(atom() | number()) :: float()
  def confidence_label_to_strength(:high), do: 0.9
  def confidence_label_to_strength(:medium), do: 0.6
  def confidence_label_to_strength(:low), do: 0.4
  def confidence_label_to_strength(value) when is_number(value), do: clamp01(value)
  def confidence_label_to_strength(_), do: 0.5
end
