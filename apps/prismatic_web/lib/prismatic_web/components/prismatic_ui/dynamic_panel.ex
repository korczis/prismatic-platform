# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function component
defmodule PrismaticWeb.Components.PrismaticUI.DynamicPanel do
  @moduledoc """
  Widget-aware glass panel.

  Receives a `WidgetContract` and renders:
    1. Header — eyebrow (family), title, subtitle, status, refresh/inspect/pin controls
    2. Body — adapter-specific (metrics → chips, graphs → visualization frame, etc.)
    3. Footer — provenance footer (REAL / TELEMETRY / ... / DEMO FALLBACK)

  All interactions go upstream via `phx-click` events with `widget_id`.
  """
  use Phoenix.Component

  alias Prismatic.PrismaticUI.{GraphSnapshot, MetricSnapshot, WidgetContract}

  alias PrismaticWeb.Components.PrismaticUI.{
    DynamicMetric,
    InteractiveEmptyState,
    Panel,
    ProvenanceFooter,
    VisualFrame
  }

  attr :widget, WidgetContract, required: true
  attr :selected, :boolean, default: false
  attr :loading, :boolean, default: false
  attr :interactive, :boolean, default: true
  attr :compact, :boolean, default: false
  attr :stale_after_ms, :integer, default: 30_000
  attr :class, :string, default: nil
  attr :rest, :global

  slot :body_extra
  slot :footer_extra

  @doc "Renders a dynamic widget panel."
  def dynamic_panel(assigns) do
    assigns = assign(assigns, :stale?, stale?(assigns.widget, assigns.stale_after_ms))

    ~H"""
    <article
      data-prismatic-dynamic-panel
      data-widget-id={@widget.id}
      data-family={@widget.family}
      data-demo={@widget.demo?}
      data-selected={to_string(@selected)}
      data-stale={to_string(@stale?)}
      class={[
        "relative",
        @selected && "ring-2 ring-cyan-500/60",
        @class
      ]}
      {@rest}
    >
      <Panel.prismatic_panel
        id={"widget-#{@widget.id}"}
        title={@widget.title}
        subtitle={@widget.subtitle}
        eyebrow={eyebrow_for(@widget)}
        variant={family_variant(@widget.family)}
        size={if @compact, do: :compact, else: :regular}
        interactive={@interactive}
        loading={@loading || @widget.status == :loading}
        empty={@widget.status == :empty and not @loading}
        empty_message={"No payload for #{@widget.key}"}
        status={status_pill_for(@widget)}
        status_label={status_label_for(@widget)}
      >
        <:header_actions>
          <.panel_button
            :if={WidgetContract.capable?(@widget, :refresh)}
            label="refresh"
            event="refresh_widget"
            widget_id={@widget.id}
          />
          <.panel_button
            :if={WidgetContract.capable?(@widget, :inspect)}
            label="inspect"
            event="inspect_widget"
            widget_id={@widget.id}
          />
          <.panel_button
            :if={WidgetContract.capable?(@widget, :pin)}
            label="pin"
            event="pin_widget"
            widget_id={@widget.id}
          />
        </:header_actions>

        <div class="flex flex-col gap-3">
          <div
            :if={@stale?}
            class="flex items-center gap-2 rounded-md border border-amber-500/40 bg-amber-500/10 px-2 py-1 text-[10px] font-mono uppercase tracking-[0.18em] text-amber-200"
          >
            <span class="h-1.5 w-1.5 rounded-full bg-amber-400 animate-pulse" /> data may be stale · refresh recommended
          </div>

          <.body widget={@widget} />

          <div :if={@interactive && @widget.id} class="-mx-1 flex flex-wrap items-center gap-2 pt-1">
            <button
              type="button"
              phx-click="select_widget"
              phx-value-widget-id={to_string(@widget.id)}
              class={[
                "rounded-md border px-2 py-1 text-[10px] font-mono uppercase tracking-[0.18em] transition",
                "border-slate-700/80 bg-slate-900/60 text-slate-300 hover:bg-slate-900/80"
              ]}
            >
              {if @selected, do: "selected", else: "open · inspector"}
            </button>
          </div>

          {render_slot(@body_extra)}
        </div>

        <:footer>
          <ProvenanceFooter.provenance_footer provenance={@widget.provenance} compact={@compact} />
          {render_slot(@footer_extra)}
        </:footer>
      </Panel.prismatic_panel>
    </article>
    """
  end

  attr :widget, WidgetContract, required: true

  defp body(assigns) do
    case body_kind(assigns.widget) do
      :metrics -> metrics_body(assigns)
      :graph -> graph_body(assigns)
      :scenarios -> scenarios_body(assigns)
      :error -> error_body(assigns)
      :empty -> empty_body(assigns)
    end
  end

  defp body_kind(%WidgetContract{status: :error}), do: :error
  defp body_kind(%WidgetContract{payload: nil}), do: :empty
  defp body_kind(%WidgetContract{payload: %{metrics: list}}) when is_list(list), do: :metrics
  defp body_kind(%WidgetContract{payload: %{graph: %GraphSnapshot{}}}), do: :graph

  defp body_kind(%WidgetContract{payload: %{scenarios: list}}) when is_list(list) and list != [], do: :scenarios

  defp body_kind(_), do: :empty

  defp metrics_body(assigns) do
    metrics = assigns.widget.payload.metrics

    assigns = assign(assigns, :metrics, metrics)

    ~H"""
    <div class="grid grid-cols-1 gap-2 sm:grid-cols-2">
      <DynamicMetric.dynamic_metric_chip
        :for={metric <- @metrics}
        metric={ensure_metric(metric)}
        widget_id={@widget.id}
        interactive={true}
      />
    </div>
    """
  end

  defp graph_body(assigns) do
    graph = assigns.widget.payload.graph

    assigns =
      assigns
      |> assign(:graph, graph)
      |> assign(:node_count, length(graph.nodes))
      |> assign(:edge_count, length(graph.edges))

    ~H"""
    <div class="flex flex-col gap-3">
      <div class="flex flex-wrap items-center gap-2 text-[10px] font-mono uppercase tracking-[0.18em] text-slate-400">
        <span class="rounded-md border border-fuchsia-500/40 bg-fuchsia-500/10 px-2 py-0.5 text-fuchsia-200">
          nodes · {@node_count}
        </span>
        <span class="rounded-md border border-violet-500/40 bg-violet-500/10 px-2 py-0.5 text-violet-200">
          edges · {@edge_count}
        </span>
        <span class="rounded-md border border-slate-700/80 bg-slate-900/60 px-2 py-0.5 text-slate-300">
          layout · {@graph.layout}
        </span>
      </div>
      <VisualFrame.empty_visualization_frame
        id={"widget-#{@widget.id}-graph"}
        kind={:cytoscape}
        title={@widget.title}
        description={"#{@node_count} nodes · #{@edge_count} edges · awaiting Cytoscape.js attachment"}
        contract={%{data: @graph, options: %{}}}
        height="h-48"
      />
    </div>
    """
  end

  defp scenarios_body(assigns) do
    metrics = Map.get(assigns.widget.payload, :metrics, [])
    scenarios = Map.get(assigns.widget.payload, :scenarios, [])

    assigns =
      assigns
      |> assign(:metrics, metrics)
      |> assign(:scenarios, scenarios)
      |> assign(:scenario_count, length(scenarios))

    ~H"""
    <div class="flex flex-col gap-3">
      <div class="grid grid-cols-1 gap-2 sm:grid-cols-2">
        <DynamicMetric.dynamic_metric_chip
          :for={metric <- @metrics}
          metric={ensure_metric(metric)}
          widget_id={@widget.id}
          interactive={true}
        />
      </div>
      <p class="text-[11px] font-mono uppercase tracking-[0.18em] text-slate-500">
        scenarios · {@scenario_count}
      </p>
    </div>
    """
  end

  defp error_body(assigns) do
    ~H"""
    <div class="flex flex-col gap-2 rounded-md border border-rose-500/40 bg-rose-500/10 px-3 py-2 text-xs text-rose-200">
      <span class="text-[10px] font-mono uppercase tracking-[0.18em] text-rose-300">
        adapter error
      </span>
      <pre class="whitespace-pre-wrap break-words font-mono text-[11px]">{inspect(@widget.error)}</pre>
    </div>
    """
  end

  defp empty_body(assigns) do
    ~H"""
    <InteractiveEmptyState.interactive_empty_state
      reason={"No payload available for #{@widget.key}."}
      expected_adapter={inspect_data_source(@widget.data_source)}
      required_contract="Prismatic.PrismaticUI.WidgetContract"
      next_hook="Wire a real adapter or rely on DemoFallbackAdapter."
    />
    """
  end

  attr :label, :string, required: true
  attr :event, :string, required: true
  attr :widget_id, :any, required: true

  defp panel_button(assigns) do
    ~H"""
    <button
      type="button"
      phx-click={@event}
      phx-value-widget-id={to_string(@widget_id)}
      class={[
        "rounded-md border px-2 py-0.5 text-[10px] font-mono uppercase tracking-[0.18em] transition",
        "border-slate-700/80 bg-slate-900/60 text-slate-300 hover:bg-slate-900/80 hover:text-slate-100"
      ]}
    >
      {@label}
    </button>
    """
  end

  defp ensure_metric(%MetricSnapshot{} = m), do: m

  defp ensure_metric(%{} = attrs), do: MetricSnapshot.new(attrs)

  defp eyebrow_for(%WidgetContract{family: family, demo?: true}), do: "#{family} · demo"

  defp eyebrow_for(%WidgetContract{family: family}), do: to_string(family)

  defp family_variant(:topology), do: :graph
  defp family_variant(:runtime), do: :ops
  defp family_variant(:orchestration), do: :graph
  defp family_variant(:evidence), do: :evidence
  defp family_variant(:simulation), do: :simulation
  defp family_variant(:quality), do: :ops
  defp family_variant(:agent), do: :graph
  defp family_variant(:mcp), do: :evidence
  defp family_variant(:storage), do: :core
  defp family_variant(:security), do: :evidence
  defp family_variant(:doctrine), do: :core
  defp family_variant(_), do: :core

  defp status_pill_for(%WidgetContract{status: :error}), do: :critical
  defp status_pill_for(%WidgetContract{status: :loading}), do: :running
  defp status_pill_for(%WidgetContract{status: :stale}), do: :warning
  defp status_pill_for(%WidgetContract{status: :empty}), do: :idle
  defp status_pill_for(%WidgetContract{demo?: true}), do: :warning
  defp status_pill_for(_), do: :online

  defp status_label_for(%WidgetContract{demo?: true}), do: "demo"
  defp status_label_for(%WidgetContract{status: status}), do: to_string(status)

  defp stale?(%WidgetContract{last_updated_at: nil}, _), do: false

  defp stale?(%WidgetContract{last_updated_at: %DateTime{} = ts}, stale_after_ms) do
    DateTime.diff(DateTime.utc_now(), ts, :millisecond) > stale_after_ms
  end

  defp stale?(_, _), do: false

  defp inspect_data_source(nil), do: nil
  defp inspect_data_source(%{module: module}), do: inspect(module)
  defp inspect_data_source(other), do: inspect(other)
end
