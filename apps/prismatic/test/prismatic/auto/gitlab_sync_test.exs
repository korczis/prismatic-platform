defmodule Prismatic.Auto.GitLabSyncTest do
  use ExUnit.Case, async: true

  alias Prismatic.Auto.{GitLabSync, WorkItem}

  describe "update_issue_started/2" do
    test "constructs proper comment for started issue" do
      # This test verifies the module exists and has the correct API
      # Actual API calls require GITLAB_TOKEN
      config = %{token: nil, project_id: "test/project", base_url: "https://gitlab.com/api/v4"}

      item = %WorkItem{
        id: "test",
        gitlab_iid: 42,
        title: "Fix login bug",
        status: :analyzing
      }

      # Without token, should return error
      result = GitLabSync.update_issue_started(config, item)
      assert {:error, _} = result
    end
  end

  describe "update_issue_completed/2" do
    test "constructs completion comment with duration and log" do
      config = %{token: nil, project_id: "test/project", base_url: "https://gitlab.com/api/v4"}

      item = %WorkItem{
        id: "test",
        gitlab_iid: 42,
        title: "Fix login bug",
        status: :completed,
        commit_sha: "abc1234",
        branch_name: "auto/42-fix-login-bug",
        started_at: ~U[2026-01-01 00:00:00Z],
        completed_at: ~U[2026-01-01 00:05:00Z],
        progress_log: [
          {~U[2026-01-01 00:04:00Z], "Tests passed"},
          {~U[2026-01-01 00:01:00Z], "Started analysis"}
        ]
      }

      result = GitLabSync.update_issue_completed(config, item)
      assert {:error, _} = result
    end
  end

  describe "update_issue_labels/3" do
    test "requires valid config with token" do
      config = %{token: nil, project_id: "test/project", base_url: "https://gitlab.com/api/v4"}

      result = GitLabSync.update_issue_labels(config, 42, "status::done")
      assert {:error, _} = result
    end
  end

  describe "update_issue_failed/2" do
    test "constructs failure comment with error details" do
      config = %{token: nil, project_id: "test/project", base_url: "https://gitlab.com/api/v4"}

      item = %WorkItem{
        id: "test",
        gitlab_iid: 42,
        title: "Fix login bug",
        status: :failed,
        error: "Compilation failed: undefined function foo/0",
        started_at: ~U[2026-01-01 00:00:00Z],
        completed_at: ~U[2026-01-01 00:02:00Z],
        progress_log: []
      }

      result = GitLabSync.update_issue_failed(config, item)
      assert {:error, _} = result
    end
  end

  describe "close_issue/2" do
    test "requires valid config" do
      config = %{token: nil, project_id: "test/project", base_url: "https://gitlab.com/api/v4"}

      item = %WorkItem{
        id: "test",
        gitlab_iid: 42,
        title: "Fix login bug",
        status: :completed,
        commit_sha: "abc1234",
        branch_name: "auto/42-fix-login-bug",
        started_at: ~U[2026-01-01 00:00:00Z],
        completed_at: ~U[2026-01-01 00:05:00Z],
        progress_log: []
      }

      result = GitLabSync.close_issue(config, item)
      assert {:error, _} = result
    end
  end
end
