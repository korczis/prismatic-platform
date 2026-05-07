defmodule PrismaticClaude.SessionHooks.GitLabTimeTrackingHook do
  @moduledoc """
  Session lifecycle hooks for automatic GitLab time tracking.

  Provides three hooks that integrate with `PrismaticClaude.SessionLifecycle`:

  1. **session_start** - Starts a TimeTracker session, optionally linked to a GitLab issue
  2. **post_command** - Checks for new commits and records them in the active session
  3. **session_end** - Logs accumulated time to GitLab and adds a summary comment

  ## Registration

  These hooks are registered in `PrismaticClaude.SessionHooks.default_hooks/0`
  with the following priorities:

  - session_start: 30 (after autoheal/autoevolve at 10/20)
  - post_command: 30 (after quality gates at 10)
  - session_end: 15 (before autoheal/autoevolve to ensure time is logged)
  """

  require Logger

  alias Prismatic.GitLab.{CommitAnalyzer, TimeTracker}

  @doc """
  Start time tracking when a session begins.

  Checks for an active GitLab issue from session context and links
  the TimeTracker session to it.
  """
  @spec session_start(map()) :: :ok | {:error, term()}
  def session_start(context) do
    issue_iid = extract_issue_iid(context)

    opts = if issue_iid, do: [issue_iid: issue_iid], else: []

    case TimeTracker.start_session(opts) do
      {:ok, session} ->
        Logger.info(
          "[GitLabTimeTrackingHook] Session started: #{session.id}" <>
            if(issue_iid, do: " linked to ##{issue_iid}", else: "")
        )

        :ok

      {:error, :session_active} ->
        Logger.debug("[GitLabTimeTrackingHook] Session already active, skipping")
        :ok
    end
  rescue
    error ->
      Logger.warning("[GitLabTimeTrackingHook] session_start failed: #{inspect(error)}")
      :ok
  end

  @doc """
  Check for new commits after each command and record them.

  Reads the latest commit hash and compares with the last recorded
  commit in the active session.
  """
  @spec post_command(map()) :: :ok
  def post_command(_context) do
    case TimeTracker.status() do
      {:ok, status} ->
        latest_hash = get_latest_commit_hash()
        recorded_hashes = Enum.map(status.commits, & &1.hash)

        if latest_hash && latest_hash not in recorded_hashes do
          analysis = CommitAnalyzer.analyze(get_commit_message(latest_hash))
          diff_lines = CommitAnalyzer.diff_line_count(latest_hash)

          TimeTracker.record_commit(%{
            hash: String.slice(latest_hash, 0, 12),
            type: analysis.type,
            diff_lines: diff_lines
          })

          Logger.debug(
            "[GitLabTimeTrackingHook] Recorded commit #{String.slice(latest_hash, 0, 8)}"
          )
        end

        :ok

      {:error, :no_active_session} ->
        :ok
    end
  rescue
    _error -> :ok
  end

  @doc """
  Log accumulated time to GitLab when the session ends.

  Stops the TimeTracker session, logs `/spend` to the linked issue,
  and adds a summary comment.
  """
  @spec session_end(map()) :: :ok
  def session_end(_context) do
    case TimeTracker.status() do
      {:ok, status} ->
        case TimeTracker.stop_session() do
          {:ok, summary} ->
            if status.issue_iid do
              log_and_comment(status.issue_iid, summary)
            else
              Logger.info(
                "[GitLabTimeTrackingHook] Session ended (#{summary.estimated_formatted}), no issue linked"
              )
            end

          {:error, reason} ->
            Logger.warning("[GitLabTimeTrackingHook] Failed to stop session: #{inspect(reason)}")
        end

      {:error, :no_active_session} ->
        :ok
    end

    :ok
  rescue
    error ->
      Logger.warning("[GitLabTimeTrackingHook] session_end failed: #{inspect(error)}")
      :ok
  end

  # --- Private ---

  defp extract_issue_iid(context) when is_map(context) do
    context
    |> Map.get(:issue_iid)
    |> case do
      nil -> Map.get(context, "issue_iid")
      iid -> iid
    end
  end

  defp extract_issue_iid(_), do: nil

  defp get_latest_commit_hash do
    case System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true) do
      {hash, 0} -> String.trim(hash)
      _ -> nil
    end
  end

  defp get_commit_message(hash) do
    case System.cmd("git", ["log", "-1", "--pretty=%B", hash], stderr_to_stdout: true) do
      {message, 0} -> String.trim(message)
      _ -> ""
    end
  end

  defp log_and_comment(issue_iid, summary) do
    case TimeTracker.log_spend(issue_iid) do
      {:ok, minutes} ->
        post_summary_comment(issue_iid, summary, minutes)

        Logger.info(
          "[GitLabTimeTrackingHook] Logged #{CommitAnalyzer.format_duration(minutes)} on ##{issue_iid}"
        )

      {:error, reason} ->
        Logger.warning(
          "[GitLabTimeTrackingHook] Failed to log spend on ##{issue_iid}: #{inspect(reason)}"
        )
    end
  end

  defp post_summary_comment(issue_iid, summary, minutes) do
    comment = build_summary_comment(summary, minutes)

    config = gitlab_config()
    project_id = URI.encode_www_form(config.project_id)

    url =
      "#{config.base_url}/projects/#{project_id}/issues/#{issue_iid}/notes"

    headers = [{"Content-Type", "application/json"}, {"PRIVATE-TOKEN", config.token}]

    case Req.post(url, headers: headers, json: %{body: comment}) do
      {:ok, %{status: status}} when status in [200, 201] ->
        :ok

      _ ->
        Logger.warning("[GitLabTimeTrackingHook] Failed to post summary comment")
    end
  end

  defp build_summary_comment(summary, minutes) do
    """
    **Session Time Log** (automated)

    | Metric | Value |
    |--------|-------|
    | Session | `#{summary.session_id}` |
    | Duration | #{summary.elapsed_formatted} |
    | Commits | #{summary.commit_count} |
    | Time Logged | #{CommitAnalyzer.format_duration(minutes)} |
    | Started | #{summary.started_at} |
    | Ended | #{summary.ended_at} |
    """
    |> String.trim()
  end

  defp gitlab_config do
    %{
      token: System.get_env("GITLAB_TOKEN"),
      project_id: System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform",
      base_url: System.get_env("GITLAB_BASE_URL") || "https://gitlab.com/api/v4"
    }
  end
end
