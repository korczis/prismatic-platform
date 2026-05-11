defmodule PrismaticIssueIntel.Hooks.GitLabAutoCreate do
  @moduledoc """
  Auto-create GitLab issue hook — fired after issue_intel.create completes successfully.

  Honors GITL pillar:
  - Auto-creates GitLab issue from Issue Intelligence artifact
  - Links back to source metadata (worktree, branch, timestamp)
  - Respects ISSUE_INTEL_GITLAB_DISABLED environment flag
  - Logs all outcomes for audit trail
  """

  require Logger

  def on_issue_created(%PrismaticIssueIntel.Issue{} = issue, context \\ %{}) do
    Logger.info("[ISSUE_INTEL Hook] GitLab auto-create triggered: #{issue.title}")

    case PrismaticIssueIntel.GitLabIntegration.create_issue(issue, context) do
      {:ok, {:prepared, body}} ->
        Logger.info("[ISSUE_INTEL Hook] Prepared GitLab issue body (#{byte_size(body)} bytes)")
        :ok

      {:ok, {:dry_run, _}} ->
        Logger.info("[ISSUE_INTEL Hook] Dry-run mode: skipped GitLab creation")
        :ok

      {:error, reason} ->
        Logger.warning("[ISSUE_INTEL Hook] GitLab creation failed: #{reason}")
        {:error, reason}
    end
  end
end
