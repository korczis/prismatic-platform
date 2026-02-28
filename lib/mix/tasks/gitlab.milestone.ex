defmodule Mix.Tasks.Gitlab.Milestone do
  @shortdoc "GitLab milestone automation and progress tracking"

  @moduledoc """
  Manage GitLab milestones with auto-assignment, progress tracking,
  and automatic closure.

  ## Commands

      mix gitlab.milestone status                # Show all milestones with progress
      mix gitlab.milestone sync                  # Sync milestones from GitLab
      mix gitlab.milestone auto-assign           # Run auto-assignment on all open issues
      mix gitlab.milestone check-close           # Auto-close completed milestones
      mix gitlab.milestone rules                 # List auto-assignment rules

  ## Configuration

      export GITLAB_TOKEN="glpat-xxx"
      export GITLAB_PROJECT_ID="korczis/prismatic-platform"

  ## Examples

      # See all milestone progress
      mix gitlab.milestone status

      # Auto-assign unassigned issues
      mix gitlab.milestone auto-assign

      # Close milestones with all issues done
      mix gitlab.milestone check-close
  """

  use Mix.Task

  alias Prismatic.GitLab.MilestoneAutomator

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    case args do
      ["status" | _] -> show_status()
      ["sync" | _] -> sync()
      ["auto-assign" | _] -> auto_assign_all()
      ["check-close" | _] -> check_close()
      ["rules" | _] -> list_rules()
      [] -> show_status()
      _ -> show_help()
    end
  end

  defp show_status do
    Mix.shell().info("Syncing milestones...")

    case MilestoneAutomator.sync_milestones() do
      {:ok, _} -> :ok
      {:error, _} -> Mix.shell().info("(using cached data)")
    end

    case MilestoneAutomator.report() do
      {:ok, []} ->
        Mix.shell().info("No active milestones found.")

      {:ok, report} ->
        Mix.shell().info("\nMilestone Progress Report")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

        Enum.each(report, fn entry ->
          bar = progress_bar(entry.percent_complete)
          due = if entry.milestone.due_date, do: " (due: #{entry.milestone.due_date})", else: ""

          Mix.shell().info("""
            #{entry.milestone.title}#{due}
            #{bar} #{entry.percent_complete}% (#{entry.closed_issues}/#{entry.total_issues} issues)
          """)
        end)
    end
  end

  defp sync do
    case MilestoneAutomator.sync_milestones() do
      {:ok, milestones} ->
        Mix.shell().info("Synced #{length(milestones)} milestones from GitLab")

        Enum.each(milestones, fn m ->
          Mix.shell().info("  #{m.title} (#{m.state})")
        end)

      {:error, reason} ->
        Mix.shell().error("Sync failed: #{inspect(reason)}")
    end
  end

  defp auto_assign_all do
    config = gitlab_config()
    project_id = URI.encode_www_form(config.project_id)

    url =
      "#{config.base_url}/projects/#{project_id}/issues?state=opened&per_page=100&without_milestone=true"

    headers = [{"Content-Type", "application/json"}, {"PRIVATE-TOKEN", config.token}]

    case Req.get(url, headers: headers) do
      {:ok, %{status: 200, body: issues}} when is_list(issues) ->
        Mix.shell().info("Found #{length(issues)} issues without milestones")

        assigned =
          issues
          |> Enum.reduce(0, fn issue, count ->
            iid = Map.get(issue, "iid")
            title = Map.get(issue, "title", "")

            case MilestoneAutomator.auto_assign(iid, title) do
              {:ok, result} ->
                Mix.shell().info("  ##{iid} → #{result.title}")
                count + 1

              {:error, :no_matching_rule} ->
                count

              {:error, reason} ->
                Mix.shell().info("  ##{iid}: skip (#{inspect(reason)})")
                count
            end
          end)

        Mix.shell().info("Assigned #{assigned} issues to milestones")

      {:ok, %{status: status, body: body}} ->
        Mix.shell().error("GitLab API error #{status}: #{inspect(body)}")

      {:error, reason} ->
        Mix.shell().error("HTTP error: #{inspect(reason)}")
    end
  end

  defp check_close do
    case MilestoneAutomator.check_auto_close() do
      {:ok, []} ->
        Mix.shell().info("No milestones ready to close")

      {:ok, closed} ->
        Mix.shell().info("Auto-closed #{length(closed)} milestones:")

        Enum.each(closed, fn title ->
          Mix.shell().info("  #{title}")
        end)
    end
  end

  defp list_rules do
    rules = MilestoneAutomator.list_rules()

    Mix.shell().info("\nAuto-Assignment Rules (#{length(rules)})")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    Enum.each(rules, fn rule ->
      Mix.shell().info("  #{inspect(rule.pattern)} → #{rule.milestone_title}")
    end)
  end

  defp show_help do
    Mix.shell().info("""
    Usage:
      mix gitlab.milestone status       Show milestones with progress
      mix gitlab.milestone sync         Sync from GitLab
      mix gitlab.milestone auto-assign  Assign issues to milestones
      mix gitlab.milestone check-close  Close completed milestones
      mix gitlab.milestone rules        List assignment rules
    """)
  end

  defp progress_bar(percent) do
    filled = round(percent / 5)
    empty = 20 - filled
    "[#{String.duplicate("█", filled)}#{String.duplicate("░", empty)}]"
  end

  defp gitlab_config do
    %{
      token: System.get_env("GITLAB_TOKEN"),
      project_id: System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform",
      base_url: System.get_env("GITLAB_BASE_URL") || "https://gitlab.com/api/v4"
    }
  end
end
