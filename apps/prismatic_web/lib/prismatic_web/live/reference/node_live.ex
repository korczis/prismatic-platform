defmodule PrismaticWeb.Reference.NodeLive do
  @moduledoc """
  Operator detail page for a single node in the platform reference graph
  (`Prismatic.Evidence.Reference`, see ADR-035).

  Resolves a `canonical_id` (or alias) to its node, then renders:

    * the node's own fields (kind, title, summary, scope, owner, status, ...)
    * outgoing references — what this node points at ("drill down")
    * incoming references / backlinks — what points at this node ("drill up",
      and the answer to "what breaks if this node changes")
    * an embedded 2-hop neighborhood graph via the shared PowerGraphCytoscape hook

  Route: `/hub/reference/nodes/:canonical_id`

  `canonical_id` values may contain slashes and dots (e.g. `docs/foo.md`).
  The `~p` sigil already percent-encodes interpolated path segments (a
  literal "/" becomes "%2F"), so links here interpolate the raw
  `canonical_id` directly — pre-encoding it would double-encode ("/" ->
  "%2F" -> "%252F") and break the link. On the read side, `handle_params/3`
  runs `URI.decode/1` on the incoming param defensively (Plug typically
  already decodes it, but this is a no-op in that case).
  """
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Flowbite.LoadingSkeleton
  import PrismaticWeb.Components.Flowbite.StatusBadge

  alias Prismatic.Evidence.Reference.Resolver

  require Logger

  @neighborhood_max_depth 2

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Reference Node")
      |> assign(:canonical_id, nil)
      |> assign(:node, nil)
      |> assign(:resolved_via_alias, false)
      |> assign(:outgoing, [])
      |> assign(:incoming, [])
      |> assign(:graph_data, %{nodes: [], edges: []})
      |> assign(:truncated, false)
      |> assign(:loading, true)
      |> assign(:error, nil)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"canonical_id" => raw_id}, _uri, socket) do
    canonical_id = URI.decode(raw_id)

    if connected?(socket) do
      send(self(), {:load_node, canonical_id})
    end

    {:noreply, assign(socket, canonical_id: canonical_id, loading: true, error: nil)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, loading: false, error: "Missing canonical_id")}
  end

  @impl true
  def handle_info({:load_node, canonical_id}, socket) do
    socket =
      try do
        load_node(socket, canonical_id)
      rescue
        e in [RuntimeError, Ecto.QueryError, DBConnection.ConnectionError, ArgumentError] ->
          Logger.warning("[Reference.NodeLive] Load failed for #{canonical_id}: #{Exception.message(e)}")
          assign(socket, loading: false, error: "Failed to load reference node")
      end

    {:noreply, socket}
  end

  def handle_info(msg, socket) do
    Logger.debug("[Reference.NodeLive] Unhandled message: #{inspect(msg)}")
    {:noreply, socket}
  end

  defp load_node(socket, canonical_id) do
    case Resolver.resolve(canonical_id) do
      nil ->
        assign(socket, loading: false, error: "Reference node not found: #{canonical_id}")

      node ->
        outgoing = Resolver.outgoing(node.id)
        incoming = Resolver.incoming(node.id)
        {:ok, neighborhood} = Resolver.traverse(node.id, :both, max_depth: @neighborhood_max_depth)

        socket
        |> assign(:node, node)
        |> assign(:resolved_via_alias, node.canonical_id != canonical_id)
        |> assign(:outgoing, outgoing)
        |> assign(:incoming, incoming)
        |> assign(:graph_data, build_graph_data(neighborhood))
        |> assign(:truncated, neighborhood.truncated)
        |> assign(:loading, false)
        |> assign(:error, nil)
        |> assign(:page_title, "Reference: #{node.title || node.canonical_id}")
    end
  end

  defp build_graph_data(%{nodes: nodes, edges: edges}) do
    cy_nodes =
      Enum.map(nodes, fn n ->
        %{
          id: n.id,
          label: n.title || n.canonical_id,
          type: to_string(n.kind),
          confidence: 1.0,
          source: n.canonical_id,
          connection_count: 0,
          metadata: %{"status" => to_string(n.status), "canonical_id" => n.canonical_id}
        }
      end)

    cy_edges =
      Enum.map(edges, fn e ->
        %{
          from: e.source_id,
          to: e.target_id,
          label: to_string(e.edge_type),
          weight: e.confidence || 1.0
        }
      end)

    %{nodes: cy_nodes, edges: cy_edges}
  end

  # -- Render --

  @impl true
  def render(assigns) do
    ~H"""
    <div class="px-3 py-4 sm:px-4 md:p-6 bg-gray-950 min-h-screen">
      <%= if @loading do %>
        <.list_skeleton items={5} />
      <% else %>
        <%= if @error do %>
          <.error_state message={@error} />
        <% else %>
          <.node_header node={@node} resolved_via_alias={@resolved_via_alias} canonical_id={@canonical_id} />

          <div class="grid grid-cols-1 lg:grid-cols-2 gap-4 mt-6">
            <.outgoing_panel edges={@outgoing} />
            <.incoming_panel edges={@incoming} />
          </div>

          <.graph_panel graph_data={@graph_data} truncated={@truncated} />
        <% end %>
      <% end %>
    </div>
    """
  end

  # -- Components --

  defp error_state(assigns) do
    ~H"""
    <div class="flex items-center justify-center min-h-[300px]">
      <div class="text-center">
        <div class="text-red-400 text-lg font-semibold mb-2">{@message}</div>
        <p class="text-gray-500 text-sm">
          Check for typos, or confirm the node has been registered via <code class="text-gray-400">Prismatic.Evidence.Reference.Node.upsert/1</code>.
        </p>
      </div>
    </div>
    """
  end

  defp node_header(assigns) do
    ~H"""
    <div class="bg-white/5 rounded-lg p-6 border border-white/5">
      <div class="flex items-start justify-between flex-wrap gap-4">
        <div class="min-w-0">
          <div class="flex items-center gap-2 mb-2 flex-wrap">
            <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-500/20 text-blue-300">
              {String.upcase(to_string(@node.kind))}
            </span>
            <.status_badge status={status_badge_atom(@node.status)} label={to_string(@node.status)} />
            <span class="text-xs text-gray-500">v{@node.version}</span>
          </div>
          <h1 class="text-2xl font-bold text-white break-words">{@node.title}</h1>
          <p class="text-gray-400 text-sm mt-1 font-mono break-all">{@node.canonical_id}</p>

          <%= if @resolved_via_alias do %>
            <p class="text-amber-400 text-xs mt-1">
              Resolved via alias "{@canonical_id}"
            </p>
          <% end %>

          <%= if @node.summary do %>
            <p class="text-gray-300 text-sm mt-3">{@node.summary}</p>
          <% end %>
        </div>
      </div>

      <div class="grid grid-cols-2 sm:grid-cols-4 gap-3 mt-4 pt-4 border-t border-white/5">
        <.field_cell label="Scope" value={@node.scope} />
        <.field_cell label="Owner" value={@node.owner || "—"} />
        <.field_cell label="Source Path" value={@node.source_path || "—"} mono={true} />
        <.field_cell label="Content Hash" value={short_hash(@node.content_hash)} mono={true} />
      </div>
    </div>
    """
  end

  defp field_cell(assigns) do
    assigns = assign_new(assigns, :mono, fn -> false end)

    ~H"""
    <div class="min-w-0">
      <p class="text-xs text-gray-500 mb-0.5">{@label}</p>
      <p class={"text-sm text-gray-200 truncate #{if @mono, do: "font-mono", else: ""}"}>{@value}</p>
    </div>
    """
  end

  defp outgoing_panel(assigns) do
    ~H"""
    <div class="bg-white/5 rounded-lg p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-4">
        Outgoing References ({length(@edges)})
      </h3>
      <p class="text-xs text-gray-500 mb-3">What this node references — drill down.</p>

      <%= if @edges == [] do %>
        <p class="text-gray-500 text-sm">No outgoing references.</p>
      <% else %>
        <ul class="space-y-1">
          <%= for edge <- @edges do %>
            <.edge_row edge_type={edge.edge_type} status={edge.status} node={edge.target} />
          <% end %>
        </ul>
      <% end %>
    </div>
    """
  end

  defp incoming_panel(assigns) do
    ~H"""
    <div class="bg-white/5 rounded-lg p-5 border border-white/5">
      <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider mb-4">
        Incoming References / Backlinks ({length(@edges)})
      </h3>
      <p class="text-xs text-gray-500 mb-3">
        What references this node — drill up. These are the nodes potentially
        affected if this node changes.
      </p>

      <%= if @edges == [] do %>
        <p class="text-gray-500 text-sm">No incoming references — this node is currently an orphan target.</p>
      <% else %>
        <ul class="space-y-1">
          <%= for edge <- @edges do %>
            <.edge_row edge_type={edge.edge_type} status={edge.status} node={edge.source} />
          <% end %>
        </ul>
      <% end %>
    </div>
    """
  end

  attr :edge_type, :atom, required: true
  attr :status, :atom, required: true
  attr :node, :any, required: true

  defp edge_row(assigns) do
    ~H"""
    <li class="flex items-center justify-between gap-2 py-2 border-b border-white/5 last:border-0">
      <div class="flex items-center gap-2 min-w-0">
        <span class="text-xs font-mono text-blue-400 shrink-0">{@edge_type}</span>
        <.link
          navigate={~p"/hub/reference/nodes/#{@node.canonical_id}"}
          class="text-sm text-white hover:text-blue-300 truncate"
        >
          {@node.title || @node.canonical_id}
        </.link>
      </div>
      <.status_badge status={status_badge_atom(@status)} label={to_string(@status)} />
    </li>
    """
  end

  defp graph_panel(assigns) do
    assigns = assign_new(assigns, :max_depth, fn -> @neighborhood_max_depth end)

    ~H"""
    <div class="mt-4 bg-white/5 rounded-lg border border-white/5 overflow-hidden">
      <div class="px-5 py-3 border-b border-white/5 flex items-center justify-between">
        <h3 class="text-sm font-semibold text-gray-400 uppercase tracking-wider">
          Neighborhood ({@max_depth}-hop)
        </h3>
        <%= if @truncated do %>
          <.status_badge status={:warning} label="truncated" />
        <% end %>
      </div>

      <%= if @graph_data.nodes == [] do %>
        <div class="flex items-center justify-center h-48 text-gray-500 text-sm">
          No graph data.
        </div>
      <% else %>
        <div
          id="reference-node-graph"
          phx-hook="PowerGraphCytoscape"
          data-nodes={Jason.encode!(@graph_data.nodes)}
          data-edges={Jason.encode!(@graph_data.edges)}
          data-layout="breadthfirst"
          class="w-full h-64 sm:h-80 md:h-96"
        >
        </div>
      <% end %>
    </div>
    """
  end

  # -- Helpers --

  defp status_badge_atom(:active), do: :completed
  defp status_badge_atom(:unresolved), do: :warning
  defp status_badge_atom(:deprecated), do: :warning
  defp status_badge_atom(:external), do: :info
  defp status_badge_atom(:superseded), do: :idle
  defp status_badge_atom(_), do: :idle

  defp short_hash(nil), do: "—"
  defp short_hash(hash) when is_binary(hash), do: String.slice(hash, 0, 12)
end
