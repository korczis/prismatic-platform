defmodule PrismaticIssueIntel.IssueTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Issue

  describe "current_schema_version/0" do
    test "returns the current schema version string" do
      assert Issue.current_schema_version() == "1.0.0"
    end

    test "version is non-empty" do
      assert byte_size(Issue.current_schema_version()) > 0
    end
  end

  describe "Issue struct" do
    test "can be constructed with enforced fields" do
      issue = %Issue{
        title: "test",
        severity: :p2,
        issue_type: :bug,
        description: %{summary: "x"}
      }

      assert issue.title == "test"
      assert issue.severity == :p2
      assert issue.status == :draft
    end
  end
end
