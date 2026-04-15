defmodule PrismaticWeb.Components.DD.ConfidenceLens.Probe do
  @moduledoc """
  Probe tile — a labeled metric with optional inline sparkline.

  Matches the "ASSUMPTIONS 97%" / "FILTERED INPUT 91%" tiles flanking
  the confidence gauge. Each tile exposes:

    * A small uppercase label
    * A big percentage value
    * An optional trend sparkline rendered via pure SVG
    * An optional row of "chips" underneath

  Two components:

    * `probe_tile/1` — single tile
    * `probe_strip/1` — responsive 2/3/4-column wrapper
  """

  use Phoenix.Component

  import PrismaticWeb.Components.DD.ConfidenceLens.Helpers

  @doc """
  Single probe tile.

  ## Attributes

    * `:label` — uppercase caption (e.g. `"ASSUMPTIONS"`)
    * `:score` — integer 0..100
    * `:unit` — suffix (default `"%"`)
    * `:sparkline` — list of numeric values used to build the trend
      line (pass `nil` to hide)
    * `:severity_override` — force a severity; default derives from
      `score` via `Helpers.score_severity/1`
    * `:accent` — optional `:model | :reality | :neutral` tint applied
      to the sparkline stroke (overrides severity-derived stroke)
    * `:sub_label` — small helper text under the big value
    * `:class` — extra classes
  """
  attr :label, :string, required: true
  attr :score, :integer, required: true
  attr :unit, :string, default: "%"
  attr :sparkline, :list, default: nil
  attr :severity_override, :atom, default: nil
  attr :accent, :atom, default: nil
  attr :sub_label, :string, default: nil
  attr :class, :string, default: ""

  @spec probe_tile(map()) :: Phoenix.LiveView.Rendered.t()
  def probe_tile(assigns) do
    assigns =
      assigns
      |> assign(:clamped, clamp_score(assigns.score))
      |> assign(:severity, assigns.severity_override || score_severity(clamp_score(assigns.score)))

    ~H"""
    <article class={[
      "rounded-lg p-4 bg-gray-950 ring-1 ring-white/5 shadow-sm",
      @class
    ]}>
      <div class="flex items-start justify-between gap-2 mb-2">
        <span class="text-[10px] font-bold uppercase tracking-[0.2em] text-gray-400">
          {@label}
        </span>
      </div>
      <div class="flex items-baseline gap-1">
        <span class={[
          "text-3xl md:text-4xl font-bold tabular-nums leading-none",
          severity_text_class(@severity)
        ]}>
          {@clamped}
        </span>
        <span class={["text-sm font-semibold", severity_text_class(@severity)]}>
          {@unit}
        </span>
      </div>
      <p :if={@sub_label} class="text-[10px] text-gray-500 mt-1 uppercase tracking-wider">
        {@sub_label}
      </p>
      <svg
        :if={@sparkline}
        viewBox="0 0 120 28"
        width="100%"
        height="28"
        class="mt-3"
        aria-hidden="true"
      >
        <path
          d={sparkline_path(@sparkline, 120, 28)}
          fill="none"
          stroke-width="2"
          stroke-linecap="round"
          stroke-linejoin="round"
          class={[
            if(@accent, do: accent_stroke_class(@accent), else: severity_stroke_class(@severity))
          ]}
        />
      </svg>
    </article>
    """
  end

  @doc """
  Responsive wrapper rendering a row of probe tiles.

  ## Example

      <.probe_strip probes={[
        %{label: "ASSUMPTIONS", score: 97, sparkline: [1, 2, 3, 5, 8]},
        %{label: "FILTERED INPUT", score: 91, sparkline: [5, 5, 6, 6, 6]}
      ]} />
  """
  attr :probes, :list, default: nil
  attr :columns, :integer, default: 2
  attr :class, :string, default: ""
  slot :inner_block

  @spec probe_strip(map()) :: Phoenix.LiveView.Rendered.t()
  def probe_strip(assigns) do
    assigns = assign(assigns, :grid_classes, columns_class(assigns.columns))

    ~H"""
    <section class={["grid grid-cols-1 gap-4", @grid_classes, @class]}>
      <%= if @probes do %>
        <.probe_tile
          :for={p <- @probes}
          label={Map.fetch!(p, :label)}
          score={Map.fetch!(p, :score)}
          unit={Map.get(p, :unit, "%")}
          sparkline={Map.get(p, :sparkline)}
          severity_override={Map.get(p, :severity_override)}
          accent={Map.get(p, :accent)}
          sub_label={Map.get(p, :sub_label)}
        />
      <% else %>
        {render_slot(@inner_block)}
      <% end %>
    </section>
    """
  end

  @spec columns_class(integer()) :: String.t()
  defp columns_class(2), do: "sm:grid-cols-2"
  defp columns_class(3), do: "sm:grid-cols-2 lg:grid-cols-3"
  defp columns_class(4), do: "sm:grid-cols-2 lg:grid-cols-4"
  defp columns_class(_), do: "sm:grid-cols-2"
end
