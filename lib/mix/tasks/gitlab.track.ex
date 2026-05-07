defmodule Mix.Tasks.Gitlab.Track do
  @shortdoc "Session-based time tracking for GitLab issues"

  @moduledoc """
  Start, stop, and manage time tracking sessions linked to GitLab issues.

  ## Commands

      mix gitlab.track start [--issue <iid>]   # Start tracking session
      mix gitlab.track stop                      # Stop and display summary
      mix gitlab.track status                    # Show elapsed time + commits
      mix gitlab.track log                       # Log accumulated time without stopping

  ## Configuration

      export GITLAB_TOKEN="glpat-xxx"
      export GITLAB_PROJECT_ID="korczis/prismatic-platform"

  ## Examples

      # Start tracking linked to issue #123
      mix gitlab.track start --issue 123

      # Check how long you've been working
      mix gitlab.track status

      # Stop and see summary
      mix gitlab.track stop

      # Log time to GitLab without stopping the session
      mix gitlab.track log
  """

  use Mix.Task

  alias Prismatic.GitLab.{CommitAnalyzer, TimeTracker}

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    case args do
      ["start" | rest] -> start_session(rest)
      ["stop" | _] -> stop_session()
      ["status" | _] -> show_status()
      ["log" | _] -> log_time()
      [] -> show_status_or_help()
      _ -> show_help()
    end
  end

  defp start_session(args) do
    opts = parse_start_opts(args)

    case TimeTracker.start_session(opts) do
      {:ok, session} ->
        issue_str =
          if session.issue_iid,
            do: " linked to issue ##{session.issue_iid}",
            else: ""

        Mix.shell().info("Session started#{issue_str}")
        Mix.shell().info("Session ID: #{session.id}")

      {:error, :session_active} ->
        Mix.shell().error("A session is already active. Use 'mix gitlab.track stop' first.")
    end
  end

  defp stop_session do
    case TimeTracker.stop_session() do
      {:ok, summary} ->
        Mix.shell().info("""

        Session Summary
        ━━━━━━━━━━━━━━━━━━━━━━━━━━━━
        Session:   #{summary.session_id}
        Issue:     #{summary.issue_iid || "none"}
        Started:   #{summary.started_at}
        Ended:     #{summary.ended_at}
        Elapsed:   #{summary.elapsed_formatted}
        Commits:   #{summary.commit_count}
        Estimated: #{summary.estimated_formatted}

        Use 'mix gitlab.spend --session' to log this time to GitLab.
        """)

      {:error, :no_active_session} ->
        Mix.shell().error("No active session to stop.")
    end
  end

  defp show_status do
    case TimeTracker.status() do
      {:ok, status} ->
        commits_str =
          status.commits
          |> Enum.map(fn c -> "  #{c.hash} (#{c.type})" end)
          |> Enum.join("\n")

        Mix.shell().info("""

        Active Session
        ━━━━━━━━━━━━━━━━━━━━━━━━━━━━
        Session:  #{status.session_id}
        Issue:    #{status.issue_iid || "none"}
        Started:  #{status.started_at}
        Elapsed:  #{status.elapsed_formatted}
        Commits:  #{status.commit_count}
        #{if status.commit_count > 0, do: "\n#{commits_str}", else: ""}
        """)

      {:error, :no_active_session} ->
        Mix.shell().info("No active session. Use 'mix gitlab.track start' to begin.")
    end
  end

  defp log_time do
    case TimeTracker.log_spend() do
      {:ok, minutes} ->
        Mix.shell().info("Logged #{CommitAnalyzer.format_duration(minutes)} to GitLab")

      {:error, :no_session_to_log} ->
        Mix.shell().error("No session to log")

      {:error, :no_issue_linked} ->
        Mix.shell().error("No issue linked. Use 'mix gitlab.spend <iid> <duration>' instead.")

      {:error, reason} ->
        Mix.shell().error("Error: #{inspect(reason)}")
    end
  end

  defp show_status_or_help do
    case TimeTracker.status() do
      {:ok, _} -> show_status()
      {:error, _} -> show_help()
    end
  end

  defp show_help do
    Mix.shell().info("""
    Usage:
      mix gitlab.track start [--issue <iid>]   Start tracking
      mix gitlab.track stop                      Stop and summarize
      mix gitlab.track status                    Show active session
      mix gitlab.track log                       Log time to GitLab
    """)
  end

  defp parse_start_opts(args) do
    parse_start_opts(args, [])
  end

  defp parse_start_opts(["--issue", iid_str | rest], acc) do
    case Integer.parse(iid_str) do
      {iid, ""} -> parse_start_opts(rest, [{:issue_iid, iid} | acc])
      _ -> parse_start_opts(rest, acc)
    end
  end

  defp parse_start_opts([_ | rest], acc), do: parse_start_opts(rest, acc)
  defp parse_start_opts([], acc), do: acc
end
