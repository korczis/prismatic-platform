defmodule PrismaticIssueIntelTest do
  use ExUnit.Case, async: false

  alias PrismaticIssueIntel
  alias PrismaticIssueIntel.Issue

  setup do
    path =
      Path.join(
        System.tmp_dir!(),
        "issue_intel_create_test_#{:erlang.unique_integer([:positive])}.json"
      )

    on_exit(fn -> File.rm_rf!(path) end)
    {:ok, graph_path: path}
  end

  describe "schema_version/0" do
    test "returns 1.0.0" do
      assert PrismaticIssueIntel.schema_version() == "1.0.0"
    end
  end

  describe "create/2" do
    test "rejects input missing required fields", %{graph_path: path} do
      assert {:error, reasons} =
               PrismaticIssueIntel.create(%{title: "incomplete"}, graph_path: path)

      assert {:missing_required_field, :severity} in reasons
      assert {:missing_required_field, :issue_type} in reasons
      assert {:missing_required_field, :description} in reasons
    end

    test "builds Issue from minimal valid input + persists + renders", %{graph_path: path} do
      input = %{
        title: "Test minimal issue",
        severity: :p2,
        issue_type: :bug,
        description: %{
          what: "Test what",
          why: "Test why",
          current_behavior: "Test current"
        }
      }

      assert {:ok, %Issue{} = issue, markdown} =
               PrismaticIssueIntel.create(input, graph_path: path, enrich?: false)

      assert issue.title == "Test minimal issue"
      assert issue.severity == :p2
      assert is_binary(issue.kg_node_id)
      assert is_binary(markdown)
      assert String.contains?(markdown, "# Test minimal issue")
    end

    test "skips persistence when persist?: false", %{graph_path: path} do
      input = %{
        title: "Dry run test",
        severity: :p3,
        issue_type: :feature,
        description: %{what: "x", why: "y", current_behavior: "z"}
      }

      assert {:ok, issue, _md} =
               PrismaticIssueIntel.create(input,
                 graph_path: path,
                 persist?: false,
                 enrich?: false
               )

      assert is_nil(issue.kg_node_id)
      refute File.exists?(path)
    end

    test "auto-sets created_at + updated_at", %{graph_path: path} do
      input = %{
        title: "Timestamp test",
        severity: :p2,
        issue_type: :bug,
        description: %{what: "x", why: "y", current_behavior: "z"}
      }

      assert {:ok, issue, _md} =
               PrismaticIssueIntel.create(input,
                 graph_path: path,
                 persist?: false,
                 enrich?: false
               )

      assert %DateTime{} = issue.created_at
      assert %DateTime{} = issue.updated_at
    end

    test "accepts pre-built Issue struct (passes through ensure_timestamps)", %{graph_path: path} do
      issue = %Issue{
        title: "Pre-built",
        severity: :p2,
        issue_type: :feature,
        description: %{what: "a", why: "b", current_behavior: "c"}
      }

      assert {:ok, %Issue{} = result, _md} =
               PrismaticIssueIntel.create(issue,
                 graph_path: path,
                 persist?: false,
                 enrich?: false
               )

      assert result.title == "Pre-built"
      assert %DateTime{} = result.updated_at
    end
  end

  describe "create_with_metadata/2" do
    test "returns 4-tuple with score + verdict metadata", %{graph_path: path} do
      input = %{
        title: "Metadata test",
        severity: :p2,
        issue_type: :bug,
        description: %{what: "x", why: "y", current_behavior: "z"}
      }

      assert {:ok, %Issue{}, markdown, metadata} =
               PrismaticIssueIntel.create_with_metadata(input,
                 graph_path: path,
                 persist?: false,
                 enrich?: false
               )

      assert is_binary(markdown)
      assert is_map(metadata)
      assert Map.has_key?(metadata, :score)
      assert Map.has_key?(metadata, :verdict)
      assert Map.has_key?(metadata, :refinements)
    end

    test "propagates {:error, reasons} on validation failure" do
      assert {:error, reasons} = PrismaticIssueIntel.create_with_metadata(%{title: "incomplete"})

      assert {:missing_required_field, :severity} in reasons
    end
  end
end
