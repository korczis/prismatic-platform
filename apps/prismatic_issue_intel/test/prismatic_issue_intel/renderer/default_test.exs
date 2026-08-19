defmodule PrismaticIssueIntel.Renderer.DefaultTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Fixtures.GoldIssue
  alias PrismaticIssueIntel.Renderer.Default

  describe "to_markdown/2" do
    test "renders gold-standard issue with all mandatory sections" do
      issue = GoldIssue.build()
      markdown = Default.to_markdown(issue, [])

      # Title (H1)
      assert String.contains?(
               markdown,
               "# Authorization middleware silently accepts malformed headers"
             )

      # The platform is English-only: no Czech summary section is emitted.
      refute String.contains?(markdown, "Shrnutí")

      # Mandatory sections
      assert String.contains?(markdown, "## Description")
      assert String.contains?(markdown, "### What")
      assert String.contains?(markdown, "### Why")
      assert String.contains?(markdown, "### Current Behavior")
      assert String.contains?(markdown, "## Affected Modules")
      assert String.contains?(markdown, "## Confidence Analysis")
      assert String.contains?(markdown, "### Confidence Levels")
      assert String.contains?(markdown, "### Unknowns")
      assert String.contains?(markdown, "## Blast Radius Assessment")
      assert String.contains?(markdown, "## Runtime State Matrix")
      assert String.contains?(markdown, "## Causal / Dependency Graph")
      assert String.contains?(markdown, "## Test Plan")
      assert String.contains?(markdown, "### Tests to Add")
      assert String.contains?(markdown, "### Regression Guarantee")
      assert String.contains?(markdown, "## Validation Commands")
      assert String.contains?(markdown, "## Recovery Playbook")
      assert String.contains?(markdown, "## Explicit Non-Goals")
      assert String.contains?(markdown, "## Autonomous Execution Constraints")
      assert String.contains?(markdown, "## Pattern Classification")
      assert String.contains?(markdown, "## Linked Artifacts")
    end

    test "renders Mermaid block in Causal / Dependency Graph" do
      issue = GoldIssue.build()
      markdown = Default.to_markdown(issue, [])

      assert String.contains?(markdown, "```mermaid")
      assert String.contains?(markdown, "graph LR")
      assert String.contains?(markdown, "REGRESSION")
    end

    test "emits no Czech summary for P3 issues" do
      issue = %{GoldIssue.build() | severity: :p3}
      markdown = Default.to_markdown(issue, [])

      refute String.contains?(markdown, "Shrnutí")
    end

    test "skips Recovery Playbook for P3 issues" do
      issue = %{GoldIssue.build() | severity: :p3}
      markdown = Default.to_markdown(issue, [])

      refute String.contains?(markdown, "## Recovery Playbook")
    end

    test "skips Runtime State Matrix for P3 issues" do
      issue = %{GoldIssue.build() | severity: :p3}
      markdown = Default.to_markdown(issue, [])

      refute String.contains?(markdown, "## Runtime State Matrix")
    end

    test "renders Coordination Metadata when present" do
      issue = GoldIssue.build()
      markdown = Default.to_markdown(issue, [])

      assert String.contains?(markdown, "## Coordination Metadata")
      assert String.contains?(markdown, "wt_risk_score")
    end

    test "skips Coordination when absent" do
      issue = %{GoldIssue.build() | coordination: nil}
      markdown = Default.to_markdown(issue, [])

      refute String.contains?(markdown, "## Coordination Metadata")
    end

    test "renders Linked Artifacts grouped by type" do
      issue = GoldIssue.build()
      markdown = Default.to_markdown(issue, [])

      assert String.contains?(markdown, "### ADRs")
      assert String.contains?(markdown, "### Related Issues")
      assert String.contains?(markdown, "### Tests")
      assert String.contains?(markdown, "### Telemetry Events")
    end

    test "embeds machine-payload marker as HTML comment" do
      issue = GoldIssue.build()
      markdown = Default.to_markdown(issue, [])

      assert String.contains?(markdown, "<!--")
      assert String.contains?(markdown, "machine_payload")
      assert String.contains?(markdown, "-->")
    end
  end

  describe "to_json/2" do
    test "produces Jason-encodable map for gold-standard issue" do
      issue = GoldIssue.build()
      json = Default.to_json(issue, [])

      assert is_map(json)
      assert json["schema_version"] == "1.0.0"
      assert json["severity"] == "p1"
      assert json["issue_type"] == "bug"
      assert is_list(json["affected_modules"])
      assert is_map(json["confidence"])
      assert is_map(json["blast_radius"])
    end

    test "Jason can encode the JSON output without error" do
      issue = GoldIssue.build()
      json = Default.to_json(issue, [])

      assert {:ok, encoded} = Jason.encode(json)
      assert is_binary(encoded)
      assert String.starts_with?(encoded, "{")
    end
  end

  describe "to_kg_node/2" do
    test "returns node + edges skeleton" do
      issue = GoldIssue.build()
      result = Default.to_kg_node(issue, [])

      assert %{node: node, edges: edges} = result
      assert node["type"] == "Issue"
      assert node["severity"] == "p1"
      assert is_list(edges)
      assert length(edges) == length(issue.linked_artifacts)
    end

    test "edge type matches relation atom" do
      issue = GoldIssue.build()
      %{edges: edges} = Default.to_kg_node(issue, [])

      assert Enum.any?(edges, &(&1["type"] == "references"))
      assert Enum.any?(edges, &(&1["type"] == "duplicates"))
    end
  end
end
