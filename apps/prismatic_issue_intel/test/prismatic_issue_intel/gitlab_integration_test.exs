defmodule PrismaticIssueIntel.GitLabIntegrationTest do
  use ExUnit.Case

  alias PrismaticIssueIntel.{GitLabIntegration, Issue}

  describe "create_issue/2" do
    test "respects ISSUE_INTEL_GITLAB_DISABLED flag" do
      System.put_env("ISSUE_INTEL_GITLAB_DISABLED", "true")
      on_exit(fn -> System.delete_env("ISSUE_INTEL_GITLAB_DISABLED") end)

      issue = %Issue{
        title: "Test issue",
        severity: :p2,
        issue_type: :bug,
        description: %{what: "test", why: "test", current_behavior: "test"}
      }

      assert {:error, msg} = GitLabIntegration.create_issue(issue)
      assert String.contains?(msg, "disabled")
    end

    test "supports dry-run mode" do
      issue = %Issue{
        title: "Test issue",
        severity: :p2,
        issue_type: :bug,
        description: %{what: "test", why: "test", current_behavior: "test"}
      }

      assert {:ok, {:dry_run, body}} = GitLabIntegration.create_issue(issue, dry_run: true)
      assert String.contains?(body, "Test issue")
      assert String.contains?(body, "GITL pillar")
      assert String.contains?(body, "P2 Medium")
    end

    test "supports prepared mode (no API yet)" do
      issue = %Issue{
        title: "Feature request",
        severity: :p1,
        issue_type: :feature,
        description: %{what: "add X", why: "because Y", current_behavior: "N/A"}
      }

      assert {:ok, {:prepared, body}} = GitLabIntegration.create_issue(issue)
      assert String.contains?(body, "Feature request")
      assert String.contains?(body, "✨ Feature")
      assert String.contains?(body, "P1 High")
    end
  end
end
