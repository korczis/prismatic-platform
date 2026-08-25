defmodule Knowledge.Renderer.Json do
  @moduledoc """
  Renders the resolved graph as `obsidian/_system/knowledge-graph.json`
  (spec §33/§40) — the machine-readable projection consumed by AI/LLM
  retrieval and any future non-Obsidian tooling.

  This is a direct projection of `Knowledge.Node`/`Knowledge.Edge` structs,
  not a scrape of the rendered Obsidian notes (spec §33: "ne sekundární
  scrape Obsidianu").
  """

  alias Knowledge.Resolver.Resolved

  @schema_version 1
  @generator_version "0.1.0"

  @spec render(Resolved.t()) :: String.t()
  def render(%Resolved{nodes_by_id: nodes_by_id, edges: edges}) do
    nodes =
      nodes_by_id
      |> Map.values()
      |> Enum.sort_by(& &1.id)
      |> Enum.map(&node_json/1)

    edges_json =
      edges
      |> Enum.uniq_by(&{&1.from, &1.to, &1.type})
      |> Enum.sort_by(&{&1.from, &1.to, &1.type})
      |> Enum.map(&edge_json/1)

    Jason.encode!(
      %{
        schema_version: @schema_version,
        generator_version: @generator_version,
        nodes: nodes,
        edges: edges_json
      },
      pretty: true
    )
  end

  defp node_json(node) do
    %{
      id: node.id,
      kind: node.kind,
      title: node.title,
      document_type: node.document_type,
      status: node.status,
      generated: node.generated,
      source: node.source,
      note: node.note_path,
      topics: node.topics,
      tags: node.tags,
      aliases: node.aliases,
      metadata: node.metadata
    }
  end

  defp edge_json(edge) do
    %{
      source: edge.from,
      target: edge.to,
      type: edge.type,
      confidence: edge.confidence,
      provenance: edge.provenance
    }
  end
end
