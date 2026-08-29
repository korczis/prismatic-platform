defmodule PrismaticWeb.Landing.ArchitectureGraphTest do
  @moduledoc """
  Behavioural pins for the landing-page architecture graph.

  The graph is derived from the real `apps/*/mix.exs` files on disk, so these
  tests assert invariants, referential integrity and classification behaviour.
  They deliberately never assert how many nodes or edges come back — that count
  changes whenever an umbrella app is added or retired, and pinning it would
  turn this file into a floor that blocks cleanup.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Landing.ArchitectureGraph

  @moduletag :unit

  # `test/prismatic_web/landing` -> `apps`, the same directory the module under
  # test resolves for itself from `lib/prismatic_web/landing`.
  @apps_dir Path.expand("../../../..", __DIR__)

  @node_keys [:id, :label, :category, :color, :size, :degree, :files]
  @hex_color ~r/^#[0-9a-f]{6}$/

  setup_all do
    {:ok, graph: ArchitectureGraph.build()}
  end

  describe "build/0 top-level shape" do
    test "returns the four sections the landing LiveView renders", %{graph: graph} do
      assert %{nodes: nodes, edges: edges, categories: categories, stats: stats} = graph
      assert is_list(nodes)
      assert is_list(edges)
      assert is_list(categories)
      assert is_map(stats)
    end

    test "actually reads the umbrella, so the invariants below are not vacuous", %{graph: graph} do
      # Not a catalogue-size assertion: every other test here quantifies over
      # nodes/edges and would pass trivially on an empty graph. This one only
      # proves the filesystem/regex path produced *something*.
      refute graph.nodes == []
      refute graph.edges == []
    end
  end

  describe "build/0 nodes" do
    test "each node carries the keys the renderer reads, with usable values", %{graph: graph} do
      for graph_node <- graph.nodes do
        for key <- @node_keys do
          assert Map.has_key?(graph_node, key), "node #{inspect(graph_node)} is missing #{key}"
        end

        assert is_binary(graph_node.id) and graph_node.id != ""
        assert is_binary(graph_node.label) and graph_node.label != ""
        assert is_binary(graph_node.category) and graph_node.category != ""
        assert graph_node.color =~ @hex_color
        assert is_integer(graph_node.size) and graph_node.size >= 0
        assert is_integer(graph_node.degree) and graph_node.degree >= 0
        assert is_integer(graph_node.files) and graph_node.files >= 0
      end
    end

    test "node ids are unique", %{graph: graph} do
      ids = Enum.map(graph.nodes, & &1.id)
      assert ids -- Enum.uniq(ids) == []
    end

    test "every node is a real umbrella app directory holding a mix.exs", %{graph: graph} do
      # Also proves loose files in `apps/` (README.md and friends) are filtered
      # out rather than becoming nodes.
      for id <- Enum.map(graph.nodes, & &1.id) do
        assert File.regular?(Path.join([@apps_dir, id, "mix.exs"])),
               "node #{id} has no apps/#{id}/mix.exs"
      end
    end

    test "nodes are emitted in sorted id order", %{graph: graph} do
      ids = Enum.map(graph.nodes, & &1.id)
      assert ids == Enum.sort(ids)
    end

    test "labels drop the prismatic_ prefix and the underscores", %{graph: graph} do
      assert node_for(graph, "prismatic_web").label == "web"
      assert node_for(graph, "prismatic_storage_core").label == "storage core"
      assert node_for(graph, "app_ide").label == "app ide"

      for graph_node <- graph.nodes do
        refute String.contains?(graph_node.label, "_")
        refute String.starts_with?(graph_node.label, "prismatic ")
      end
    end
  end

  describe "build/0 edges" do
    test "every edge references node ids that exist", %{graph: graph} do
      ids = MapSet.new(graph.nodes, & &1.id)

      for %{source: source, target: target} <- graph.edges do
        assert MapSet.member?(ids, source), "edge source #{source} is not a node"
        assert MapSet.member?(ids, target), "edge target #{target} is not a node"
      end
    end

    test "edges carry exactly source and target", %{graph: graph} do
      for edge <- graph.edges do
        assert Enum.sort(Map.keys(edge)) == [:source, :target]
      end
    end

    test "no app depends on itself", %{graph: graph} do
      assert Enum.filter(graph.edges, &(&1.source == &1.target)) == []
    end

    test "no duplicate source/target pair is emitted", %{graph: graph} do
      pairs = Enum.map(graph.edges, &{&1.source, &1.target})
      assert pairs -- Enum.uniq(pairs) == []
    end

    test "every declared in_umbrella dependency becomes an edge", %{graph: graph} do
      # Independent oracle: re-derive the dependency set straight from each
      # mix.exs with a line-oriented scan (comment lines dropped, `in_umbrella:
      # true` required) and demand the graph contains each one.
      ids = MapSet.new(graph.nodes, & &1.id)
      pairs = MapSet.new(graph.edges, &{&1.source, &1.target})

      for app <- Enum.map(graph.nodes, & &1.id),
          dep <- declared_umbrella_deps(app),
          dep != app,
          MapSet.member?(ids, dep) do
        assert MapSet.member?(pairs, {app, dep}),
               "apps/#{app}/mix.exs declares #{dep} but no #{app} -> #{dep} edge was produced"
      end
    end
  end

  describe "build/0 node sizing" do
    test "size and degree both equal the count of incident edges", %{graph: graph} do
      for graph_node <- graph.nodes do
        incident =
          Enum.count(graph.edges, fn %{source: source, target: target} ->
            source == graph_node.id or target == graph_node.id
          end)

        assert graph_node.degree == incident, "#{graph_node.id} degree != incident edges"
        assert graph_node.size == incident, "#{graph_node.id} size != incident edges"
      end
    end

    test "an app touched by no edge has degree 0", %{graph: graph} do
      touched =
        graph.edges
        |> MapSet.new(& &1.source)
        |> MapSet.union(MapSet.new(graph.edges, & &1.target))

      for graph_node <- graph.nodes, not MapSet.member?(touched, graph_node.id) do
        assert graph_node.degree == 0
        assert graph_node.size == 0
      end
    end
  end

  describe "build/0 categories" do
    test "the legend lists exactly the categories the nodes use", %{graph: graph} do
      assert MapSet.new(graph.categories, & &1.id) == MapSet.new(graph.nodes, & &1.category)
    end

    test "the legend has one entry per category", %{graph: graph} do
      ids = Enum.map(graph.categories, & &1.id)
      assert ids -- Enum.uniq(ids) == []
    end

    test "each legend entry carries an id, a label and a hex colour", %{graph: graph} do
      for category <- graph.categories do
        assert Enum.sort(Map.keys(category)) == [:color, :id, :label]
        assert category.label != ""
        assert category.color =~ @hex_color
      end
    end

    test "a node's colour is its own category's legend colour", %{graph: graph} do
      colors = Map.new(graph.categories, &{&1.id, &1.color})

      for graph_node <- graph.nodes do
        assert graph_node.color == colors[graph_node.category],
               "#{graph_node.id} is #{graph_node.category} but coloured #{graph_node.color}"
      end
    end

    test "the legend keeps classification-rule order, not node order", %{graph: graph} do
      order = ~w(kernel storage intelligence osint web agents safety runtime domain)
      used = used_categories(graph)

      assert Enum.map(graph.categories, & &1.id) == Enum.filter(order, &(&1 in used))
    end
  end

  describe "classification" do
    test "apps are classified by name pattern", %{graph: graph} do
      assert node_for(graph, "prismatic_kernel").category == "kernel"
      assert node_for(graph, "prismatic_storage_core").category == "storage"
      assert node_for(graph, "prismatic_nabla").category == "intelligence"
      assert node_for(graph, "prismatic_osint_core").category == "osint"
      assert node_for(graph, "prismatic_web").category == "web"
      assert node_for(graph, "prismatic_claude").category == "agents"
      assert node_for(graph, "prismatic_safety").category == "safety"
      assert node_for(graph, "prismatic").category == "runtime"
    end

    test "the first matching rule wins, so an OSINT _web app is OSINT not Web", %{graph: graph} do
      # The OSINT rule is declared ahead of the `_web$` rule.
      assert node_for(graph, "prismatic_hawkeye_web").category == "osint"
      assert node_for(graph, "prismatic_perimeter_web").category == "osint"
      # A `_web` app that no earlier rule claims still falls to Web.
      assert node_for(graph, "prismatic_ir_pvm_web").category == "web"
    end

    test "apps matched by no rule fall through to the domain catch-all", %{graph: graph} do
      auth = node_for(graph, "prismatic_auth")

      assert auth.category == "domain"
      assert auth.color == "#64748b"
    end
  end

  describe "stats" do
    test "counts describe the collections actually emitted", %{graph: graph} do
      assert graph.stats.node_count == length(graph.nodes)
      assert graph.stats.edge_count == length(graph.edges)
    end

    test "generated_at is a UTC ISO8601 stamp at or before now", %{graph: graph} do
      assert {:ok, generated_at, 0} = DateTime.from_iso8601(graph.stats.generated_at)
      assert DateTime.compare(generated_at, DateTime.utc_now()) in [:lt, :eq]
    end
  end

  describe "caching" do
    test "build/0 serves the cached graph and rebuild/0 replaces it" do
      first = ArchitectureGraph.build()

      assert ArchitectureGraph.build() == first
      assert ArchitectureGraph.build().stats.generated_at == first.stats.generated_at

      rebuilt = ArchitectureGraph.rebuild()

      refute rebuilt.stats.generated_at == first.stats.generated_at
      assert ArchitectureGraph.build().stats.generated_at == rebuilt.stats.generated_at
      assert Enum.map(rebuilt.nodes, & &1.id) == Enum.map(first.nodes, & &1.id)
    end
  end

  defp used_categories(graph), do: Enum.map(graph.nodes, & &1.category)

  defp node_for(graph, id) do
    Enum.find(graph.nodes, &(&1.id == id)) ||
      flunk("expected umbrella app #{id} to appear as a node in the architecture graph")
  end

  defp declared_umbrella_deps(app) do
    [@apps_dir, app, "mix.exs"]
    |> Path.join()
    |> File.read!()
    |> String.split("\n")
    |> Enum.reject(&(&1 =~ ~r/^\s*#/))
    |> Enum.flat_map(fn line ->
      case Regex.run(~r/\{:([a-z][a-z0-9_]*),\s*in_umbrella:\s*true/, line) do
        [_, dep] -> [dep]
        nil -> []
      end
    end)
    |> Enum.uniq()
  end
end
