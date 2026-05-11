defmodule PrismaticIssueIntel.GitLabIntegration do
  @moduledoc """
  GitLab integration stub for Issue Intelligence artifacts (Phase 3.F).

  Honors GITL pillar by:
  - Building GitLab issue payload from Issue Intelligence artifact
  - Supporting dry-run mode for validation + testing
  - Respecting disabled state via environment variable
  - Preparing infrastructure for Phase 4 (full API integration)

  Usage:
    PrismaticIssueIntel.GitLabIntegration.create_issue(issue, opts)

  Environment:
    * `ISSUE_INTEL_GITLAB_DISABLED=true` — skip all GitLab operations
    * Phase 4 will add actual API calls (requires HTTPoison or Req client)
  """

  require Logger

  @type result :: {:ok, {atom(), String.t()}} | {:error, String.t()}

  def create_issue(%PrismaticIssueIntel.Issue{} = issue, opts \\ []) do
    if System.get_env("ISSUE_INTEL_GITLAB_DISABLED") == "true" do
      {:error, "GitLab integration disabled via ISSUE_INTEL_GITLAB_DISABLED=true"}
    else
      do_create_issue(issue, opts)
    end
  end

  defp do_create_issue(issue, opts) do
    dry_run? = Keyword.get(opts, :dry_run, false)
    body = build_gitlab_body(issue, opts)

    if dry_run? do
      Logger.info("[ISSUE_INTEL GitLab DRY-RUN] Would create: #{issue.title}")
      {:ok, {:dry_run, body}}
    else
      # Phase 4: implement actual GitLab API call
      Logger.info("[ISSUE_INTEL GitLab] Prepared payload for: #{issue.title}")
      {:ok, {:prepared, body}}
    end
  end

  defp build_gitlab_body(%PrismaticIssueIntel.Issue{} = issue, opts) do
    renderer = Keyword.get(opts, :renderer, PrismaticIssueIntel.Renderer.Default)
    markdown = renderer.to_markdown(issue, [])

    """
    # #{issue.title}

    **Schema Version**: #{issue.schema_version}
    **Severity**: #{format_severity(issue.severity)}
    **Type**: #{format_issue_type(issue.issue_type)}

    #{markdown}

    ---

    *Auto-created by PrismaticIssueIntel (GITL pillar — Phase 3.F)*
    """
  end

  defp format_severity(:p0), do: "P0 Critical"
  defp format_severity(:p1), do: "P1 High"
  defp format_severity(:p2), do: "P2 Medium"
  defp format_severity(:p3), do: "P3 Low"
  defp format_severity(_), do: "P2 Medium"

  defp format_issue_type(:bug), do: "🐛 Bug"
  defp format_issue_type(:feature), do: "✨ Feature"
  defp format_issue_type(:refactor), do: "♻️  Refactor"
  defp format_issue_type(:doctrine_drift), do: "⚠️  Doctrine Drift"
  defp format_issue_type(:incident), do: "🚨 Incident"
  defp format_issue_type(:infrastructure), do: "🏗️  Infrastructure"
  defp format_issue_type(_), do: "Other"
end
