defmodule PrismaticWeb.Components.DD.RiskConsole.Helpers do
  @moduledoc """
  Shared styling helpers for the M&A Risk Intelligence Console.

  Pure functions mapping domain values (severity atoms, risk tiers, trend
  directions) to Tailwind utility class strings. Zero inline styles, zero
  custom CSS — all output is Tailwind utilities composed from the platform's
  indigo/gray/red palette.

  ## Examples

      iex> import PrismaticWeb.Components.DD.RiskConsole.Helpers
      iex> severity_text_class(:critical)
      "text-red-400"
      iex> severity_bar_class(:medium)
      "bg-amber-500"
      iex> tint_ring_class(:green)
      "ring-1 ring-emerald-500/30 bg-emerald-500/5"
  """

  @typedoc "Risk severity level used across the console."
  @type severity :: :critical | :high | :medium | :low | :info

  @typedoc "Visual tint atom used by metric cards and dimension cards."
  @type tint :: :red | :amber | :emerald | :green | :blue | :indigo | :gray

  @typedoc "Trend direction for metric deltas."
  @type trend :: :up | :down | :flat

  # ---------------------------------------------------------------------------
  # severity -> class maps
  # ---------------------------------------------------------------------------

  @doc "Text color class for a severity atom."
  @spec severity_text_class(severity() | atom()) :: String.t()
  def severity_text_class(:critical), do: "text-red-400"
  def severity_text_class(:high), do: "text-orange-400"
  def severity_text_class(:medium), do: "text-amber-400"
  def severity_text_class(:low), do: "text-emerald-400"
  def severity_text_class(:info), do: "text-sky-400"
  def severity_text_class(_), do: "text-gray-400"

  @doc "Solid bar background for progress meters by severity."
  @spec severity_bar_class(severity() | atom()) :: String.t()
  def severity_bar_class(:critical), do: "bg-red-500"
  def severity_bar_class(:high), do: "bg-orange-500"
  def severity_bar_class(:medium), do: "bg-amber-500"
  def severity_bar_class(:low), do: "bg-emerald-500"
  def severity_bar_class(:info), do: "bg-sky-500"
  def severity_bar_class(_), do: "bg-gray-500"

  @doc "Short uppercase label for severity used in badges."
  @spec severity_label(severity() | atom()) :: String.t()
  def severity_label(:critical), do: "CRITICAL"
  def severity_label(:high), do: "HIGH"
  def severity_label(:medium), do: "MEDIUM"
  def severity_label(:low), do: "LOW"
  def severity_label(:info), do: "INFO"
  def severity_label(other), do: other |> to_string() |> String.upcase()

  @doc "Badge background + text classes for a severity pill."
  @spec severity_badge_class(severity() | atom()) :: String.t()
  def severity_badge_class(:critical), do: "bg-red-500/10 text-red-300 ring-1 ring-red-500/40"
  def severity_badge_class(:high), do: "bg-orange-500/10 text-orange-300 ring-1 ring-orange-500/40"

  def severity_badge_class(:medium), do: "bg-amber-500/10 text-amber-300 ring-1 ring-amber-500/40"

  def severity_badge_class(:low), do: "bg-emerald-500/10 text-emerald-300 ring-1 ring-emerald-500/40"

  def severity_badge_class(:info), do: "bg-sky-500/10 text-sky-300 ring-1 ring-sky-500/40"
  def severity_badge_class(_), do: "bg-gray-500/10 text-gray-300 ring-1 ring-gray-500/40"

  # ---------------------------------------------------------------------------
  # tint -> class map (metric cards, dimension cards)
  # ---------------------------------------------------------------------------

  @doc """
  Decorative ring + tinted background for a metric card.

  Returns a Tailwind class string that places a soft tinted ring + a
  translucent background matching the accent color.
  """
  @spec tint_ring_class(tint() | atom()) :: String.t()
  def tint_ring_class(:red), do: "ring-1 ring-red-500/30 bg-red-500/5"
  def tint_ring_class(:amber), do: "ring-1 ring-amber-500/30 bg-amber-500/5"
  def tint_ring_class(:emerald), do: "ring-1 ring-emerald-500/30 bg-emerald-500/5"
  def tint_ring_class(:green), do: "ring-1 ring-emerald-500/30 bg-emerald-500/5"
  def tint_ring_class(:blue), do: "ring-1 ring-sky-500/30 bg-sky-500/5"
  def tint_ring_class(:indigo), do: "ring-1 ring-indigo-500/30 bg-indigo-500/5"
  def tint_ring_class(_), do: "ring-1 ring-white/10 bg-white/[0.03]"

  @doc "Text color class matching a tint atom (used for the big number)."
  @spec tint_text_class(tint() | atom()) :: String.t()
  def tint_text_class(:red), do: "text-red-300"
  def tint_text_class(:amber), do: "text-amber-300"
  def tint_text_class(:emerald), do: "text-emerald-300"
  def tint_text_class(:green), do: "text-emerald-300"
  def tint_text_class(:blue), do: "text-sky-300"
  def tint_text_class(:indigo), do: "text-indigo-300"
  def tint_text_class(_), do: "text-gray-200"

  # ---------------------------------------------------------------------------
  # trend -> class map
  # ---------------------------------------------------------------------------

  @doc "Color class for a trend arrow/label."
  @spec trend_class(trend() | atom()) :: String.t()
  def trend_class(:up), do: "text-red-400"
  def trend_class(:down), do: "text-emerald-400"
  def trend_class(:flat), do: "text-gray-400"
  def trend_class(_), do: "text-gray-400"

  @doc "Unicode arrow glyph for a trend atom."
  @spec trend_glyph(trend() | atom()) :: String.t()
  def trend_glyph(:up), do: "▲"
  def trend_glyph(:down), do: "▼"
  def trend_glyph(:flat), do: "—"
  def trend_glyph(_), do: "—"
end
