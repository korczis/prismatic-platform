defmodule PrismaticWeb.Components.Visualizations.ChartJs do
  @moduledoc """
  Chart.js visualization component — proof-of-concept for the Visualizations
  component family.

  Renders a fully-themed Chart.js chart using DashboardTheme tokens, a loading
  skeleton state, WCAG accessibility attributes (role="figure", aria-label,
  aria-hidden), and integrates with the `VisualizationChartJs` JavaScript hook
  via the `data-chart-config` attribute pattern.

  ## Supported chart types

  | Type       | Scales         | Notes                               |
  |------------|----------------|-------------------------------------|
  | `line`     | cartesian x+y  | caller supplies tension in dataset  |
  | `bar`      | cartesian x+y  | beginAtZero on y axis               |
  | `pie`      | none           | palette list as backgroundColor     |
  | `doughnut` | none           | same as pie with cutout             |
  | `radar`    | radial r       | pointLabels + backdrop removed      |
  | `scatter`  | linear x+y     | data must be [{x, y}] maps          |
  """

  use Phoenix.Component

  alias PrismaticWeb.DashboardTheme

  @doc """
  Main Chart.js visualization component.

  Renders an accessible figure container with a `<canvas>` element wired to
  the `VisualizationChartJs` Phoenix hook. The full Chart.js configuration is
  serialized to `data-chart-config` as JSON.
  """
  attr :id, :string, required: true, doc: "Unique chart element ID"
  attr :type, :string, required: true, doc: "Chart type: line | bar | pie | doughnut | radar | scatter"
  attr :title, :string, default: nil, doc: "Chart title — also used as aria-label"
  attr :datasets, :list, default: [], doc: "Chart.js dataset maps"
  attr :labels, :list, default: [], doc: "X-axis / category labels"
  attr :height, :string, default: "h-64", doc: "Tailwind height class for chart wrapper"
  attr :loading, :boolean, default: false, doc: "Show loading skeleton (no canvas)"
  attr :error, :string, default: nil, doc: "Error message shown instead of chart"
  attr :theme, :string, default: "dark", doc: "Color theme: dark | light"
  attr :show_legend, :boolean, default: true, doc: "Render Chart.js legend"
  attr :show_grid, :boolean, default: true, doc: "Render axis grid lines"
  attr :class, :string, default: "", doc: "Extra CSS classes on outer container"
  attr :rest, :global

  @spec chart_js(map()) :: Phoenix.LiveView.Rendered.t()
  def chart_js(assigns) do
    ~H"""
    <div class={"bg-white/5 rounded-lg border border-white/5 #{@class}"}>
      <h3 :if={@title} class="px-4 pt-4 text-sm font-medium text-gray-300">
        {@title}
      </h3>

      <div class={"#{@height} p-4"}>
        <%= if @loading do %>
          <div class={[
            "w-full h-full flex items-center justify-center",
            "animate-pulse rounded-lg bg-white/5"
          ]}>
            <div class="space-y-2 text-center">
              <div class="mx-auto h-10 w-10 rounded-full bg-white/10"></div>
              <p class="text-xs text-gray-500">Loading chart...</p>
            </div>
          </div>
        <% else %>
          <%= if @error do %>
            <div
              role="alert"
              class={[
                "w-full h-full flex items-center justify-center rounded-lg",
                "bg-red-950/20 border border-red-900/30"
              ]}
            >
              <p class="text-sm text-red-400">{@error}</p>
            </div>
          <% else %>
            <div
              id={"#{@id}-chart"}
              role="figure"
              aria-label={@title || "Chart #{@id}"}
              phx-hook="VisualizationChartJs"
              data-config={build_config(assigns)}
              data-theme={@theme}
              class="w-full h-full"
            >
              <canvas id={@id} class="w-full h-full" aria-hidden="true"></canvas>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  @doc """
  Builds Chart.js config JSON from an assigns map.
  """
  @spec build_config(map()) :: String.t()
  def build_config(assigns) do
    type = Map.get(assigns, :type, "line")
    datasets = Map.get(assigns, :datasets, [])
    labels = Map.get(assigns, :labels, [])
    theme = Map.get(assigns, :theme, "dark")
    show_legend = Map.get(assigns, :show_legend, true)
    show_grid = Map.get(assigns, :show_grid, true)

    tokens = theme_tokens(theme)
    enriched = enrich_datasets(datasets, type)

    %{
      type: type,
      data: %{labels: labels, datasets: enriched},
      options: build_options(show_legend, show_grid, tokens, type),
      theme: tokens
    }
    |> Jason.encode!()
  end

  @doc """
  Returns DashboardTheme color tokens for JS hook consumption.
  """
  @spec theme_tokens(:dark | :light | String.t()) :: map()
  def theme_tokens(theme) when theme in [:dark, "dark"] do
    %{
      grid: DashboardTheme.chart_grid_color(),
      text: DashboardTheme.chart_text_color(),
      palette: DashboardTheme.chart_palette(),
      palette_extended: DashboardTheme.chart_palette_extended(),
      bg: %{
        deep: DashboardTheme.bg(:deep),
        panel: DashboardTheme.bg(:panel),
        elevated: DashboardTheme.bg(:elevated)
      }
    }
  end

  def theme_tokens(_light) do
    %{
      grid: "rgba(0, 0, 0, 0.08)",
      text: "rgba(0, 0, 0, 0.6)",
      palette: DashboardTheme.chart_palette(),
      palette_extended: DashboardTheme.chart_palette_extended(),
      bg: %{deep: "#F9FAFB", panel: "#FFFFFF", elevated: "#F3F4F6"}
    }
  end

  defp enrich_datasets(datasets, type) when type in ["pie", "doughnut"] do
    palette = DashboardTheme.chart_palette_extended()

    Enum.map(datasets, fn dataset ->
      Map.merge(dataset, %{
        backgroundColor: palette,
        borderColor: "transparent",
        borderWidth: 0
      })
    end)
  end

  defp enrich_datasets(datasets, _type) do
    datasets
    |> Enum.with_index()
    |> Enum.map(fn {dataset, index} ->
      %{border: border, background: background, point: point} =
        DashboardTheme.chart_series_colors(index)

      Map.merge(dataset, %{
        borderColor: border,
        backgroundColor: background,
        pointBackgroundColor: point
      })
    end)
  end

  defp build_options(show_legend, show_grid, tokens, type) do
    %{
      responsive: true,
      maintainAspectRatio: false,
      plugins: %{
        legend: %{
          display: show_legend,
          position: "bottom",
          labels: %{color: tokens.text, usePointStyle: true, padding: 16}
        },
        tooltip: %{mode: "index", intersect: false}
      },
      scales: build_scales(show_grid, tokens, type)
    }
  end

  defp build_scales(_show_grid, _tokens, type) when type in ["pie", "doughnut", "radar"] do
    %{}
  end

  defp build_scales(show_grid, tokens, _type) do
    %{
      x: %{
        grid: %{display: show_grid, color: tokens.grid},
        ticks: %{color: tokens.text}
      },
      y: %{
        grid: %{display: show_grid, color: tokens.grid},
        ticks: %{color: tokens.text},
        beginAtZero: true
      }
    }
  end
end
