defmodule Prismatic.Milestones.ValidationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Milestones.{Finding, Graph, IssueSpec, Spec, Validation}

  doctest Validation

  defp validation do
    spec = %Spec{key: "k", title: "T", issues: [%IssueSpec{key: "a"}, %IssueSpec{key: "b"}]}

    %Validation{
      spec: spec,
      findings: [
        Finding.new(:missing_intent, "intent", "missing"),
        Finding.new(:unresolved_decision, "decisions.D-1", "proposed"),
        Finding.new(:issue_missing_objective, "issues.a.objective", "missing"),
        Finding.new(:missing_scope_label, "issues.a.scope_label", "missing")
      ],
      graph:
        Graph.build([
          %{key: "a", requires: [], supersedes: []},
          %{key: "b", requires: ["a"], supersedes: []}
        ]),
      ready: ["a"],
      blocked: %{"b" => [{:requires_open, "a"}]},
      done: []
    }
  end

  test "valid?/1 is false while errors exist" do
    refute Validation.valid?(validation())

    assert Validation.valid?(%{
             validation()
             | findings: [Finding.new(:missing_scope, "scope", "x")]
           })
  end

  test "findings_for/2 selects an issue's findings by path prefix without matching sibling keys" do
    v = %{
      validation()
      | findings:
          validation().findings ++ [Finding.new(:issue_missing_title, "issues.ab.title", "x")]
    }

    assert Enum.map(Validation.findings_for(v, "a"), & &1.code) == [
             :issue_missing_objective,
             :missing_scope_label
           ]
  end

  test "summary/1 and to_map/1 expose counts, graph and readiness" do
    map = Validation.to_map(validation())

    assert map.summary == %{
             errors: 2,
             warnings: 2,
             infos: 0,
             issues: 2,
             ready: 1,
             blocked: 1,
             done: 0
           }

    assert map.graph.order == ["a", "b"]
    assert map.graph.edges == [%{from: "b", requires: "a"}]
    assert map.blocked == %{"b" => ["{:requires_open, \"a\"}"]}
    assert map.valid == false
    assert {:ok, _} = Jason.encode(map)
  end
end
