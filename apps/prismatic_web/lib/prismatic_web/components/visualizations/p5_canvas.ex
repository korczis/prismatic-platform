defmodule PrismaticWeb.Components.Visualizations.P5Canvas do
  @moduledoc """
  p5.js creative-visualization component — Dashboard Phase 2.

  Scales the Chart.js POC pattern (issue #1727) to interactive p5.js sketches.
  Renders a fully-themed p5 canvas using `DashboardTheme` tokens, loading skeleton,
  WCAG accessibility attributes (role="figure", aria-label), and integrates with the
  `VisualizationP5` JavaScript hook via `data-config` JSON serialization.

  ## Supported sketch types

  Dispatch via `:sketch_type` → hook's `SKETCH_REGISTRY` map:
  - `"particles"` — particle system with forces
  - `"gas_flow"` — flowing gas network animation
  - `"topology"` — network topology / relationship graph
  - `"network"` — social network visualization
  - `"signal"` — signal synthesis waveform
  - `"custom"` — user-supplied sketch factory (advanced)

  ## Canvas attachment

  p5.js **instance mode** only: `new p5(sketchFn, containerElement)`. This is SPA-safe
  and allows multiple sketches per page. The hook stores the instance on `this._p5`
  and calls `.remove()` (NOT `.destroy()`) on exit to clean up the rAF loop.
  """

  use Phoenix.Component

  alias PrismaticWeb.DashboardTheme

  @valid_sketch_types ~w[particles gas_flow topology network signal custom]
  @default_frame_rate 60

  # ZERO doctrine: compile-time-constant, provably-serializable last resort for the
  # build_config/1 fallback chain. Contains a valid (themeless) sketch descriptor so
  # the hook always receives JSON it can mount without crashing.
  @static_empty_sketch ~s({"sketch_type":"custom","sketch_config":{},"frame_rate":60,"theme":{}})

  @doc """
  Main p5.js visualization component.

  Renders an accessible figure container wired to the `VisualizationP5` Phoenix hook.
  The sketch is dispatched via `:sketch_type` string key to the hook's SKETCH_REGISTRY.
  """
  attr :id, :string, required: true, doc: "Unique canvas element ID"

  attr :sketch_type, :string,
    required: true,
    doc: "Dispatch key: #{Enum.join(@valid_sketch_types, " | ")}"

  attr :config, :map, default: %{}, doc: "Sketch-specific parameters (opaque to component)"
  attr :title, :string, default: nil, doc: "Sketch title — also used as aria-label"
  attr :height, :string, default: "h-64", doc: "Tailwind height class for sketch wrapper"
  attr :frame_rate, :integer, default: @default_frame_rate, doc: "Target FPS hint (1-60)"
  attr :loading, :boolean, default: false, doc: "Show loading skeleton (no canvas)"
  attr :error, :string, default: nil, doc: "Error message shown instead of canvas"
  attr :theme, :string, default: "dark", doc: "Color theme: dark | light"
  attr :class, :string, default: "", doc: "Extra CSS classes on outer container"
  attr :rest, :global

  @spec p5_canvas(map()) :: Phoenix.LiveView.Rendered.t()
  def p5_canvas(assigns) do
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
              <p class="text-xs text-gray-500">Loading sketch...</p>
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
              id={"#{@id}-canvas"}
              role="figure"
              aria-label={@title || "P5 sketch #{@id}"}
              phx-hook="VisualizationP5"
              phx-update="ignore"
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
  Builds the p5 config JSON (sketch_type + config + frame_rate + theme) from
  an assigns map.

  ZERO doctrine: a non-serializable value in `:config` (struct, PID, or any
  term without a `Jason.Encoder` implementation) must NOT crash the LiveView
  render. Falls back first to an empty `sketch_config`, then to a
  compile-time static literal, so the hook always receives valid JSON.
  """
  @spec build_config(map()) :: String.t()
  def build_config(assigns) do
    sketch_type = Map.get(assigns, :sketch_type)
    frame_rate = Map.get(assigns, :frame_rate, @default_frame_rate)
    theme = Map.get(assigns, :theme, "dark")
    sketch_config = safe_sketch_config(Map.get(assigns, :config, %{}))

    config = %{
      sketch_type: sketch_type,
      sketch_config: sketch_config,
      frame_rate: frame_rate,
      theme: theme_tokens(theme)
    }

    case Jason.encode(config) do
      {:ok, json} ->
        json

      {:error, _reason} ->
        # sketch_config was dropped by safe_sketch_config/1 — try once more with
        # an explicit empty map before reaching the static literal.
        fallback = %{
          sketch_type: sketch_type,
          sketch_config: %{},
          frame_rate: frame_rate,
          theme: theme_tokens(theme)
        }

        case Jason.encode(fallback) do
          {:ok, json} -> json
          {:error, _} -> @static_empty_sketch
        end
    end
  end

  # Attempt to keep the caller-supplied sketch_config as-is. If it contains a
  # non-Jason-serializable value (PID, unregistered struct, etc.) drop to %{}
  # so build_config/1 can still produce valid JSON (ZERO doctrine).
  defp safe_sketch_config(config) when is_map(config) do
    case Jason.encode(config) do
      {:ok, _} -> config
      {:error, _} -> %{}
    end
  end

  defp safe_sketch_config(_non_map), do: %{}

  @doc """
  Returns DashboardTheme color + style tokens for JS hook consumption.
  """
  @spec theme_tokens(:dark | :light | String.t()) :: map()
  def theme_tokens(theme) when theme in [:dark, "dark"] do
    %{
      bg: DashboardTheme.bg(:deep),
      panel: DashboardTheme.bg(:panel),
      palette: DashboardTheme.chart_palette(),
      palette_extended: DashboardTheme.chart_palette_extended(),
      text: DashboardTheme.chart_text_color(),
      stroke: DashboardTheme.chart_grid_color()
    }
  end

  def theme_tokens(_light) do
    %{
      bg: "#F9FAFB",
      panel: "#FFFFFF",
      palette: DashboardTheme.chart_palette(),
      palette_extended: DashboardTheme.chart_palette_extended(),
      text: "rgba(0, 0, 0, 0.6)",
      stroke: "rgba(0, 0, 0, 0.08)"
    }
  end
end
