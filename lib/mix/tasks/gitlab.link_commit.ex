defmodule Mix.Tasks.Gitlab.LinkCommit do
  @shortdoc "Link a commit to referenced GitLab issues (called by post-commit hook)"

  @moduledoc """
  Analyze a commit message, extract issue references, and post
  notes to referenced GitLab issues. Also records the commit in
  the active TimeTracker session.

  Supports automatic issue closing when commit message contains
  `Closes #NNN`, `Fixes #NNN`, or `Resolves #NNN`.

  Typically called automatically by the post-commit git hook.

  ## Usage

      mix gitlab.link_commit <commit_hash>

  ## What it does

  1. Reads the commit message for the given hash
  2. Extracts issue references (#123, fixes #123, etc.)
  3. Posts a note to each referenced issue with commit details
  4. Auto-closes issues referenced with Closes/Fixes/Resolves
  5. Records the commit in the active TimeTracker session
  """

  use Mix.Task

  require Logger

  alias Prismatic.GitLab.{CommitAnalyzer, TimeTracker}
  alias Prismatic.Issues.Adapters.GitLab, as: GitLabAdapter

  # Patterns that indicate an issue should be auto-closed
  @close_patterns ~r/(?:closes|fixes|resolves)\s+#(\d+)/i

  @impl Mix.Task
  def run([commit_hash | _]) do
    Mix.Task.run("app.start")

    message = get_commit_message(commit_hash) |> GitLabAdapter.strip_ansi()
    analysis = CommitAnalyzer.analyze(message)
    diff_lines = CommitAnalyzer.diff_line_count(commit_hash)
    short_hash = String.slice(commit_hash, 0, 12)

    # Record in TimeTracker
    TimeTracker.record_commit(%{
      hash: short_hash,
      type: analysis.type,
      diff_lines: diff_lines
    })

    # Link to referenced issues
    if analysis.issue_refs != [] do
      config = gitlab_config()
      close_iids = extract_close_iids(message)

      Enum.each(analysis.issue_refs, fn ref ->
        post_commit_note(ref.iid, short_hash, message, analysis, diff_lines, config)

        # Auto-close if commit message says Closes/Fixes/Resolves
        if ref.iid in close_iids do
          close_issue(ref.iid, short_hash, config)
        end
      end)
    end
  end

  def run(_) do
    Mix.shell().error("Usage: mix gitlab.link_commit <commit_hash>")
  end

  defp post_commit_note(issue_iid, short_hash, message, analysis, diff_lines, config) do
    subject = message |> String.split("\n") |> hd()
    estimated = CommitAnalyzer.estimate_commit_minutes(analysis.type, diff_lines)

    note =
      "**Commit** `#{short_hash}` (#{analysis.type}): #{subject}\n" <>
        "Lines changed: #{diff_lines} | Estimated: #{CommitAnalyzer.format_duration(estimated)}"

    project_id = URI.encode_www_form(config.project_id)
    url = "#{config.base_url}/projects/#{project_id}/issues/#{issue_iid}/notes"
    headers = [{"Content-Type", "application/json"}, {"PRIVATE-TOKEN", config.token}]

    case Req.post(url, headers: headers, json: %{body: note}) do
      {:ok, %{status: 201}} ->
        Logger.info("[LinkCommit] Posted note to issue ##{issue_iid}")

      {:ok, %{status: status}} ->
        Logger.warning("[LinkCommit] Failed to post note to ##{issue_iid}: HTTP #{status}")

      {:error, reason} ->
        Logger.error("[LinkCommit] Error posting note to ##{issue_iid}: #{inspect(reason)}")
    end
  end

  defp close_issue(issue_iid, short_hash, config) do
    project_id = URI.encode_www_form(config.project_id)
    url = "#{config.base_url}/projects/#{project_id}/issues/#{issue_iid}"
    headers = [{"Content-Type", "application/json"}, {"PRIVATE-TOKEN", config.token}]

    case Req.put(url, headers: headers, json: %{state_event: "close"}) do
      {:ok, %{status: 200}} ->
        Logger.info("[LinkCommit] Auto-closed issue ##{issue_iid} via commit #{short_hash}")

      {:ok, %{status: status}} ->
        Logger.warning("[LinkCommit] Failed to close ##{issue_iid}: HTTP #{status}")

      {:error, reason} ->
        Logger.error("[LinkCommit] Error closing ##{issue_iid}: #{inspect(reason)}")
    end
  end

  defp extract_close_iids(message) do
    @close_patterns
    |> Regex.scan(message)
    |> Enum.map(fn [_, iid] -> iid end)
    |> Enum.uniq()
  end

  defp get_commit_message(hash) do
    case System.cmd("git", ["log", "-1", "--pretty=%B", hash], stderr_to_stdout: true) do
      {message, 0} -> String.trim(message)
      _ -> ""
    end
  end

  defp gitlab_config do
    %{
      token: System.get_env("GITLAB_TOKEN"),
      project_id: System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform",
      base_url: System.get_env("GITLAB_BASE_URL") || "https://gitlab.com/api/v4"
    }
  end
end
