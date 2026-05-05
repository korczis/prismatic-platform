defmodule PrismaticWeb.Components.ChartCanvas do
  @moduledoc """
  Shared `<.chart_canvas>` component — wraps the recurring
  `<canvas id="..." phx-hook="..." class="..."></canvas>` pattern that
  appears across LiveView chart dashboards.

  ## Usage

      import PrismaticWeb.Components.ChartCanvas

      ~H\"\"\"
      <.chart_canvas id="system-chart" hook="SystemChart" class="w-full h-full" />
      \"\"\"

  Optional wrapper-height class is rendered as a containing `<div>`:

      <.chart_canvas
        id="trends-chart"
        hook="TrendsChart"
        class="w-full"
        height="h-64"
      />

  ## Doctrine (CDUP — Component Duplication Prevention)

  When you find yourself typing `<canvas ... phx-hook=... class=...></canvas>`
  inline in a LiveView, prefer this component instead. Per the CDUP doctrine,
  we consolidate recurring inline patterns into single-source components so
  styling/accessibility upgrades (e.g. aria-label, role="img") only need to
  land in one place.
  """
  use Phoenix.Component

  attr :id, :string, required: true
  attr :hook, :string, required: true
  attr :class, :string, default: "w-full h-full"
  attr :height, :string, default: nil
  attr :rest, :global

  @doc "Chart canvas with optional outer height wrapper."
  def chart_canvas(assigns) do
    ~H"""
    <%= if @height do %>
      <div class={@height}>
        <canvas id={@id} phx-hook={@hook} class={@class} {@rest}></canvas>
      </div>
    <% else %>
      <canvas id={@id} phx-hook={@hook} class={@class} {@rest}></canvas>
    <% end %>
    """
  end
end
