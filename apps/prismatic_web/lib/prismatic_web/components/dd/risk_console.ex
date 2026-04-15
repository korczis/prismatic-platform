defmodule PrismaticWeb.Components.DD.RiskConsole do
  @moduledoc """
  Facade for the M&A Risk Intelligence Console component library.

  `use` / `import` this module from a LiveView or component module to pull
  in every RiskConsole sub-component at once:

      import PrismaticWeb.Components.DD.RiskConsole

      ~H\"""
      <.console_header title="M&A Risk Intelligence Console" subtitle="..." />
      <.tagline_bar text="Red-Black Posture: Zero Assumptions, Zero Latency" />
      <.metric_bar metrics={@metrics} />
      <.target_banner subject="Acme Holdings, a.s." pills={@pills} />
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div class="lg:col-span-2">
          <.dimension_grid dimensions={@dimensions} />
        </div>
        <.risk_feed events={@feed_events} />
      </div>
      \"""

  ## Architecture

  Pure Phoenix function components, no LiveView-only state. All styling
  uses Tailwind utility classes only — no inline `style=`, no `<style>`
  blocks, no custom CSS classes (FLLM compliant).

  ## Sub-modules

    * `RiskConsole.Header` — `console_header/1`, `tagline_bar/1`
    * `RiskConsole.Metrics` — `metric_card/1`, `metric_bar/1`
    * `RiskConsole.Target` — `target_banner/1`, `status_pill/1`
    * `RiskConsole.Dimensions` — `dimension_card/1`, `dimension_grid/1`
    * `RiskConsole.Feed` — `risk_feed/1`, `risk_event/1`
    * `RiskConsole.Helpers` — pure styling helpers and type specs
  """

  defmacro __using__(_opts) do
    quote do
      import PrismaticWeb.Components.DD.RiskConsole.Dimensions
      import PrismaticWeb.Components.DD.RiskConsole.Feed
      import PrismaticWeb.Components.DD.RiskConsole.Header
      import PrismaticWeb.Components.DD.RiskConsole.Metrics
      import PrismaticWeb.Components.DD.RiskConsole.Target
    end
  end

  # Re-export functions for modules that prefer `alias` over `use`.
  defdelegate console_header(assigns), to: PrismaticWeb.Components.DD.RiskConsole.Header
  defdelegate tagline_bar(assigns), to: PrismaticWeb.Components.DD.RiskConsole.Header
  defdelegate metric_card(assigns), to: PrismaticWeb.Components.DD.RiskConsole.Metrics
  defdelegate metric_bar(assigns), to: PrismaticWeb.Components.DD.RiskConsole.Metrics
  defdelegate target_banner(assigns), to: PrismaticWeb.Components.DD.RiskConsole.Target
  defdelegate status_pill(assigns), to: PrismaticWeb.Components.DD.RiskConsole.Target
  defdelegate dimension_card(assigns), to: PrismaticWeb.Components.DD.RiskConsole.Dimensions
  defdelegate dimension_grid(assigns), to: PrismaticWeb.Components.DD.RiskConsole.Dimensions
  defdelegate risk_feed(assigns), to: PrismaticWeb.Components.DD.RiskConsole.Feed
  defdelegate risk_event(assigns), to: PrismaticWeb.Components.DD.RiskConsole.Feed
end
