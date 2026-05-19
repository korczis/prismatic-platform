# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function component, covered by render tests
# OTEL:NO_LOGGING_OK - UI primitive
defmodule PrismaticWeb.Components.PrismaticUI.VisualFrame do
  @moduledoc """
  Empty visualization frame — the integration point for the four
  visualization libraries that the Prismatic stack permits:

    * `:chart`     — Chart.js  (via `phx-hook="Chart"`)
    * `:graph`     — generic relationship graph hook
    * `:cytoscape` — Cytoscape.js
    * `:p5`        — p5.js sketches
    * `:three`     — Three.js scenes

  This foundation pass intentionally does NOT wire any of those hooks.
  The frame renders a labelled placeholder card carrying `data-*`
  attributes that the future JS hooks will consume. A LiveView can drop
  any of these into a panel today and replace the placeholder body
  later by attaching the corresponding hook.

  Pass a `Prismatic.PrismaticUI.VisualContract` (or a plain map with the
  same shape) via `:contract` to forward `data` and `options` to the
  hook attachment point.
  """
  use Phoenix.Component

  @kinds [:chart, :graph, :three, :p5, :cytoscape]

  attr :id, :string, required: true
  attr :kind, :atom, required: true, values: @kinds
  attr :title, :string, default: nil
  attr :description, :string, default: nil
  attr :contract, :any, default: nil, doc: "Optional VisualContract struct or map."
  attr :height, :string, default: "h-64", doc: "Tailwind height utility, e.g. `h-48`, `h-72`."
  attr :class, :string, default: nil
  attr :rest, :global

  @doc "Renders a hook-ready visualization placeholder."
  def empty_visualization_frame(assigns) do
    payload = contract_payload(assigns.contract)
    assigns = assign(assigns, :payload_json, payload)

    ~H"""
    <figure
      id={@id}
      data-prismatic-visual-frame
      data-kind={@kind}
      data-hook={hook_for(@kind)}
      data-payload={@payload_json}
      class={[
        "relative overflow-hidden rounded-xl border border-slate-800/80 bg-slate-950/70",
        "shadow-inner shadow-slate-950/40",
        @class
      ]}
      {@rest}
    >
      <div class={["absolute inset-x-6 top-0 h-px", kind_rail(@kind)]} aria-hidden="true" />

      <figcaption
        :if={@title || @description}
        class="flex items-start justify-between gap-3 border-b border-slate-800/60 px-4 py-3"
      >
        <div class="flex flex-col gap-0.5">
          <span class={[
            "inline-flex items-center gap-1.5 text-[10px] font-mono font-medium uppercase tracking-[0.2em]",
            kind_text(@kind)
          ]}>
            <span class={["h-1 w-1 rounded-full", kind_dot(@kind)]} />
            {kind_label(@kind)}
          </span>
          <p :if={@title} class="text-sm font-semibold text-slate-100">{@title}</p>
          <p :if={@description} class="text-xs text-slate-400">{@description}</p>
        </div>
      </figcaption>

      <div class={["relative flex w-full items-center justify-center", @height]}>
        <div class="pointer-events-none absolute inset-0 opacity-40">
          <div class={[
            "absolute inset-0 bg-[radial-gradient(circle_at_center,theme(colors.slate.900)_0%,transparent_70%)]"
          ]} />
        </div>
        <div class="relative flex flex-col items-center gap-2 px-6 py-4 text-center">
          <span class={[
            "inline-flex h-9 w-9 items-center justify-center rounded-full border bg-slate-950/80",
            kind_text(@kind),
            kind_border(@kind)
          ]}>
            {kind_glyph(@kind)}
          </span>
          <p class="text-[11px] font-mono uppercase tracking-[0.22em] text-slate-500">
            awaiting hook attachment
          </p>
          <p class="max-w-xs text-xs text-slate-400">
            {placeholder_hint(@kind)}
          </p>
        </div>
      </div>
    </figure>
    """
  end

  defp hook_for(:chart), do: "Chart"
  defp hook_for(:graph), do: "RelationshipGraph"
  defp hook_for(:cytoscape), do: "PowerGraphCytoscape"
  defp hook_for(:p5), do: "AcademyP5GenericHook"
  defp hook_for(:three), do: "LandingHero3D"

  defp kind_label(:chart), do: "chart.js · time series"
  defp kind_label(:graph), do: "graph · relationship"
  defp kind_label(:cytoscape), do: "cytoscape · topology"
  defp kind_label(:p5), do: "p5.js · simulation"
  defp kind_label(:three), do: "three.js · 3d scene"

  defp kind_glyph(:chart), do: "◊"
  defp kind_glyph(:graph), do: "◉"
  defp kind_glyph(:cytoscape), do: "✦"
  defp kind_glyph(:p5), do: "❋"
  defp kind_glyph(:three), do: "◇"

  defp kind_text(:chart), do: "text-cyan-300"
  defp kind_text(:graph), do: "text-violet-300"
  defp kind_text(:cytoscape), do: "text-fuchsia-300"
  defp kind_text(:p5), do: "text-emerald-300"
  defp kind_text(:three), do: "text-sky-300"

  defp kind_dot(:chart), do: "bg-cyan-400"
  defp kind_dot(:graph), do: "bg-violet-400"
  defp kind_dot(:cytoscape), do: "bg-fuchsia-400"
  defp kind_dot(:p5), do: "bg-emerald-400"
  defp kind_dot(:three), do: "bg-sky-400"

  defp kind_border(:chart), do: "border-cyan-500/40"
  defp kind_border(:graph), do: "border-violet-500/40"
  defp kind_border(:cytoscape), do: "border-fuchsia-500/40"
  defp kind_border(:p5), do: "border-emerald-500/40"
  defp kind_border(:three), do: "border-sky-500/40"

  defp kind_rail(:chart), do: "bg-gradient-to-r from-transparent via-cyan-400/60 to-transparent"

  defp kind_rail(:graph), do: "bg-gradient-to-r from-transparent via-violet-400/60 to-transparent"

  defp kind_rail(:cytoscape), do: "bg-gradient-to-r from-transparent via-fuchsia-400/60 to-transparent"

  defp kind_rail(:p5), do: "bg-gradient-to-r from-transparent via-emerald-400/60 to-transparent"

  defp kind_rail(:three), do: "bg-gradient-to-r from-transparent via-sky-400/60 to-transparent"

  defp placeholder_hint(:chart), do: "Chart.js hook receives series via data-payload; LiveView pushes updates."

  defp placeholder_hint(:graph), do: "Relationship graph; nodes/edges streamed as JSON payload."

  defp placeholder_hint(:cytoscape), do: "Cytoscape topology; layouts and elements flow from server."

  defp placeholder_hint(:p5), do: "p5.js sketch slot; LiveView controls play / pause / parameters."

  defp placeholder_hint(:three), do: "Three.js scene mount point; camera / objects driven by assigns."

  defp contract_payload(nil), do: "{}"

  defp contract_payload(%{data: data, options: options}) when is_map(data) and is_map(options) do
    Jason.encode!(%{data: serialize(data), options: serialize(options)})
  end

  defp contract_payload(%{} = map) do
    Jason.encode!(serialize(map))
  end

  # Recursively strips structs so Jason can encode payloads without
  # forcing every nested struct (Provenance, GraphSnapshot, ...) to
  # implement Jason.Encoder.
  defp serialize(%Prismatic.PrismaticUI.GraphSnapshot{} = snap) do
    %{
      nodes: Enum.map(snap.nodes, &serialize/1),
      edges: Enum.map(snap.edges, &serialize/1),
      layout: snap.layout,
      clusters: snap.clusters,
      filters: snap.filters,
      selected_node_id: snap.selected_node_id,
      confidence: snap.confidence
    }
  end

  defp serialize(%_{} = struct), do: struct |> Map.from_struct() |> serialize()

  defp serialize(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {k, serialize(v)} end)
  end

  defp serialize(list) when is_list(list), do: Enum.map(list, &serialize/1)

  defp serialize(value), do: value
end
