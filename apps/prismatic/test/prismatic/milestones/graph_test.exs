defmodule Prismatic.Milestones.GraphTest do
  use ExUnit.Case, async: true

  alias Prismatic.Milestones.Graph

  doctest Graph

  defp issue(key, requires \\ [], supersedes \\ []),
    do: %{key: key, requires: requires, supersedes: supersedes}

  describe "build/1 shapes" do
    test "linear chain" do
      graph = Graph.build([issue("a"), issue("b", ["a"]), issue("c", ["b"])])
      assert Graph.valid?(graph)
      assert graph.order == ["a", "b", "c"]
      assert graph.levels == [["a"], ["b"], ["c"]]
      assert Graph.critical_path(graph) == ["a", "b", "c"]
      assert Graph.edges(graph) == [{"b", "a"}, {"c", "b"}]
    end

    test "parallel branches share a level" do
      graph = Graph.build([issue("root"), issue("x", ["root"]), issue("y", ["root"])])
      assert graph.levels == [["root"], ["x", "y"]]
      assert graph.dependents["root"] == ["x", "y"]
    end

    test "diamond dependency" do
      graph =
        Graph.build([issue("a"), issue("b", ["a"]), issue("c", ["a"]), issue("d", ["b", "c"])])

      assert Graph.valid?(graph)
      assert graph.levels == [["a"], ["b", "c"], ["d"]]
      assert Graph.critical_path(graph) == ["a", "b", "d"]

      assert Graph.ready(graph, MapSet.new(["a", "b"]), %{}) == %{
               ready: ["c"],
               blocked: %{"d" => [{:requires_open, "c"}]},
               done: ["a", "b"]
             }
    end

    test "cycle is reported with its path and disables ordering" do
      graph =
        Graph.build([issue("a", ["c"]), issue("b", ["a"]), issue("c", ["b"]), issue("free")])

      refute Graph.valid?(graph)
      assert graph.cycles == [["a", "b", "c"]]
      assert graph.order == nil
      assert graph.levels == []
      assert Graph.critical_path(graph) == []

      %{ready: ready, blocked: blocked} = Graph.ready(graph, MapSet.new(), %{})
      assert ready == ["free"]
      assert {:in_cycle, ["a", "b", "c"]} in blocked["a"]
    end

    test "missing and self dependencies are recorded, not silently dropped" do
      graph = Graph.build([issue("a", ["ghost"]), issue("b", ["b"])])
      assert graph.missing == [{"a", "ghost"}]
      assert graph.self_dependencies == ["b"]
      refute Graph.valid?(graph)

      %{blocked: blocked} = Graph.ready(graph, MapSet.new(), %{})
      assert blocked["a"] == [{:missing_dependency, "ghost"}]
    end

    test "duplicate keys are detected" do
      graph = Graph.build([issue("dup"), issue("dup")])
      assert graph.duplicates == ["dup"]
      refute Graph.valid?(graph)
    end

    test "nil keys are ignored rather than crashing" do
      graph = Graph.build([%{key: nil, requires: [], supersedes: []}, issue("a")])
      assert graph.keys == ["a"]
    end
  end

  describe "ready/3" do
    test "already-completed dependency makes the dependent ready" do
      graph = Graph.build([issue("a"), issue("b", ["a"])])
      assert %{ready: ["b"], done: ["a"]} = Graph.ready(graph, MapSet.new(["a"]), %{})
    end

    test "an external block (unresolved decision) keeps an otherwise ready issue blocked" do
      graph = Graph.build([issue("a")])

      assert %{ready: [], blocked: %{"a" => [{:blocked, {:needs_decision, ["D-2"]}}]}} =
               Graph.ready(graph, MapSet.new(), %{"a" => {:needs_decision, ["D-2"]}})
    end

    test "a superseded issue is never ready and its dependents follow the successor" do
      graph = Graph.build([issue("old"), issue("new", [], ["old"]), issue("child", ["old"])])
      assert graph.superseded == %{"old" => "new"}
      assert graph.requires["child"] == ["new"]

      %{ready: ready, blocked: blocked} = Graph.ready(graph, MapSet.new(), %{})
      assert ready == ["new"]
      assert blocked["old"] == [{:superseded_by, "new"}]
      assert blocked["child"] == [{:requires_open, "new"}]

      assert %{ready: ["child"]} = Graph.ready(graph, MapSet.new(["new"]), %{})
    end

    test "supersede chains resolve to the executable successor" do
      graph =
        Graph.build([
          issue("old"),
          issue("mid", [], ["old"]),
          issue("new", [], ["mid"]),
          issue("child", ["old"])
        ])

      assert graph.superseded == %{"old" => "new", "mid" => "new"}
      assert graph.requires["child"] == ["new"]
      assert %{ready: ["child"]} = Graph.ready(graph, MapSet.new(["new"]), %{})
    end

    test "done issues are excluded from both ready and blocked" do
      graph = Graph.build([issue("a"), issue("b", ["a"])])
      result = Graph.ready(graph, MapSet.new(["a", "b"]), %{})
      assert result == %{ready: [], blocked: %{}, done: ["a", "b"]}
    end
  end
end
