defmodule Prismatic.Autonomous.GitLabIntegrationTest do
  @moduledoc """
  Tests for the GitLab Integration GenServer.

  The GitLabIntegration provides GitLab API integration for:
  - Issue creation for healing/evolution events
  - Issue tracking and updates
  - Session tracking with GitLab issues
  """

  use ExUnit.Case, async: true

  alias Prismatic.Autonomous.GitLabIntegration

  @moduletag :gitlab_integration

  # Test configuration with disabled GitLab (no token)
  @test_config [
    enabled: true,
    project_id: "test/project",
    token: nil,
    base_url: "https://gitlab.com/api/v4",
    labels: ["test", "autonomous"]
  ]

  # Test configuration with mock token
  @mock_config [
    enabled: true,
    project_id: "test/project",
    token: "mock_token",
    base_url: "https://gitlab.com/api/v4",
    labels: ["test", "autonomous"]
  ]

  describe "start_link/1" do
    setup do
      stop_if_running()
      :ok
    end

    test "starts the integration with default configuration" do
      assert {:ok, pid} = GitLabIntegration.start_link(@test_config)
      assert Process.alive?(pid)
      GenServer.stop(GitLabIntegration, :normal, 5_000)
    end

    test "starts with custom configuration" do
      custom_config = Keyword.merge(@test_config, labels: ["custom", "labels"])

      assert {:ok, pid} = GitLabIntegration.start_link(custom_config)
      assert Process.alive?(pid)

      {:ok, status} = GitLabIntegration.get_status()
      assert status.enabled == true

      GenServer.stop(GitLabIntegration, :normal, 5_000)
    end
  end

  describe "get_status/0" do
    setup do
      stop_if_running()
      {:ok, _pid} = GitLabIntegration.start_link(@test_config)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "returns current status" do
      {:ok, status} = GitLabIntegration.get_status()

      assert is_boolean(status.available)
      assert is_boolean(status.enabled)
      assert status.project_id == "test/project"
      assert is_map(status.metrics)
    end

    test "tracks metrics" do
      {:ok, status} = GitLabIntegration.get_status()

      assert status.metrics.issues_created == 0
      assert status.metrics.issues_closed == 0
      assert status.metrics.issues_updated == 0
      assert status.metrics.api_calls == 0
      assert status.metrics.api_errors == 0
    end
  end

  describe "available?/0" do
    setup do
      stop_if_running()
      :ok
    end

    test "returns false when GitLab not configured" do
      {:ok, _pid} = GitLabIntegration.start_link(@test_config)
      # Without token, should not be available
      refute GitLabIntegration.available?()
      GenServer.stop(GitLabIntegration, :normal, 5_000)
    end

    test "returns false when not running" do
      stop_if_running()
      refute GitLabIntegration.available?()
    end
  end

  describe "create_healing_issue/1" do
    setup do
      stop_if_running()
      {:ok, _pid} = GitLabIntegration.start_link(@test_config)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "returns error when GitLab not available" do
      params = %{
        title: "Test healing issue",
        description: "Test description",
        severity: :medium,
        health_score: 75
      }

      # Without proper token, should fail gracefully
      assert {:error, _reason} = GitLabIntegration.create_healing_issue(params)
    end

    test "returns error when not running" do
      GenServer.stop(GitLabIntegration, :normal, 5_000)
      Process.sleep(100)

      params = %{
        title: "Test healing issue",
        description: "Test description",
        severity: :medium,
        health_score: 75
      }

      assert {:error, :gitlab_not_available} = GitLabIntegration.create_healing_issue(params)
    end
  end

  describe "create_evolution_issue/1" do
    setup do
      stop_if_running()
      {:ok, _pid} = GitLabIntegration.start_link(@test_config)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "returns error when GitLab not available" do
      params = %{
        title: "Test evolution issue",
        description: "Test description",
        severity: :low,
        health_score: 95
      }

      # Without proper token, should fail gracefully
      assert {:error, _reason} = GitLabIntegration.create_evolution_issue(params)
    end
  end

  describe "update_issue_progress/2" do
    setup do
      stop_if_running()
      {:ok, _pid} = GitLabIntegration.start_link(@test_config)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "returns error when GitLab not available" do
      progress = %{
        status: :in_progress,
        fixes_applied: 3,
        remaining: 2
      }

      assert {:error, _reason} = GitLabIntegration.update_issue_progress(123, progress)
    end
  end

  describe "close_issue/2" do
    setup do
      stop_if_running()
      {:ok, _pid} = GitLabIntegration.start_link(@test_config)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "returns error when GitLab not available" do
      resolution = %{
        resolution: :healed,
        duration_ms: 15_000,
        improvements: ["Fixed 5 warnings"]
      }

      assert {:error, _reason} = GitLabIntegration.close_issue(123, resolution)
    end
  end

  describe "get_autonomous_issues/1" do
    setup do
      stop_if_running()
      {:ok, _pid} = GitLabIntegration.start_link(@test_config)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "returns error when GitLab not available" do
      assert {:error, _reason} = GitLabIntegration.get_autonomous_issues()
    end

    test "accepts options" do
      assert {:error, _reason} =
               GitLabIntegration.get_autonomous_issues(limit: 10, state: "opened")
    end
  end

  describe "create_session_issue/1" do
    setup do
      stop_if_running()
      {:ok, _pid} = GitLabIntegration.start_link(@test_config)

      on_exit(fn ->
        stop_if_running()
      end)

      :ok
    end

    test "returns error when GitLab not available" do
      session_info = %{
        title: "Test Session",
        type: "development",
        authority: "standard",
        objectives: "Test objectives"
      }

      assert {:error, _reason} = GitLabIntegration.create_session_issue(session_info)
    end
  end

  describe "error handling" do
    test "returns error when integration not running" do
      stop_if_running()

      assert {:error, :gitlab_not_available} = GitLabIntegration.get_status()
      assert {:error, :gitlab_not_available} = GitLabIntegration.create_healing_issue(%{})
      assert {:error, :gitlab_not_available} = GitLabIntegration.create_evolution_issue(%{})
      assert {:error, :gitlab_not_available} = GitLabIntegration.update_issue_progress(1, %{})
      assert {:error, :gitlab_not_available} = GitLabIntegration.close_issue(1, %{})
      assert {:error, :gitlab_not_available} = GitLabIntegration.get_autonomous_issues()
      assert {:error, :gitlab_not_available} = GitLabIntegration.create_session_issue(%{})
    end
  end

  describe "configuration" do
    setup do
      stop_if_running()
      :ok
    end

    test "respects enabled flag" do
      disabled_config = Keyword.merge(@test_config, enabled: false)
      {:ok, _pid} = GitLabIntegration.start_link(disabled_config)

      {:ok, status} = GitLabIntegration.get_status()
      assert status.enabled == false

      GenServer.stop(GitLabIntegration, :normal, 5_000)
    end

    test "uses custom project_id" do
      custom_config = Keyword.merge(@test_config, project_id: "custom/project")
      {:ok, _pid} = GitLabIntegration.start_link(custom_config)

      {:ok, status} = GitLabIntegration.get_status()
      assert status.project_id == "custom/project"

      GenServer.stop(GitLabIntegration, :normal, 5_000)
    end
  end

  # Helper functions

  defp stop_if_running do
    case Process.whereis(GitLabIntegration) do
      nil ->
        :ok

      pid when is_pid(pid) ->
        try do
          GenServer.stop(GitLabIntegration, :normal, 5_000)
        catch
          :exit, _ -> :ok
        end

        Process.sleep(100)
    end
  end
end
