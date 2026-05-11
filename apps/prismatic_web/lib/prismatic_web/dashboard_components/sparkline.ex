defmodule PrismaticWeb.DashboardComponents.Sparkline do
  @moduledoc """
  Inline sparkline component — minimal Chart.js line/area mini chart.

  Used in KPI cards, metric strips, and trend indicators where a full
  chart would be overkill. Renders a 60×16px canvas by default
  (configurable via `width`/`height` attrs).

  ## Usage

      <.sparkline
        id="latency-p95"
        data={[12, 18, 15, 22, 19, 25, 21]}
        variant={:info}
      />

      <.sparkline
        id="error-rate"
        data={@error_rate_history}
        variant={:critical}
        width={120}
        height={32}
        fill
      />

  ## Attributes

    * `id` (required) — DOM id, also used as Chart.js instance key
    * `data` — list of numbers (defaults to `[]`)
    * `variant` — `:healthy | :warning | :critical | :info | :neutral`
      (resolves via `DashboardTheme.status_color/1`)
    * `width`, `height` — pixel dimensions (default 60×16)
    * `fill` — boolean, fills area under line (default false)
    * `class` — extra Tailwind classes for wrapper

  ## Live updates

  To stream new data points, push events from LiveView and the hook
  appends without redraw:

      socket
      |> push_event("sparkline:append", %{id: "latency-p95", value: 24})

  The `DashboardSparkline` hook listens for `sparkline:append` and
  `sparkline:replace` window events scoped by id.

  ## Theme

  All colors come from `PrismaticWeb.DashboardTheme`. The hook
  reads the resolved hex via `data-color` attribute, so no JS color
  literals are needed.
  """

  use Phoenix.Component

  alias PrismaticWeb.DashboardTheme

  @variants ~w(healthy warning critical info neutral)a

  attr :id, :string, required: true
  attr :data, :list, default: []
  attr :variant, :atom, default: :info, values: @variants
  attr :width, :integer, default: 60
  attr :height, :integer, default: 16
  attr :fill, :boolean, default: false
  attr :class, :string, default: ""
  attr :aria_label, :string, default: nil
  attr :rest, :global

  @spec sparkline(map()) :: Phoenix.LiveView.Rendered.t()
  def sparkline(assigns) do
    color = DashboardTheme.status_color(assigns.variant)
    fill_color = fill_rgba(color)

    assigns =
      assigns
      |> assign(:color, color)
      |> assign(:fill_color, fill_color)
      |> assign(:data_json, Jason.encode!(assigns.data))

    ~H"""
    <span
      id={@id <> "-wrap"}
      class={["inline-block align-middle", @class]}
      style={"width: #{@width}px; height: #{@height}px;"}
    >
      <canvas
        id={@id}
        phx-hook="DashboardSparkline"
        phx-update="ignore"
        data-sparkline={@data_json}
        data-color={@color}
        data-fill-color={@fill_color}
        data-fill={to_string(@fill)}
        width={@width}
        height={@height}
        aria-label={@aria_label || "Trend sparkline chart"}
        title={@aria_label}
        role="img"
        {@rest}
      >
      </canvas>
    </span>
    """
  end

  defp fill_rgba("#" <> hex) when byte_size(hex) == 6 do
    <<r::binary-size(2), g::binary-size(2), b::binary-size(2)>> = hex
    "rgba(#{parse(r)}, #{parse(g)}, #{parse(b)}, 0.18)"
  end

  defp parse(byte), do: String.to_integer(byte, 16)
end
