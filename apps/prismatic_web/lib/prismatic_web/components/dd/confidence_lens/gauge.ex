defmodule PrismaticWeb.Components.DD.ConfidenceLens.Gauge do
  @moduledoc """
  Large circular confidence gauge component.

  Renders a pure SVG arc showing a 0..100 confidence score plus an
  optional caption underneath. The stroke color reflects the
  "CONFIDENCE IS NOT TRUTH" doctrine: high scores without calibration
  are **red**, not green (see `ConfidenceLens.Helpers.score_severity/1`).

  No Chart.js, no phx-hook, no JS — pure server-rendered SVG. The
  component is safe to include in a dead template, an email, or a
  LiveView.
  """

  use Phoenix.Component

  import PrismaticWeb.Components.DD.ConfidenceLens.Helpers

  @doc """
  Large circular gauge.

  ## Attributes

    * `:score` — integer 0..100 (clamped)
    * `:label` — text under the big percentage (default `"CONFIDENCE"`)
    * `:caption` — doctrine line under the label
      (e.g. `"NO FEEDBACK LOOP"`)
    * `:size` — gauge outer size in pixels (default 260)
    * `:radius` — arc radius in pixels (default 110)
    * `:stroke_width` — stroke width (default 14)
    * `:severity_override` — force a specific severity
      (`:aligned | :warning | :critical`); when `nil`, the severity
      is derived from `score` via `Helpers.score_severity/1`
    * `:class` — extra container classes

  ## Example

      <.confidence_gauge
        score={98}
        label="CONFIDENCE"
        caption="NO FEEDBACK LOOP"
      />
  """
  attr :score, :integer, required: true
  attr :label, :string, default: "CONFIDENCE"
  attr :caption, :string, default: nil
  attr :size, :integer, default: 260
  attr :radius, :integer, default: 110
  attr :stroke_width, :integer, default: 14
  attr :severity_override, :atom, default: nil
  attr :class, :string, default: ""

  @spec confidence_gauge(map()) :: Phoenix.LiveView.Rendered.t()
  def confidence_gauge(assigns) do
    assigns =
      assigns
      |> assign(:clamped, clamp_score(assigns.score))
      |> assign(:center, assigns.size / 2)
      |> assign(:circumference, circumference(assigns.radius))
      |> assign(:offset, dashoffset(clamp_score(assigns.score), assigns.radius))
      |> assign(:severity, assigns.severity_override || score_severity(clamp_score(assigns.score)))

    ~H"""
    <div class={["flex flex-col items-center gap-2", @class]}>
      <svg
        width={@size}
        height={@size}
        viewBox={"0 0 #{@size} #{@size}"}
        role="img"
        aria-label={"#{@clamped}% confidence"}
        class="overflow-visible"
      >
        <circle
          cx={@center}
          cy={@center}
          r={@radius}
          fill="none"
          stroke-width={@stroke_width}
          class="stroke-white/5"
        />
        <circle
          cx={@center}
          cy={@center}
          r={@radius}
          fill="none"
          stroke-width={@stroke_width}
          stroke-linecap="round"
          stroke-dasharray={"#{@circumference}"}
          stroke-dashoffset={"#{@offset}"}
          transform={"rotate(-90 #{@center} #{@center})"}
          class={severity_stroke_class(@severity)}
        />
        <text
          x={@center}
          y={@center - 4}
          text-anchor="middle"
          dominant-baseline="middle"
          class={["font-extrabold", severity_text_class(@severity)]}
          font-size={div(@size, 4)}
        >
          {@clamped}%
        </text>
        <text
          x={@center}
          y={@center + div(@size, 6)}
          text-anchor="middle"
          dominant-baseline="middle"
          class="fill-gray-400"
          font-size={div(@size, 16)}
          letter-spacing="0.2em"
        >
          {@label}
        </text>
      </svg>
      <p
        :if={@caption}
        class={[
          "text-xs font-bold uppercase tracking-[0.25em] mt-1",
          severity_text_class(@severity)
        ]}
      >
        {@caption}
      </p>
    </div>
    """
  end
end
