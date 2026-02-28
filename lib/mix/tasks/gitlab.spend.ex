defmodule Mix.Tasks.Gitlab.Spend do
  @shortdoc "Log time spent on GitLab issues"

  @moduledoc """
  Log time spent on GitLab issues using the native time tracking API.

  ## Commands

      mix gitlab.spend <issue_iid> <duration>   # Log time on issue
      mix gitlab.spend --session                  # Log current session's accumulated time
      mix gitlab.spend --show <issue_iid>         # Show time stats for issue

  ## Duration Format

  GitLab human-readable duration: `1h`, `30m`, `2h30m`, `1h15m`

  ## Configuration

      export GITLAB_TOKEN="glpat-xxx"
      export GITLAB_PROJECT_ID="korczis/prismatic-platform"

  ## Examples

      # Log 2 hours on issue #123
      mix gitlab.spend 123 2h

      # Log 45 minutes on issue #456
      mix gitlab.spend 456 45m

      # Log current session time to linked issue
      mix gitlab.spend --session

      # Show time tracking stats for issue #123
      mix gitlab.spend --show 123
  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    case parse_args(args) do
      {:log, issue_iid, duration} ->
        log_spend(issue_iid, duration)

      {:session, _} ->
        log_session_spend()

      {:show, issue_iid} ->
        show_time_stats(issue_iid)

      {:error, message} ->
        Mix.shell().error(message)
        Mix.shell().info("\nUsage: mix gitlab.spend <issue_iid> <duration>")
        Mix.shell().info("       mix gitlab.spend --session")
        Mix.shell().info("       mix gitlab.spend --show <issue_iid>")
    end
  end

  defp parse_args(["--session" | _]), do: {:session, nil}
  defp parse_args(["--show", iid | _]), do: {:show, parse_iid(iid)}
  defp parse_args(["--show"]), do: {:error, "--show requires an issue IID"}

  defp parse_args([iid_str, duration | _]) do
    case parse_iid(iid_str) do
      nil -> {:error, "Invalid issue IID: #{iid_str}"}
      iid -> {:log, iid, duration}
    end
  end

  defp parse_args([]), do: {:error, "No arguments provided"}
  defp parse_args(_), do: {:error, "Invalid arguments"}

  defp parse_iid(str) do
    case Integer.parse(str) do
      {iid, ""} when iid > 0 -> iid
      _ -> nil
    end
  end

  defp log_spend(issue_iid, duration) do
    config = gitlab_config()
    project_id = URI.encode_www_form(config.project_id)

    url =
      "#{config.base_url}/projects/#{project_id}/issues/#{issue_iid}/add_spent_time"

    headers = [{"Content-Type", "application/json"}, {"PRIVATE-TOKEN", config.token}]

    Mix.shell().info("Logging #{duration} on issue ##{issue_iid}...")

    case Req.post(url, headers: headers, json: %{duration: duration}) do
      {:ok, %{status: status}} when status in [200, 201] ->
        Mix.shell().info("Logged #{duration} on issue ##{issue_iid}")

      {:ok, %{status: status, body: body}} ->
        Mix.shell().error("GitLab API error #{status}: #{inspect(body)}")

      {:error, reason} ->
        Mix.shell().error("HTTP error: #{inspect(reason)}")
    end
  end

  defp log_session_spend do
    alias Prismatic.GitLab.TimeTracker

    case TimeTracker.log_spend() do
      {:ok, minutes} ->
        duration = Prismatic.GitLab.CommitAnalyzer.format_duration(minutes)
        Mix.shell().info("Logged #{duration} from current session")

      {:error, :no_session_to_log} ->
        Mix.shell().error("No active or recent session to log")

      {:error, :no_issue_linked} ->
        Mix.shell().error("No issue linked to current session. Use: mix gitlab.spend <iid> <duration>")

      {:error, reason} ->
        Mix.shell().error("Error: #{inspect(reason)}")
    end
  end

  defp show_time_stats(nil) do
    Mix.shell().error("Invalid issue IID")
  end

  defp show_time_stats(issue_iid) do
    config = gitlab_config()
    project_id = URI.encode_www_form(config.project_id)

    url =
      "#{config.base_url}/projects/#{project_id}/issues/#{issue_iid}?fields=time_stats,title"

    headers = [{"Content-Type", "application/json"}, {"PRIVATE-TOKEN", config.token}]

    case Req.get(url, headers: headers) do
      {:ok, %{status: 200, body: body}} ->
        title = Map.get(body, "title", "Unknown")
        time_stats = Map.get(body, "time_stats", %{})
        estimate = Map.get(time_stats, "time_estimate", 0)
        spent = Map.get(time_stats, "total_time_spent", 0)
        human_estimate = Map.get(time_stats, "human_time_estimate")
        human_spent = Map.get(time_stats, "human_total_time_spent")

        Mix.shell().info("""

        Time Stats for ##{issue_iid}: #{title}
        ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
        Estimated: #{human_estimate || format_seconds(estimate)}
        Spent:     #{human_spent || format_seconds(spent)}
        """)

      {:ok, %{status: 404}} ->
        Mix.shell().error("Issue ##{issue_iid} not found")

      {:ok, %{status: status, body: body}} ->
        Mix.shell().error("GitLab API error #{status}: #{inspect(body)}")

      {:error, reason} ->
        Mix.shell().error("HTTP error: #{inspect(reason)}")
    end
  end

  defp format_seconds(0), do: "0m"

  defp format_seconds(seconds) when is_integer(seconds) do
    minutes = div(seconds, 60)
    Prismatic.GitLab.CommitAnalyzer.format_duration(minutes)
  end

  defp format_seconds(_), do: "N/A"

  defp gitlab_config do
    %{
      token: System.get_env("GITLAB_TOKEN"),
      project_id: System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform",
      base_url: System.get_env("GITLAB_BASE_URL") || "https://gitlab.com/api/v4"
    }
  end
end
