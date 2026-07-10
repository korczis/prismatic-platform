# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Covered by adapter contract tests
defmodule Prismatic.PrismaticUI.Adapters.GraphAdapter do
  @moduledoc """
  Adapter exposing a graph/topology snapshot to the runtime UI.

  Tries canonical Prismatic graph modules. Falls back to a tiny
  demonstration topology when no real graph source is reachable.
  """
  @behaviour Prismatic.PrismaticUI.Behaviours.WidgetSource

  alias Prismatic.PrismaticUI.{GraphSnapshot, Provenance, WidgetContract}

  @candidate_modules [Prismatic.Graph, Prismatic.GraphStore, Prismatic.Topology]

  @impl true
  def id, do: :topology_overview

  @impl true
  def label, do: "Topology overview"

  @impl true
  def family, do: :topology

  @impl true
  def capabilities, do: [:refresh, :inspect, :select, :filter, :drilldown]

  @impl true
  def default_params, do: %{layout: :preset}

  @impl true
  def snapshot(params) do
    case discover_graph(params) do
      {:real, module, %GraphSnapshot{} = snap} -> {:ok, real_contract(module, snap)}
      :unavailable -> {:ok, demo_contract(params)}
    end
  end

  @impl true
  def handle_interaction(_event, state), do: {:ok, state}

  defp discover_graph(_params) do
    Enum.find_value(@candidate_modules, :unavailable, fn module ->
      if Code.ensure_loaded?(module) and function_exported?(module, :snapshot, 1) do
        try do
          case module.snapshot(%{}) do
            %GraphSnapshot{} = snap -> {:real, module, snap}
            _ -> nil
          end
        rescue
          _e in [
            UndefinedFunctionError,
            ArgumentError,
            KeyError,
            MatchError,
            FunctionClauseError,
            RuntimeError,
            ErlangError
          ] ->
            nil
        end
      end
    end)
  end

  defp real_contract(module, %GraphSnapshot{} = snap) do
    provenance =
      Provenance.real(:graph, "#{inspect(module)}.snapshot/1",
        source_module: module,
        confidence: 0.85
      )

    WidgetContract.new(%{
      id: :topology_overview,
      key: "topology.overview",
      title: "Topology · Live graph",
      subtitle: "#{length(snap.nodes)} nodes · #{length(snap.edges)} edges",
      type: :graph_panel,
      family: :topology,
      status: :ok,
      capabilities: capabilities(),
      provenance: provenance,
      confidence: 0.85,
      payload: %{graph: %{snap | provenance: provenance}},
      demo?: false
    })
  end

  defp demo_contract(_params) do
    provenance =
      Provenance.demo("no graph source module exposes snapshot/1",
        source_module: __MODULE__,
        warnings: ["Tried #{inspect(@candidate_modules)} — wire one to enable real topology."]
      )

    snap =
      GraphSnapshot.new(%{
        nodes: demo_nodes(),
        edges: demo_edges(),
        layout: :concentric,
        provenance: provenance,
        confidence: 0.0
      })

    WidgetContract.new(%{
      id: :topology_overview,
      key: "topology.overview",
      title: "Topology · Demo graph",
      subtitle: "Demo fallback — wire a graph adapter for real topology",
      type: :graph_panel,
      family: :topology,
      status: :ok,
      capabilities: capabilities(),
      provenance: provenance,
      confidence: 0.0,
      payload: %{graph: snap},
      demo?: true
    })
  end

  defp demo_nodes do
    [
      %{id: "runtime", label: "Runtime", type: :system, status: :online, weight: 1.0},
      %{id: "agents", label: "Agents", type: :system, status: :online, weight: 0.9},
      %{id: "mcp", label: "MCP", type: :system, status: :online, weight: 0.8},
      %{id: "graph", label: "Graph store", type: :storage, status: :idle, weight: 0.7},
      %{id: "evidence", label: "Evidence chain", type: :system, status: :online, weight: 0.85},
      %{id: "ui", label: "Runtime UI", type: :surface, status: :online, weight: 1.0}
    ]
  end

  defp demo_edges do
    [
      %{id: "e1", source: "runtime", target: "agents", type: :supervises, weight: 1.0},
      %{id: "e2", source: "agents", target: "mcp", type: :calls, weight: 0.7},
      %{id: "e3", source: "agents", target: "graph", type: :reads, weight: 0.8},
      %{id: "e4", source: "mcp", target: "graph", type: :reads, weight: 0.6},
      %{id: "e5", source: "evidence", target: "graph", type: :appends, weight: 0.9},
      %{id: "e6", source: "ui", target: "runtime", type: :observes, weight: 0.4},
      %{id: "e7", source: "ui", target: "agents", type: :observes, weight: 0.4},
      %{id: "e8", source: "ui", target: "graph", type: :observes, weight: 0.5}
    ]
  end
end
