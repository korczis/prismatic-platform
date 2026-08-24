defmodule Knowledge.ResolverTest do
  use ExUnit.Case, async: true

  alias Knowledge.{Node, Edge, Graph, Resolver}

  defp node(id, title, path, links \\ []) do
    %Node{id: id, title: title, kind: :guide, source: %{path: path}, outgoing_links: links}
  end

  describe "resolve/1" do
    test "converts a resolvable relative markdown link into a :references edge" do
      a = node("doc:docs/a.md", "A", "docs/a.md", [{:md, "b.md"}])
      b = node("doc:docs/b.md", "B", "docs/b.md")

      result = %Graph.Result{nodes: [a, b], edges: []}
      resolved = Resolver.resolve(result)

      assert Enum.any?(resolved.edges, fn e ->
               e.from == "doc:docs/a.md" and e.to == "doc:docs/b.md" and e.type == :references
             end)
    end

    test "reports a relative link to a nonexistent in-scope file as broken" do
      a = node("doc:docs/a.md", "A", "docs/a.md", [{:md, "missing.md"}])
      result = %Graph.Result{nodes: [a], edges: []}
      resolved = Resolver.resolve(result)

      assert {"docs/a.md", "missing.md", :broken_relative_link} in resolved.broken_links
    end

    test "resolves a [[wikilink]] by exact title match" do
      a = node("doc:docs/a.md", "A", "docs/a.md", [{:wiki, "B"}])
      b = node("doc:docs/b.md", "B", "docs/b.md")

      result = %Graph.Result{nodes: [a, b], edges: []}
      resolved = Resolver.resolve(result)

      assert Enum.any?(resolved.edges, fn e -> e.from == a.id and e.to == b.id end)
    end

    test "an unresolved wikilink is reported, not silently dropped or fabricated" do
      a = node("doc:docs/a.md", "A", "docs/a.md", [{:wiki, "Nonexistent Title"}])
      result = %Graph.Result{nodes: [a], edges: []}
      resolved = Resolver.resolve(result)

      assert {"docs/a.md", "Nonexistent Title", :unresolved_wikilink} in resolved.broken_links
    end

    test "an extension-less relative link like LICENSE is not misclassified as a wikilink" do
      a = node("doc:docs/a.md", "A", "docs/a.md", [{:md, "LICENSE"}])
      result = %Graph.Result{nodes: [a], edges: []}
      resolved = Resolver.resolve(result)

      # Non-.md asset link — skipped, not reported as broken, not treated as
      # a wikilink lookup.
      refute Enum.any?(resolved.broken_links, fn {_p, target, _k} -> target == "LICENSE" end)
    end

    test "directory-style links (trailing slash) are not treated as broken" do
      a = node("doc:docs/a.md", "A", "docs/a.md", [{:md, "../adrs/"}])
      result = %Graph.Result{nodes: [a], edges: []}
      resolved = Resolver.resolve(result)

      assert resolved.broken_links == []
    end

    test "nodes with neither inbound nor outbound edges are orphans" do
      a = node("doc:docs/a.md", "A", "docs/a.md", [{:md, "b.md"}])
      b = node("doc:docs/b.md", "B", "docs/b.md")
      c = node("doc:docs/c.md", "C", "docs/c.md")

      result = %Graph.Result{nodes: [a, b, c], edges: []}
      resolved = Resolver.resolve(result)

      assert resolved.orphans == ["doc:docs/c.md"]
    end

    test "identical normalized titles across different paths are flagged as duplicate candidates" do
      a = node("doc:docs/a.md", "Same Title", "docs/a.md")
      b = node("doc:docs/b.md", "same title", "docs/b.md")

      result = %Graph.Result{nodes: [a, b], edges: []}
      resolved = Resolver.resolve(result)

      assert Enum.any?(resolved.duplicate_candidates, fn c -> c.reason == :same_title end)
    end

    test "link_targets_by_node exposes exactly the resolved targets for renderer reuse" do
      a = node("doc:docs/a.md", "A", "docs/a.md", [{:md, "b.md"}, {:md, "missing.md"}])
      b = node("doc:docs/b.md", "B", "docs/b.md")

      result = %Graph.Result{nodes: [a, b], edges: []}
      resolved = Resolver.resolve(result)

      assert resolved.link_targets_by_node["doc:docs/a.md"] == %{"b.md" => "doc:docs/b.md"}
    end

    test "pre-existing extractor-produced edges (e.g. ADR supersedes) pass through unchanged" do
      a = node("doc:docs/adrs/a.md", "A", "docs/adrs/a.md")
      existing_edge = Edge.new(a.id, "adr:0000", :supersedes, %{path: "docs/adrs/a.md"})

      result = %Graph.Result{nodes: [a], edges: [existing_edge]}
      resolved = Resolver.resolve(result)

      assert existing_edge in resolved.edges
    end
  end
end
