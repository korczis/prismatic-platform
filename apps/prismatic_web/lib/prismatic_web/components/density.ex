defmodule PrismaticWeb.Components.Density do
  @moduledoc """
  Density presets for unified per-route layouts.

  Three levels balance information-density against tap-target ergonomics:

    * `:comfortable` — landing/onboarding pages, prose-heavy content
    * `:default` — most authenticated hub routes (dashboards, lists, details)
    * `:compact` — high-density operations (analytics, pipelines, system metrics)

  Each preset returns a map of Tailwind utility strings keyed by zone:

    * `:section` — vertical rhythm + padding for top-level cards/panels
    * `:card` — inner card padding + spacing for grouped content
    * `:text` — default body text size
    * `:meta` — secondary metadata text size
    * `:grid_gap` — responsive grid gap for stat tile bands

  ## Usage

      import PrismaticWeb.Components.Density

      density = classes(:default)
      <div class={density.section}>
        <article class={density.card}>
          <p class={density.text}>...</p>
          <time class={density.meta}>...</time>
        </article>
      </div>
  """

  @densities %{
    comfortable: %{
      section: "p-4 sm:p-6 space-y-4 sm:space-y-6",
      card: "p-4 sm:p-6 space-y-3 sm:space-y-4",
      text: "text-base",
      meta: "text-sm",
      grid_gap: "gap-4 sm:gap-6"
    },
    default: %{
      section: "p-3 sm:p-4 space-y-3 sm:space-y-4",
      card: "p-3 sm:p-4 space-y-2 sm:space-y-3",
      text: "text-sm",
      meta: "text-xs",
      grid_gap: "gap-3 sm:gap-4"
    },
    compact: %{
      section: "p-2 sm:p-3 space-y-2",
      card: "p-2 sm:p-3 space-y-1 sm:space-y-2",
      text: "text-xs",
      meta: "text-[11px]",
      grid_gap: "gap-2"
    }
  }

  @typedoc "Density preset level"
  @type level :: :comfortable | :default | :compact

  @typedoc "Density utility class map"
  @type classes :: %{
          section: String.t(),
          card: String.t(),
          text: String.t(),
          meta: String.t(),
          grid_gap: String.t()
        }

  @doc """
  Returns the Tailwind utility class map for a given density level.

  Raises `KeyError` for unknown levels — callers must use one of the typed
  atoms above; silent fallback would mask configuration mistakes (NMND).
  """
  @spec classes(level()) :: classes()
  def classes(level) when level in [:comfortable, :default, :compact] do
    Map.fetch!(@densities, level)
  end

  @doc """
  Returns a single zone's class string for inline use in HEEx.

  Equivalent to `classes(level) |> Map.fetch!(zone)`.
  """
  @spec class(level(), atom()) :: String.t()
  def class(level, zone), do: classes(level) |> Map.fetch!(zone)
end
