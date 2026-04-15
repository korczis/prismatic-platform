defmodule PrismaticWeb.Components.DD.ConfidenceLens.Drift do
  @moduledoc """
  Model-vs-reality drift panels.

  Renders the "MODELED PREDICTION / REALITY" and "MODEL SAYS /
  REALITY GOES" chart pairs from the "CONFIDENCE IS NOT TRUTH"
  infographic. Each panel is a labeled SVG polyline chart with an
  optional warning footer.

  Two components:

    * `drift_panel/1` — single labeled chart card
    * `drift_pair/1` — a side-by-side pair (model + reality) with an
      automatically severity-tinted footer
  """

  use Phoenix.Component

  import PrismaticWeb.Components.DD.ConfidenceLens.Helpers

  @doc """
  Single labeled drift chart.

  ## Attributes

    * `:title` — uppercase card title
    * `:values` — numeric list used to draw the polyline
    * `:accent` — `:model | :reality | :neutral` (drives stroke color)
    * `:footer_label` — small label under the chart
      (e.g. `"MODEL SAYS"` or `"REALITY GOES"`)
    * `:warning_label` — bottom warning text (e.g. `"MODEL DRIFT"`)
    * `:warning_severity` — severity for the warning footer pill
    * `:height` — SVG height in px (default 96)
    * `:class` — extra classes
  """
  attr :title, :string, required: true
  attr :values, :list, required: true
  attr :accent, :atom, default: :neutral
  attr :footer_label, :string, default: nil
  attr :warning_label, :string, default: nil
  attr :warning_severity, :atom, default: :warning
  attr :height, :integer, default: 96
  attr :class, :string, default: ""

  @spec drift_panel(map()) :: Phoenix.LiveView.Rendered.t()
  def drift_panel(assigns) do
    assigns = assign(assigns, :path, sparkline_path(assigns.values, 240, assigns.height - 16))

    ~H"""
    <article class={[
      "rounded-lg p-4 bg-gray-950 shadow-sm",
      accent_ring_class(@accent),
      @class
    ]}>
      <header class="flex items-center justify-between gap-2 mb-2">
        <h4 class={[
          "text-xs font-bold uppercase tracking-[0.2em]",
          accent_text_class(@accent)
        ]}>
          {@title}
        </h4>
        <span
          :if={@footer_label}
          class="text-[10px] uppercase tracking-widest text-gray-500"
        >
          {@footer_label}
        </span>
      </header>
      <svg
        viewBox={"0 0 240 #{@height - 16}"}
        width="100%"
        height={@height - 16}
        class="block"
        aria-hidden="true"
      >
        <path
          d={@path}
          fill="none"
          stroke-width="2.5"
          stroke-linecap="round"
          stroke-linejoin="round"
          class={accent_stroke_class(@accent)}
        />
      </svg>
      <footer
        :if={@warning_label}
        class={[
          "mt-2 flex items-center gap-1.5 text-[10px] font-bold uppercase tracking-[0.18em]",
          severity_text_class(@warning_severity)
        ]}
      >
        <span class="hero-exclamation-triangle h-3 w-3 flex-shrink-0" aria-hidden="true"></span>
        <span>{@warning_label}</span>
      </footer>
    </article>
    """
  end

  @doc """
  Side-by-side "model vs reality" drift pair.

  Convenience wrapper that renders two `drift_panel/1` instances with
  opposite accents (`:model` left, `:reality` right) and a shared
  `warning_label` on both — exactly the layout used twice in the
  "CONFIDENCE IS NOT TRUTH" infographic.

  ## Example

      <.drift_pair
        model={%{
          title: "MODELED PREDICTION",
          values: [1, 2, 4, 5, 7, 8, 9],
          footer_label: "MODEL SAYS"
        }}
        reality={%{
          title: "REALITY",
          values: [9, 7, 5, 4, 2, 1, 0],
          footer_label: "REALITY GOES"
        }}
        warning_label="NO FEEDBACK LOOP"
        warning_severity={:critical}
      />
  """
  attr :model, :map, required: true
  attr :reality, :map, required: true
  attr :warning_label, :string, default: nil
  attr :warning_severity, :atom, default: :warning
  attr :class, :string, default: ""

  @spec drift_pair(map()) :: Phoenix.LiveView.Rendered.t()
  def drift_pair(assigns) do
    ~H"""
    <section class={["grid grid-cols-1 md:grid-cols-2 gap-4", @class]}>
      <.drift_panel
        title={Map.fetch!(@model, :title)}
        values={Map.fetch!(@model, :values)}
        accent={:model}
        footer_label={Map.get(@model, :footer_label)}
        warning_label={@warning_label}
        warning_severity={@warning_severity}
      />
      <.drift_panel
        title={Map.fetch!(@reality, :title)}
        values={Map.fetch!(@reality, :values)}
        accent={:reality}
        footer_label={Map.get(@reality, :footer_label)}
        warning_label={@warning_label}
        warning_severity={@warning_severity}
      />
    </section>
    """
  end
end
