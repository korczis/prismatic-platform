defmodule PrismaticWeb.Components.DD.ConfidenceLens do
  @moduledoc """
  Facade for the "CONFIDENCE IS NOT TRUTH" diagnostic component library.

  A set of composable Phoenix function components matching the
  infographic aesthetic where the core doctrine is: **high confidence
  without feedback is a critical warning, not a success state**.

  Every component renders pure server-side SVG + Tailwind utility
  classes — no Chart.js, no phx-hook, no custom CSS. Safe to use in
  dead templates, emails, LiveView, or inside the NbsReport stack.

  `use` / `import` to pull in every sub-component:

      use PrismaticWeb.Components.DD.ConfidenceLens

      ~H\"""
      <.lens_hero
        title="CONFIDENCE IS NOT TRUTH"
        subtitle="Models don't fail when they're wrong. They fail when they're not corrected."
        emphasis_word="not corrected"
      />

      <div class="grid grid-cols-1 md:grid-cols-4 items-center gap-6 mb-8">
        <.probe_tile label="ASSUMPTIONS" score={97} sparkline={[1, 3, 4, 6, 8]} />
        <div class="md:col-span-2 flex justify-center">
          <.confidence_gauge score={98} caption="NO FEEDBACK LOOP" />
        </div>
        <.probe_tile label="FILTERED INPUT" score={91} sparkline={[5, 5, 6, 6, 7]} />
      </div>

      <.alert_strip alerts={[
        %{label: "SELECTIVE DATA", severity: :warning},
        %{label: "UNVERIFIED SOURCE", severity: :critical, detail: "82%"}
      ]} />

      <.drift_pair
        model={%{title: "MODELED PREDICTION", values: [1,2,4,6,8,9], footer_label: "MODEL SAYS"}}
        reality={%{title: "REALITY", values: [9,7,5,3,1,0], footer_label: "REALITY GOES"}}
        warning_label="NO FEEDBACK LOOP"
        warning_severity={:critical}
      />

      <.brand_footer />
      \"""

  ## Sub-modules

    * `ConfidenceLens.Hero` — `lens_hero/1`, `doctrine_caption/1`
    * `ConfidenceLens.Gauge` — `confidence_gauge/1`
    * `ConfidenceLens.Probe` — `probe_tile/1`, `probe_strip/1`
    * `ConfidenceLens.Alert` — `alert_pill/1`, `alert_strip/1`
    * `ConfidenceLens.Drift` — `drift_panel/1`, `drift_pair/1`
    * `ConfidenceLens.Brand` — `brand_footer/1`
    * `ConfidenceLens.Helpers` — pure styling + SVG geometry helpers
  """

  defmacro __using__(_opts) do
    quote do
      import PrismaticWeb.Components.DD.ConfidenceLens.Alert
      import PrismaticWeb.Components.DD.ConfidenceLens.Brand
      import PrismaticWeb.Components.DD.ConfidenceLens.Drift
      import PrismaticWeb.Components.DD.ConfidenceLens.Gauge
      import PrismaticWeb.Components.DD.ConfidenceLens.Hero
      import PrismaticWeb.Components.DD.ConfidenceLens.Probe
    end
  end

  # Re-export function components for `alias`-style consumers.
  defdelegate lens_hero(assigns), to: PrismaticWeb.Components.DD.ConfidenceLens.Hero
  defdelegate doctrine_caption(assigns), to: PrismaticWeb.Components.DD.ConfidenceLens.Hero
  defdelegate confidence_gauge(assigns), to: PrismaticWeb.Components.DD.ConfidenceLens.Gauge
  defdelegate probe_tile(assigns), to: PrismaticWeb.Components.DD.ConfidenceLens.Probe
  defdelegate probe_strip(assigns), to: PrismaticWeb.Components.DD.ConfidenceLens.Probe
  defdelegate alert_pill(assigns), to: PrismaticWeb.Components.DD.ConfidenceLens.Alert
  defdelegate alert_strip(assigns), to: PrismaticWeb.Components.DD.ConfidenceLens.Alert
  defdelegate drift_panel(assigns), to: PrismaticWeb.Components.DD.ConfidenceLens.Drift
  defdelegate drift_pair(assigns), to: PrismaticWeb.Components.DD.ConfidenceLens.Drift
  defdelegate brand_footer(assigns), to: PrismaticWeb.Components.DD.ConfidenceLens.Brand
end
