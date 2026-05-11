defmodule PrismaticIssueIntel.GraphTest do
  use ExUnit.Case, async: false

  alias PrismaticIssueIntel.Graph

  setup do
    path =
      Path.join(
        System.tmp_dir!(),
        "issue_intel_graph_test_#{:erlang.unique_integer([:positive])}.json"
      )

    on_exit(fn -> File.rm_rf!(path) end)
    {:ok, path: path}
  end

  describe "init_db/1" do
    test "creates empty graph file when missing", %{path: path} do
      assert :ok = Graph.init_db(path)
      assert File.exists?(path)
    end

    test "is idempotent (no-op when file exists)", %{path: path} do
      assert :ok = Graph.init_db(path)
      first_mtime = File.stat!(path).mtime
      :timer.sleep(1100)
      assert :ok = Graph.init_db(path)
      second_mtime = File.stat!(path).mtime
      assert first_mtime == second_mtime
    end
  end

  describe "persist_node/2" do
    test "inserts a node and round-trips via get_node/2", %{path: path} do
      node = %{"id" => "issue-1", "type" => "Issue", "title" => "test"}
      assert {:ok, ^node} = Graph.persist_node(node, path)
      assert {:ok, ^node} = Graph.get_node("issue-1", path)
    end

    test "rejects node missing 'id' (NMND)", %{path: path} do
      assert {:error, :missing_node_id} = Graph.persist_node(%{"type" => "Issue"}, path)
    end

    test "rejects node missing 'type' (NMND)", %{path: path} do
      assert {:error, :missing_node_type} = Graph.persist_node(%{"id" => "x"}, path)
    end

    test "upserts (overwrites) on same id", %{path: path} do
      Graph.persist_node(%{"id" => "x", "type" => "T", "v" => 1}, path)
      Graph.persist_node(%{"id" => "x", "type" => "T", "v" => 2}, path)
      assert {:ok, %{"v" => 2}} = Graph.get_node("x", path)
    end
  end

  describe "persist_edges/2" do
    test "inserts edges and dedupes by {from, to, type}", %{path: path} do
      Graph.persist_node(%{"id" => "a", "type" => "T"}, path)
      Graph.persist_node(%{"id" => "b", "type" => "T"}, path)

      edges = [
        %{"from" => "a", "to" => "b", "type" => "REFERENCES"},
        %{"from" => "a", "to" => "b", "type" => "REFERENCES"}
      ]

      assert {:ok, 1} = Graph.persist_edges(edges, path)

      # second call adds zero
      assert {:ok, 0} = Graph.persist_edges(edges, path)
    end

    test "rejects malformed edges", %{path: path} do
      assert {:error, {:invalid_edges, 1}} =
               Graph.persist_edges([%{"from" => "a"}], path)
    end
  end

  describe "query_neighbors/3" do
    test "returns outgoing neighbors with edges", %{path: path} do
      Graph.persist_node(%{"id" => "a", "type" => "T"}, path)
      Graph.persist_node(%{"id" => "b", "type" => "T"}, path)

      Graph.persist_edges(
        [%{"from" => "a", "to" => "b", "type" => "REFERENCES"}],
        path
      )

      assert {:ok, [{neighbor, edge}]} = Graph.query_neighbors("a", :outgoing, path)
      assert neighbor["id"] == "b"
      assert edge["type"] == "REFERENCES"
    end

    test "returns incoming neighbors", %{path: path} do
      Graph.persist_node(%{"id" => "a", "type" => "T"}, path)
      Graph.persist_node(%{"id" => "b", "type" => "T"}, path)
      Graph.persist_edges([%{"from" => "a", "to" => "b", "type" => "REFERENCES"}], path)

      assert {:ok, [{neighbor, _edge}]} = Graph.query_neighbors("b", :incoming, path)
      assert neighbor["id"] == "a"
    end
  end

  describe "query_by_type/2" do
    test "returns all nodes of given type", %{path: path} do
      Graph.persist_node(%{"id" => "i1", "type" => "Issue"}, path)
      Graph.persist_node(%{"id" => "i2", "type" => "Issue"}, path)
      Graph.persist_node(%{"id" => "a1", "type" => "ADR"}, path)

      assert {:ok, issues} = Graph.query_by_type("Issue", path)
      assert length(issues) == 2
      assert Enum.all?(issues, fn n -> n["type"] == "Issue" end)
    end
  end

  describe "atomic write" do
    test "graph file is valid JSON after each operation", %{path: path} do
      Graph.persist_node(%{"id" => "x", "type" => "T"}, path)
      assert {:ok, body} = File.read(path)
      assert {:ok, parsed} = Jason.decode(body)
      assert parsed["schema_version"] == "1.0.0"
      assert is_map(parsed["nodes"])
      assert Map.has_key?(parsed["nodes"], "x")
    end
  end
end
