defmodule PrismaticWeb.Components.Visualizations.Cytoscape do
  @moduledoc """
  Cytoscape.js graph-visualization component — Dashboard Phase 2.

  Scales the Chart.js POC pattern (issue #1727) to interactive graphs: renders a
  fully-themed Cytoscape.js graph using `DashboardTheme` tokens, a loading
  skeleton, WCAG accessibility attributes (role="figure", aria-label), and
  integrates with the `VisualizationCytoscape` JavaScript hook via the
  `data-config` JSON attribute pattern.

  ## Supported layouts

  | Layout         | Engine            | Best for                          |
  |----------------|-------------------|-----------------------------------|
  | `cose`         | built-in physics  | general force-directed graphs     |
  | `fcose`        | cytoscape-fcose   | large graphs, fast force layout   |
  | `concentric`   | built-in          | hub-and-spoke / centrality        |
  | `grid`         | built-in          | uniform matrix arrangement        |
  | `circle`       | built-in          | small cyclic relationships        |
  | `breadthfirst` | built-in          | hierarchies / trees               |
  | `dagre`        | cytoscape-dagre   | directed acyclic graphs           |

  ## Element contract

  - `nodes`: list of maps with at least `:id` (label defaults to id, optional
    `:type`/`:group` drives palette colour). Non-map or id-less entries are
    dropped, not raised on.
  - `edges`: list of maps with at least `:source` and `:target` (optional
    `:label`, `:weight`). Edges with a missing endpoint are dropped.

  ## Live updates

  The container carries `phx-update="ignore"` so LiveView never clobbers the
  Cytoscape-managed DOM. As a consequence, **changing `:nodes`/`:edges` assigns
  after mount does NOT re-render the graph** — the attrs set the INITIAL graph
  only. To push a live update, send a client event from the LiveView:

      push_event(socket, "cytoscape:\#{id}:update", %{
        elements: %{nodes: [...], edges: [...]},
        layout: "cose"
      })

  The `VisualizationCytoscape` hook listens for that event and replaces the
  graph in place.
  """

  use Phoenix.Component

  alias PrismaticWeb.DashboardTheme

  @valid_layouts ~w(cose fcose concentric grid circle breadthfirst dagre)
  @default_layout "cose"

  @doc """
  Main Cytoscape.js visualization component.

  Renders an accessible figure container wired to the `VisualizationCytoscape`
  Phoenix hook. The full graph configuration (layout, elements, theme tokens) is
  serialized to `data-config` as JSON.
  """
  attr :id, :string, required: true, doc: "Unique graph element ID"
  attr :nodes, :list, default: [], doc: "Node maps with :id (and optional :label/:type)"
  attr :edges, :list, default: [], doc: "Edge maps with :source and :target"

  attr :layout, :string,
    default: @default_layout,
    doc: "Layout engine: cose | fcose | concentric | grid | circle | breadthfirst | dagre"

  attr :title, :string, default: nil, doc: "Graph title — also used as aria-label"
  attr :height, :string, default: "h-96", doc: "Tailwind height class for graph wrapper"
  attr :loading, :boolean, default: false, doc: "Show loading skeleton (no graph)"
  attr :error, :string, default: nil, doc: "Error message shown instead of graph"
  attr :theme, :string, default: "dark", doc: "Color theme: dark | light"
  attr :class, :string, default: "", doc: "Extra CSS classes on outer container"
  attr :rest, :global

  @spec cytoscape(map()) :: Phoenix.LiveView.Rendered.t()
  def cytoscape(assigns) do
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
              <p class="text-xs text-gray-500">Loading graph...</p>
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
              id={@id}
              role="figure"
              aria-label={@title || "Graph #{@id}"}
              phx-hook="VisualizationCytoscape"
              phx-update="ignore"
              data-config={build_config(assigns)}
              data-theme={@theme}
              class="w-full h-full"
              {@rest}
            >
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  @doc """
  Builds the Cytoscape.js config JSON (layout + elements + theme) from an
  assigns map.
  """
  @spec build_config(map()) :: String.t()
  def build_config(assigns) do
    layout = normalize_layout(Map.get(assigns, :layout, @default_layout))
    nodes = Map.get(assigns, :nodes, [])
    edges = Map.get(assigns, :edges, [])
    theme = Map.get(assigns, :theme, "dark")

    config = %{
      layout: layout,
      elements: %{
        nodes: build_elements(nodes, &node_data/2),
        edges: build_elements(edges, &edge_data/2)
      },
      theme: theme_tokens(theme)
    }

    # ZERO doctrine: a non-serializable node/edge value (struct, PID, atom
    # without a Jason.Encoder) must NOT crash the LiveView render. Fall back to
    # a valid empty graph that keeps the theme so the canvas still mounts.
    case Jason.encode(config) do
      {:ok, json} -> json
      {:error, _reason} -> empty_graph_json(layout, theme)
    end
  end

  # Maps a node/edge list to Cytoscape elements, dropping any entry the builder
  # rejects (non-map values, missing required keys) so a malformed item cannot
  # raise FunctionClauseError before the encoder runs (ZERO doctrine).
  defp build_elements(items, builder) do
    items
    |> Enum.with_index()
    |> Enum.flat_map(fn {item, index} ->
      case builder.(item, index) do
        nil -> []
        data -> [%{data: data}]
      end
    end)
  end

  # A compile-time-constant, provably-serializable last resort. If even the
  # theme-bearing empty graph fails to encode, this static literal still mounts
  # a valid (themeless) canvas — closing the ZERO path completely (no raise).
  @static_empty_graph ~s({"layout":"cose","elements":{"nodes":[],"edges":[]},"theme":{}})

  defp empty_graph_json(layout, theme) do
    case Jason.encode(%{
           layout: layout,
           elements: %{nodes: [], edges: []},
           theme: theme_tokens(theme)
         }) do
      {:ok, json} -> json
      {:error, _reason} -> @static_empty_graph
    end
  end

  @doc """
  Returns the layout name unchanged when valid, otherwise the safe default
  (`cose`). Prevents an unknown layout string from crashing the hook.
  """
  @spec normalize_layout(String.t()) :: String.t()
  def normalize_layout(layout) when layout in @valid_layouts, do: layout
  def normalize_layout(_layout), do: @default_layout

  @doc """
  Returns DashboardTheme graph tokens for JS hook consumption.
  """
  @spec theme_tokens(:dark | :light | String.t()) :: map()
  def theme_tokens(theme) when theme in [:dark, "dark"] do
    %{
      node: DashboardTheme.color(:neon_cyan),
      node_border: DashboardTheme.bg(:elevated),
      edge: DashboardTheme.chart_grid_color(),
      label: DashboardTheme.chart_text_color(),
      palette: DashboardTheme.chart_palette_extended(),
      bg: DashboardTheme.bg(:deep)
    }
  end

  def theme_tokens(_light) do
    %{
      node: DashboardTheme.color(:neon_cyan),
      node_border: "#E5E7EB",
      edge: "rgba(0, 0, 0, 0.12)",
      label: "rgba(0, 0, 0, 0.6)",
      palette: DashboardTheme.chart_palette_extended(),
      bg: "#F9FAFB"
    }
  end

  # Normalizes a node map into a Cytoscape `data` payload: stringified keys,
  # a guaranteed NON-EMPTY unique "id" (Cytoscape requires it — a blank id
  # silently drops the node or crashes the graph), and a "label" defaulting to
  # the id. Falls back to an index-derived id when none is supplied.
  defp node_data(node, index) when is_map(node) do
    base = stringify_keys(node)
    raw_id = base["id"] || base["name"]

    id =
      case raw_id do
        nil -> "node-#{index}"
        "" -> "node-#{index}"
        value -> safe_to_string(value)
      end

    base
    |> Map.put("id", id)
    |> Map.put("label", safe_to_string(base["label"] || id))
  end

  # Non-map entry (string, integer, struct): drop it rather than raise.
  defp node_data(_node, _index), do: nil

  # Normalizes an edge map into a Cytoscape `data` payload. An edge with a
  # missing/blank source or target is DROPPED (Cytoscape renders a malformed
  # disconnected edge otherwise) via the nil-endpoint clauses below.
  defp edge_data(edge, index) when is_map(edge) do
    base = stringify_keys(edge)
    source = blank_to_nil(base["source"])
    target = blank_to_nil(base["target"])
    build_edge(base, source, target, index)
  end

  # Non-map entry: drop it rather than raise.
  defp edge_data(_edge, _index), do: nil

  defp build_edge(_base, nil, _target, _index), do: nil
  defp build_edge(_base, _source, nil, _index), do: nil

  defp build_edge(base, source, target, index) do
    base
    |> Map.put("source", source)
    |> Map.put("target", target)
    |> Map.put_new("id", "e#{index}-#{source}-#{target}")
  end

  defp blank_to_nil(nil), do: nil
  defp blank_to_nil(""), do: nil

  defp blank_to_nil(value) do
    case safe_to_string(value) do
      "" -> nil
      str -> str
    end
  end

  defp stringify_keys(map) do
    Map.new(map, fn {key, value} -> {safe_to_string(key), value} end)
  end

  # ZERO doctrine: coercion of a caller-supplied value must NEVER raise. to_string/1
  # raises Protocol.UndefinedError for maps/lists/structs without String.Chars; fall
  # back to inspect/1 for those so build_config cannot crash before the JSON encoder.
  defp safe_to_string(value) when is_binary(value), do: value
  defp safe_to_string(value) when is_atom(value), do: to_string(value)
  defp safe_to_string(value) when is_number(value), do: to_string(value)

  defp safe_to_string(value) do
    if String.Chars.impl_for(value), do: to_string(value), else: inspect(value)
  end
end
