defmodule Mix.Tasks.Gitlab.LinkCommit do
  @shortdoc "Link a commit to referenced GitLab issues (called by post-commit hook)"

  @moduledoc """
  Analyze a commit message, extract issue references, and post
  notes to referenced GitLab issues. Also records the commit in
  the active TimeTracker session.

  Typically called automatically by the post-commit git hook.

  ## Usage

      mix gitlab.link_commit <commit_hash>

  ## What it does

  1. Reads the commit message for the given hash
  2. Extracts issue references (#123, fixes #123, etc.)
  3. Posts a note to each referenced issue with commit details
  4. Records the commit in the active TimeTracker session
  """

  use Mix.Task

  alias Prismatic.GitLab.{CommitAnalyzer, TimeTracker}

  @impl Mix.Task
  def run([commit_hash | _]) do
    Mix.Task.run("app.start")

    message = get_commit_message(commit_hash)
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

      Enum.each(analysis.issue_refs, fn ref ->
        post_commit_note(ref.iid, short_hash, message, analysis, diff_lines, config)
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

    Req.post(url, headers: headers, json: %{body: note})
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
