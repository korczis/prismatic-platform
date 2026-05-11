defmodule PrismaticIssueIntel.Hooks.GitLabAutoCreateTest do
  use ExUnit.Case, async: false

  alias PrismaticIssueIntel.Hooks.GitLabAutoCreate
  alias PrismaticIssueIntel.Issue

  setup do
    previous = System.get_env("ISSUE_INTEL_GITLAB_DISABLED")
    System.put_env("ISSUE_INTEL_GITLAB_DISABLED", "true")

    on_exit(fn ->
      if previous,
        do: System.put_env("ISSUE_INTEL_GITLAB_DISABLED", previous),
        else: System.delete_env("ISSUE_INTEL_GITLAB_DISABLED")
    end)

    :ok
  end

  describe "on_issue_created/2" do
    test "returns an error tuple when GitLab integration is disabled via env" do
      issue = %Issue{
        title: "auto-create disabled",
        severity: :p2,
        issue_type: :bug,
        description: %{summary: "x"}
      }

      assert {:error, _reason} = GitLabAutoCreate.on_issue_created(issue, [])
    end

    test "accepts default context (empty keyword list)" do
      issue = %Issue{
        title: "auto-create default",
        severity: :p3,
        issue_type: :refactor,
        description: %{summary: "x"}
      }

      result = GitLabAutoCreate.on_issue_created(issue)
      assert result == :ok or match?({:error, _}, result)
    end
  end
end
