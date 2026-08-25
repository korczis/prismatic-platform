defmodule Knowledge.Resolver do
  @moduledoc """
  Resolves raw extraction output into a graph ready for rendering:

    1. Resolves each node's `outgoing_links` (relative Markdown paths, already
       collected by the extractor) against the node index, converting
       resolvable in-scope targets into `:references` edges.
    2. Emits `Knowledge.Node` titles as an alias index for later wikilink
       rendering (`Knowledge.Renderer.Obsidian` uses this to decide whether
       "[Foo](../bar.md)" can safely become "[[Foo]]").
    3. Runs structural analysis: broken links, orphans (no inbound or
       outbound edges), and near-duplicate title detection — feeding
       `_system/broken-links.md`, `_system/orphans.md`, `_system/duplicates.md`.

  This module explicitly does NOT do semantic ("this prose mentions a
  concept name") wikilinking — that requires judgment about what counts as
  a meaningful concept mention vs. incidental word overlap, which is a
  synthesis task deliberately left to the canonical-note authoring pass
  (LLM-assisted, bounded to major subsystems) rather than blanket regex
  matching across 3,600+ documents. Blanket keyword-matching here would
  produce exactly the "blue plague" the spec explicitly warns against
  (§9: "ne modrý mor").
  """

  alias Knowledge.{Node, Edge, Graph}

  defmodule Resolved do
    @moduledoc "Fully resolved graph, ready for rendering and validation."
    defstruct nodes_by_id: %{},
              edges: [],
              broken_links: [],
              orphans: [],
              duplicate_candidates: [],
              # %{node_id => %{original_link_target_string => resolved_node_id}}
              # — computed once here so renderers (Knowledge.Renderer.Obsidian,
              # via Mix.Tasks.Knowledge.Sync) never re-derive link resolution
              # path math themselves; they just look this map up.
              link_targets_by_node: %{}
  end

  @doc "Resolve a raw `Knowledge.Graph.Result` into a `Resolved` graph."
  @spec resolve(Graph.Result.t()) :: Resolved.t()
  def resolve(%Graph.Result{nodes: nodes, edges: edges}) do
    by_id = Graph.index_by_id(nodes)
    by_path = index_by_source_path(nodes)

    {reference_edges, broken, link_targets_by_node} = resolve_links(nodes, by_id, by_path)
    all_edges = edges ++ reference_edges

    %Resolved{
      nodes_by_id: by_id,
      edges: all_edges,
      broken_links: broken,
      orphans: find_orphans(nodes, all_edges),
      duplicate_candidates: find_duplicate_candidates(nodes),
      link_targets_by_node: link_targets_by_node
    }
  end

  # ---------------------------------------------------------------------
  # Link resolution: relative path -> node id, or a recorded broken link
  # ---------------------------------------------------------------------

  defp index_by_source_path(nodes) do
    Map.new(nodes, fn node -> {node.source.path, node} end)
  end

  defp resolve_links(nodes, by_id, by_path) do
    Enum.reduce(nodes, {[], [], %{}}, fn node, {edges_acc, broken_acc, targets_acc} ->
      {node_edges, node_broken, node_targets} =
        Enum.reduce(node.outgoing_links, {[], [], %{}}, fn {link_type, target}, {e, b, t} ->
          case resolve_one_link(node, link_type, target, by_id, by_path) do
            {:ok, target_id} ->
              edge =
                Edge.new(node.id, target_id, :references, %{path: node.source.path}, :explicit)

              {[edge | e], b, Map.put(t, target, target_id)}

            :wikilink_unresolved ->
              # Already-authored [[wikilinks]] to titles we don't have a note
              # for are reported but not fabricated into a fake edge.
              {e, [{node.source.path, target, :unresolved_wikilink} | b], t}

            :external_or_skip ->
              {e, b, t}

            :not_found ->
              {e, [{node.source.path, target, :broken_relative_link} | b], t}
          end
        end)

      {
        node_edges ++ edges_acc,
        node_broken ++ broken_acc,
        if(node_targets == %{}, do: targets_acc, else: Map.put(targets_acc, node.id, node_targets))
      }
    end)
  end

  # Dispatch on the link's actual source syntax (tagged by the extractor),
  # never on the target string's shape — an extension-less relative link
  # like `[GHL](LICENSE)` is a real Markdown link, not a wikilink, purely
  # because of how it was written in the source, not what it looks like.
  defp resolve_one_link(_node, :wiki, target, by_id, _by_path), do: resolve_wikilink(target, by_id)

  defp resolve_one_link(node, :md, target, _by_id, by_path),
    do: resolve_relative_path(node, target, by_path)

  defp resolve_wikilink(link, by_id) do
    match =
      Enum.find(by_id, fn {_id, node} -> String.downcase(node.title) == String.downcase(link) end)

    case match do
      {id, _node} -> {:ok, id}
      nil -> :wikilink_unresolved
    end
  end

  defp resolve_relative_path(node, link, by_path) do
    base_dir = node.source.path |> Path.dirname()
    resolved = Path.join(base_dir, link) |> Path.expand("/") |> String.trim_leading("/")

    case Map.get(by_path, resolved) do
      %Node{id: id} ->
        {:ok, id}

      nil ->
        # Directory-style links ("../adrs/") and non-Markdown assets
        # (images, JSON) are not broken-link candidates in this pass.
        if directory_or_asset_link?(link), do: :external_or_skip, else: :not_found
    end
  end

  defp directory_or_asset_link?(link) do
    String.ends_with?(link, "/") or not String.ends_with?(link, [".md", ".markdown"])
  end

  # ---------------------------------------------------------------------
  # Orphan detection
  # ---------------------------------------------------------------------

  defp find_orphans(nodes, edges) do
    connected =
      edges
      |> Enum.flat_map(fn e -> [e.from, e.to] end)
      |> MapSet.new()

    nodes
    |> Enum.reject(&(&1.id in connected))
    |> Enum.map(& &1.id)
  end

  # ---------------------------------------------------------------------
  # Duplicate candidate detection: same normalized title, OR same basename
  # under different directories. This is a REPORT, not an automatic merge —
  # spec §18/§10 require human review before treating two documents as one.
  # ---------------------------------------------------------------------

  defp find_duplicate_candidates(nodes) do
    by_normalized_title =
      Enum.group_by(nodes, fn node -> normalize_title(node.title) end)

    by_basename =
      Enum.group_by(nodes, fn node -> node.source.path |> Path.basename() end)

    title_dupes =
      by_normalized_title
      |> Enum.filter(fn {title, group} -> title != "" and length(group) > 1 end)
      |> Enum.map(fn {title, group} ->
        %{reason: :same_title, key: title, paths: Enum.map(group, & &1.source.path)}
      end)

    basename_dupes =
      by_basename
      |> Enum.filter(fn {_name, group} -> length(group) > 1 end)
      |> Enum.map(fn {name, group} ->
        %{reason: :same_filename, key: name, paths: Enum.map(group, & &1.source.path)}
      end)

    (title_dupes ++ basename_dupes)
    |> Enum.uniq_by(fn %{paths: paths} -> Enum.sort(paths) end)
  end

  defp normalize_title(title) do
    title
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\p{N}\s]/u, "")
    |> String.trim()
  end
end
