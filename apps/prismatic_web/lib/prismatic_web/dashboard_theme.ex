defmodule PrismaticWeb.DashboardTheme do
  @moduledoc """
  Single source of truth for dashboard color/spacing/radius/typography tokens.

  Mirrors CSS variables defined in `assets/css/dashboard-theme.css` so Elixir
  components (Chart.js datasets, inline SVG, server-rendered HEEx) and CSS
  stay in sync.

  ## Usage

      import PrismaticWeb.DashboardTheme

      color(:neon_cyan)        # => "#00D4FF"
      status_color(:healthy)   # => "#22C55E"
      chart_palette()          # => ["#00D4FF", "#A855F7", "#22C55E", "#FB923C"]
      bg(:panel)               # => "#111827"
      spacing(:card_padding)   # => "1.5rem"
      radius(:card)            # => "0.75rem"

  ## CSS variable contract

  Every token returned here MUST have a matching `--dashboard-*`,
  `--status-*`, or `--chart-*` variable in `dashboard-theme.css`.
  Add new tokens in BOTH places or none.

  ## Why centralized (CDUP + FLLM enforcement)

  Inline `#xxxxxx` literals in HEEx, Chart.js datasets, or hooks lead to
  drift between docs/components/CSS. Pre-commit guard rejects hex literals
  in dashboard component paths — use this module instead.
  """

  @type neon_key ::
          :neon_cyan
          | :neon_purple
          | :neon_green
          | :neon_orange
          | :neon_red
          | :neon_yellow

  @type bg_key :: :deep | :panel | :elevated

  @type status_key :: :healthy | :warning | :critical | :info | :neutral

  @type spacing_key :: :card_padding | :section_gap | :inline_gap | :grid_gap

  @type radius_key :: :card | :pill | :input | :modal

  @doc "Neon accent palette colors. Returns 6-char hex string."
  @spec color(neon_key) :: String.t()
  def color(:neon_cyan), do: "#00D4FF"
  def color(:neon_purple), do: "#A855F7"
  def color(:neon_green), do: "#22C55E"
  def color(:neon_orange), do: "#FB923C"
  def color(:neon_red), do: "#EF4444"
  def color(:neon_yellow), do: "#FBBF24"

  @doc "Dashboard background spectrum (dark by design — no light variant)."
  @spec bg(bg_key) :: String.t()
  def bg(:deep), do: "#0A0E1A"
  def bg(:panel), do: "#111827"
  def bg(:elevated), do: "#1F2937"

  @doc "Semantic status color mapping."
  @spec status_color(status_key) :: String.t()
  def status_color(:healthy), do: color(:neon_green)
  def status_color(:warning), do: color(:neon_yellow)
  def status_color(:critical), do: color(:neon_red)
  def status_color(:info), do: color(:neon_cyan)
  def status_color(:neutral), do: "#6B7280"

  @doc """
  Default ordered palette for chart series. Returns 4 distinct hues
  suitable for line/bar/area datasets up to 4 series.
  Use `chart_palette_extended/0` if you need 6 series.
  """
  @spec chart_palette() :: [String.t()]
  def chart_palette do
    [color(:neon_cyan), color(:neon_purple), color(:neon_green), color(:neon_orange)]
  end

  @doc "Extended chart palette with 6 distinct hues."
  @spec chart_palette_extended() :: [String.t()]
  def chart_palette_extended do
    chart_palette() ++ [color(:neon_red), color(:neon_yellow)]
  end

  @doc "Chart grid line color (low-contrast white overlay)."
  @spec chart_grid_color() :: String.t()
  def chart_grid_color, do: "rgba(255, 255, 255, 0.06)"

  @doc "Chart axis/legend text color (mid-contrast white)."
  @spec chart_text_color() :: String.t()
  def chart_text_color, do: "rgba(255, 255, 255, 0.6)"

  @doc "Standard spacing tokens (rem values for Tailwind compatibility)."
  @spec spacing(spacing_key) :: String.t()
  def spacing(:card_padding), do: "1.5rem"
  def spacing(:section_gap), do: "2rem"
  def spacing(:inline_gap), do: "0.5rem"
  def spacing(:grid_gap), do: "1rem"

  @doc "Border radius tokens (rem values)."
  @spec radius(radius_key) :: String.t()
  def radius(:card), do: "0.75rem"
  def radius(:pill), do: "9999px"
  def radius(:input), do: "0.5rem"
  def radius(:modal), do: "1rem"

  @doc """
  Returns a Chart.js-compatible dataset color triplet
  `{borderColor, backgroundColor, pointBackgroundColor}` for a series index.
  Background color uses 0.15 alpha overlay.
  """
  @spec chart_series_colors(non_neg_integer()) :: %{
          border: String.t(),
          background: String.t(),
          point: String.t()
        }
  def chart_series_colors(index) when is_integer(index) and index >= 0 do
    hex = Enum.at(chart_palette_extended(), rem(index, length(chart_palette_extended())))

    %{
      border: hex,
      background: hex_to_rgba(hex, 0.15),
      point: hex
    }
  end

  @doc """
  Returns the full token map suitable for JSON serialization to
  JavaScript hooks. Use this when a hook needs runtime theme access.
  """
  @spec to_map() :: map()
  def to_map do
    %{
      colors: %{
        neon_cyan: color(:neon_cyan),
        neon_purple: color(:neon_purple),
        neon_green: color(:neon_green),
        neon_orange: color(:neon_orange),
        neon_red: color(:neon_red),
        neon_yellow: color(:neon_yellow)
      },
      bg: %{deep: bg(:deep), panel: bg(:panel), elevated: bg(:elevated)},
      status: %{
        healthy: status_color(:healthy),
        warning: status_color(:warning),
        critical: status_color(:critical),
        info: status_color(:info),
        neutral: status_color(:neutral)
      },
      chart: %{
        palette: chart_palette(),
        palette_extended: chart_palette_extended(),
        grid: chart_grid_color(),
        text: chart_text_color()
      },
      spacing: %{
        card_padding: spacing(:card_padding),
        section_gap: spacing(:section_gap),
        inline_gap: spacing(:inline_gap),
        grid_gap: spacing(:grid_gap)
      },
      radius: %{
        card: radius(:card),
        pill: radius(:pill),
        input: radius(:input),
        modal: radius(:modal)
      }
    }
  end

  defp hex_to_rgba("#" <> hex, alpha) when byte_size(hex) == 6 do
    <<r::binary-size(2), g::binary-size(2), b::binary-size(2)>> = hex
    "rgba(#{parse_hex(r)}, #{parse_hex(g)}, #{parse_hex(b)}, #{alpha})"
  end

  defp parse_hex(byte), do: String.to_integer(byte, 16)
end
