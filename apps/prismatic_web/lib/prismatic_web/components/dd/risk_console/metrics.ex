defmodule PrismaticWeb.Components.DD.RiskConsole.Metrics do
  @moduledoc """
  KPI metric tiles for the M&A Risk Intelligence Console.

  Two components:

    * `metric_card/1` — a single KPI tile (label + big value + delta/trend).
      Parameterized by `tint` (`:red | :amber | :emerald | :blue | :indigo | :gray`).
    * `metric_bar/1` — a responsive grid wrapper (1/2/4 columns) that lays
      out 2-6 metric tiles in a single row.

  Both are pure Phoenix function components. Tailwind utility classes only;
  no custom CSS, no inline styles, no runtime logic (FLLM compliant).
  """

  use Phoenix.Component

  import PrismaticWeb.Components.DD.RiskConsole.Helpers

  @doc """
  Single KPI tile rendering label + big value + optional delta and icon.

  ## Attributes

    * `:label` — uppercase caption (e.g. `"CASE ACTIVE"`)
    * `:value` — display value (string or integer; integers are stringified)
    * `:hint` — secondary line under the value (e.g. `"Acme Holdings, a.s."`)
    * `:delta` — delta string shown next to trend arrow (e.g. `"+12"` or `"-3%"`)
    * `:trend` — `:up | :down | :flat`
    * `:tint` — color accent, see `Helpers.tint_ring_class/1`
    * `:icon` — heroicon class name, e.g. `"hero-bolt"`

  ## Example

      <.metric_card
        label="HOT ALERTS"
        value={7}
        delta="+3"
        trend={:up}
        tint={:red}
        icon="hero-fire"
        hint="last 5m"
      />
  """
  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :hint, :string, default: nil
  attr :delta, :string, default: nil
  attr :trend, :atom, values: [:up, :down, :flat, nil], default: nil
  attr :tint, :atom, default: :gray
  attr :icon, :string, default: nil
  attr :class, :string, default: ""

  @spec metric_card(map()) :: Phoenix.LiveView.Rendered.t()
  def metric_card(assigns) do
    assigns =
      assigns
      |> assign_new(:display_value, fn -> to_string(assigns.value) end)
      |> assign(:tint_classes, tint_ring_class(assigns.tint))
      |> assign(:value_color, tint_text_class(assigns.tint))

    ~H"""
    <div class={[
      "rounded-lg p-4 shadow-sm",
      @tint_classes,
      @class
    ]}>
      <div class="flex items-center justify-between mb-2">
        <span class="text-[10px] font-bold uppercase tracking-widest text-gray-400">
          {@label}
        </span>
        <span
          :if={@icon}
          class={["h-4 w-4 flex-shrink-0", @icon, tint_text_class(@tint)]}
          aria-hidden="true"
        >
        </span>
      </div>
      <div class={["text-3xl font-bold tabular-nums leading-none", @value_color]}>
        {@display_value}
      </div>
      <div class="flex items-center justify-between mt-2 gap-2">
        <span :if={@hint} class="text-xs text-gray-500 truncate">{@hint}</span>
        <span
          :if={@delta && @trend}
          class={["text-xs font-semibold flex items-center gap-1", trend_class(@trend)]}
        >
          <span aria-hidden="true">{trend_glyph(@trend)}</span>
          <span>{@delta}</span>
        </span>
      </div>
    </div>
    """
  end

  @doc """
  Responsive grid wrapper laying out a row of `metric_card/1` instances.

  Accepts a list of metric maps via the `:metrics` attribute (each with the
  same keys `metric_card/1` expects) OR an `:inner_block` slot with raw
  `<.metric_card/>` calls for full flexibility.

  ## Attributes

    * `:metrics` — list of metric maps (if omitted, the inner block is used)
    * `:columns` — number of columns on large screens (default 4; 2/3/4/5/6)
    * `:class` — extra classes on the grid container

  ## Example

      <.metric_bar metrics={[
        %{label: "CASE ACTIVE", value: 1, tint: :emerald, icon: "hero-check-circle", hint: "Acme Holdings"},
        %{label: "AUTO-SIGNALS", value: 42, tint: :indigo, icon: "hero-signal", delta: "+6", trend: :up},
        %{label: "HOT ALERTS", value: 7, tint: :red, icon: "hero-fire", delta: "+3", trend: :up},
        %{label: "SYSTEM LATENCY", value: "84ms", tint: :amber, icon: "hero-clock", delta: "-12ms", trend: :down}
      ]} />
  """
  attr :metrics, :list, default: nil
  attr :columns, :integer, default: 4
  attr :class, :string, default: ""
  slot :inner_block

  @spec metric_bar(map()) :: Phoenix.LiveView.Rendered.t()
  def metric_bar(assigns) do
    assigns = assign(assigns, :grid_classes, grid_columns_class(assigns.columns))

    ~H"""
    <section class={[
      "grid grid-cols-1 sm:grid-cols-2 gap-4 mb-6",
      @grid_classes,
      @class
    ]}>
      <%= if @metrics do %>
        <.metric_card
          :for={m <- @metrics}
          label={Map.fetch!(m, :label)}
          value={Map.fetch!(m, :value)}
          hint={Map.get(m, :hint)}
          delta={Map.get(m, :delta)}
          trend={Map.get(m, :trend)}
          tint={Map.get(m, :tint, :gray)}
          icon={Map.get(m, :icon)}
        />
      <% else %>
        {render_slot(@inner_block)}
      <% end %>
    </section>
    """
  end

  @spec grid_columns_class(integer()) :: String.t()
  defp grid_columns_class(2), do: "lg:grid-cols-2"
  defp grid_columns_class(3), do: "lg:grid-cols-3"
  defp grid_columns_class(4), do: "lg:grid-cols-4"
  defp grid_columns_class(5), do: "lg:grid-cols-5"
  defp grid_columns_class(6), do: "lg:grid-cols-6"
  defp grid_columns_class(_), do: "lg:grid-cols-4"
end
