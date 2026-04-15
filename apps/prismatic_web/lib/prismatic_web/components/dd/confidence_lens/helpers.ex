defmodule PrismaticWeb.Components.DD.ConfidenceLens.Helpers do
  @moduledoc """
  Shared pure helpers for the ConfidenceLens component library.

  Two responsibilities:

    1. **Domain → Tailwind class maps** (score, severity, accent atoms)
    2. **Pure SVG geometry builders** used by the gauge + drift charts +
       sparklines. Every builder is a side-effect-free function returning a
       string; no Phoenix rendering, no ETS, no process state.

  ## Examples

      iex> import PrismaticWeb.Components.DD.ConfidenceLens.Helpers
      iex> score_stroke_class(97)
      "stroke-red-500"
      iex> accent_text_class(:model)
      "text-sky-300"
      iex> sparkline_path([0, 5, 10], 20, 10)
      "M 0.0,10.0 L 10.0,5.0 L 20.0,0.0"
  """

  # ---------------------------------------------------------------------------
  # typedocs
  # ---------------------------------------------------------------------------

  @typedoc "Drift severity atoms used across probes, gauges, and drift panels."
  @type severity :: :aligned | :warning | :critical

  @typedoc """
  Visual accent for a pair of related panels. `:model` is the cool/blue
  side (predicted future), `:reality` is the hot/red side (observed).
  """
  @type accent :: :model | :reality | :neutral

  # ---------------------------------------------------------------------------
  # score thresholds (percentages)
  # ---------------------------------------------------------------------------

  @doc """
  Maps a 0..100 confidence score to a severity atom.

  Uses inverted thresholds on purpose — **high confidence without
  feedback is itself a warning** per the "CONFIDENCE IS NOT TRUTH"
  doctrine. A 98% confidence with no calibration is `:critical`.

      iex> PrismaticWeb.Components.DD.ConfidenceLens.Helpers.score_severity(60)
      :aligned
      iex> PrismaticWeb.Components.DD.ConfidenceLens.Helpers.score_severity(88)
      :warning
      iex> PrismaticWeb.Components.DD.ConfidenceLens.Helpers.score_severity(97)
      :critical
  """
  @spec score_severity(integer()) :: severity()
  def score_severity(score) when is_integer(score) and score >= 95, do: :critical
  def score_severity(score) when is_integer(score) and score >= 80, do: :warning
  def score_severity(score) when is_integer(score), do: :aligned

  @doc "Text color class for a score (delegates to `score_severity/1`)."
  @spec score_text_class(integer()) :: String.t()
  def score_text_class(score), do: severity_text_class(score_severity(score))

  @doc "SVG stroke color class for a score (used by gauge + drift polylines)."
  @spec score_stroke_class(integer()) :: String.t()
  def score_stroke_class(score), do: severity_stroke_class(score_severity(score))

  # ---------------------------------------------------------------------------
  # severity → tailwind
  # ---------------------------------------------------------------------------

  @doc "Text color class for a severity atom."
  @spec severity_text_class(severity() | atom()) :: String.t()
  def severity_text_class(:critical), do: "text-red-400"
  def severity_text_class(:warning), do: "text-amber-400"
  def severity_text_class(:aligned), do: "text-emerald-400"
  def severity_text_class(_), do: "text-gray-400"

  @doc "SVG stroke class for a severity atom."
  @spec severity_stroke_class(severity() | atom()) :: String.t()
  def severity_stroke_class(:critical), do: "stroke-red-500"
  def severity_stroke_class(:warning), do: "stroke-amber-500"
  def severity_stroke_class(:aligned), do: "stroke-emerald-500"
  def severity_stroke_class(_), do: "stroke-gray-500"

  @doc "Ring + background treatment for a severity pill."
  @spec severity_pill_class(severity() | atom()) :: String.t()
  def severity_pill_class(:critical), do: "bg-red-500/10 text-red-300 ring-1 ring-red-500/40"

  def severity_pill_class(:warning), do: "bg-amber-500/10 text-amber-300 ring-1 ring-amber-500/40"

  def severity_pill_class(:aligned), do: "bg-emerald-500/10 text-emerald-300 ring-1 ring-emerald-500/40"

  def severity_pill_class(_), do: "bg-gray-500/10 text-gray-300 ring-1 ring-gray-500/40"

  # ---------------------------------------------------------------------------
  # accent → tailwind (model/reality/neutral pair)
  # ---------------------------------------------------------------------------

  @doc "Foreground text for an accent atom (model=blue, reality=red)."
  @spec accent_text_class(accent() | atom()) :: String.t()
  def accent_text_class(:model), do: "text-sky-300"
  def accent_text_class(:reality), do: "text-red-300"
  def accent_text_class(_), do: "text-gray-300"

  @doc "SVG stroke class for an accent atom."
  @spec accent_stroke_class(accent() | atom()) :: String.t()
  def accent_stroke_class(:model), do: "stroke-sky-400"
  def accent_stroke_class(:reality), do: "stroke-red-500"
  def accent_stroke_class(_), do: "stroke-gray-400"

  @doc "Ring + bg treatment for an accent-tinted panel."
  @spec accent_ring_class(accent() | atom()) :: String.t()
  def accent_ring_class(:model), do: "ring-1 ring-sky-500/30 bg-sky-500/5"
  def accent_ring_class(:reality), do: "ring-1 ring-red-500/30 bg-red-500/5"
  def accent_ring_class(_), do: "ring-1 ring-white/10 bg-white/[0.03]"

  # ---------------------------------------------------------------------------
  # SVG geometry — sparkline
  # ---------------------------------------------------------------------------

  @doc """
  Build an SVG path string for a sparkline from a list of numeric values.

  * `values` — list of numbers (length >= 2); 0 or 1 values returns a
    flat horizontal segment across the box.
  * `width` / `height` — box dimensions in user-space pixels.

  The path uses `M`/`L` commands with 1-decimal rounding so the output
  is stable under property tests. Coordinates are flipped vertically so
  that higher values render near the top of the box.

      iex> import PrismaticWeb.Components.DD.ConfidenceLens.Helpers
      iex> sparkline_path([0, 5, 10], 20, 10)
      "M 0,10.0 L 10.0,5.0 L 20.0,0.0"
  """
  @spec sparkline_path([number()], number(), number()) :: String.t()
  def sparkline_path(values, width, height)
      when is_list(values) and is_number(width) and width > 0 and is_number(height) and height > 0 do
    points = sparkline_points(values, width, height)
    format_path(points)
  end

  @spec sparkline_points([number()], number(), number()) :: [{float(), float()}]
  defp sparkline_points([], width, height) do
    [{0.0, height / 2}, {width * 1.0, height / 2}]
  end

  defp sparkline_points([_single], width, height) do
    [{0.0, height / 2}, {width * 1.0, height / 2}]
  end

  defp sparkline_points(list, width, height) do
    numeric = Enum.map(list, &to_float/1)
    lo = Enum.min(numeric)
    hi = Enum.max(numeric)
    range = if hi == lo, do: 1.0, else: hi - lo
    step = width / (length(numeric) - 1)

    numeric
    |> Enum.with_index()
    |> Enum.map(fn {v, i} ->
      x = i * step
      y = height - (v - lo) / range * height
      {x, y}
    end)
  end

  # ---------------------------------------------------------------------------
  # SVG geometry — circular gauge
  # ---------------------------------------------------------------------------

  @doc """
  Compute the dashoffset for a circular SVG gauge arc.

  Given a 0..100 score and a radius, returns the `stroke-dashoffset`
  value that draws a proportional arc with the circumference as its
  dasharray.

  * `circumference/1` — full circumference for the matching dasharray
  * `dashoffset/2` — offset for the filled portion

      iex> import PrismaticWeb.Components.DD.ConfidenceLens.Helpers
      iex> circumference(40) |> Float.round(2)
      251.33
      iex> dashoffset(50, 40) |> Float.round(2)
      125.66
      iex> dashoffset(0, 40) |> Float.round(2)
      251.33
      iex> dashoffset(100, 40) |> Float.round(2)
      0.0
  """
  @spec circumference(number()) :: float()
  def circumference(radius) when is_number(radius) and radius > 0 do
    2 * :math.pi() * radius
  end

  @spec dashoffset(integer(), number()) :: float()
  def dashoffset(score, radius) when is_integer(score) and is_number(radius) and radius > 0 do
    clamped = clamp_score(score)
    circ = circumference(radius)
    circ - circ * clamped / 100
  end

  @doc """
  Clamp any integer score into the [0, 100] range. Non-integers return 0
  so downstream SVG coordinates never blow up.
  """
  @spec clamp_score(integer()) :: integer()
  def clamp_score(score) when is_integer(score) and score < 0, do: 0
  def clamp_score(score) when is_integer(score) and score > 100, do: 100
  def clamp_score(score) when is_integer(score), do: score
  def clamp_score(_), do: 0

  # ---------------------------------------------------------------------------
  # private
  # ---------------------------------------------------------------------------

  @spec to_float(number()) :: float()
  defp to_float(n) when is_integer(n), do: n * 1.0
  defp to_float(n) when is_float(n), do: n

  @spec fmt(number()) :: String.t()
  defp fmt(value), do: :erlang.float_to_binary(value * 1.0, decimals: 1)

  @spec format_path([{float(), float()}]) :: String.t()
  defp format_path([]), do: ""

  defp format_path([{x0, y0} | rest]) do
    head = ["M ", fmt(x0), ",", fmt(y0)]
    tail = Enum.map(rest, fn {x, y} -> [" L ", fmt(x), ",", fmt(y)] end)
    IO.iodata_to_binary([head, tail])
  end
end
