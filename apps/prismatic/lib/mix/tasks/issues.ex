defmodule Mix.Tasks.Issues do
  @shortdoc "Issue tracking CLI - extract, manage, and sync issues"

  @moduledoc """
  Issue tracking command-line interface.

  ## Usage

      # Extract issues from file
      mix issues extract path/to/spec.md

      # List issues
      mix issues list
      mix issues list --status in_progress
      mix issues list --priority p1

      # Start working on issue
      mix issues start L1.2.3

      # Update progress
      mix issues progress L1.2.3 75

      # Complete issue
      mix issues complete L1.2.3

      # Sync to external system
      mix issues sync github

      # Generate report
      mix issues report

  ## Actions

  - `extract` - Extract issues from file or text
  - `list` - List issues with filters
  - `start` - Start working on an issue
  - `progress` - Update issue progress
  - `complete` - Complete an issue
  - `sync` - Sync to external system
  - `report` - Generate progress report
  - `stats` - Show statistics

  ## Options

  - `--status` - Filter by status (todo, in_progress, blocked, review, done)
  - `--priority` - Filter by priority (p0, p1, p2, p3)
  - `--labels` - Filter by labels (comma-separated)
  - `--mode` - Extraction mode (pattern, llm, hybrid)
  - `--format` - Output format (text, json, markdown)
  - `--dry-run` - Preview without making changes
  """

  use Mix.Task
  require Logger

  alias Prismatic.Issues.{Issue, Tracker}

  @impl true
  def run(args) do
    # Start application dependencies
    # Handle potential OTP 28 runtime_tools issue gracefully
    case Application.ensure_all_started(:prismatic) do
      {:ok, _} ->
        :ok

      {:error, {:runtime_tools, _reason}} ->
        # runtime_tools may fail on OTP 28.1, continue without it
        Mix.shell().info("⚠️  runtime_tools unavailable, continuing...")
        # Start essential deps manually
        Application.ensure_all_started(:logger)
        Application.ensure_all_started(:jason)
        Application.ensure_all_started(:req)

      {:error, reason} ->
        Mix.shell().error("Failed to start application: #{inspect(reason)}")
        System.halt(1)
    end

    # Ensure Issues.Tracker is started if not already running
    case Process.whereis(Prismatic.Issues.Tracker) do
      nil ->
        Mix.shell().info("🔄 Starting Issues.Tracker...")

        case Prismatic.Issues.Tracker.start_link() do
          {:ok, _pid} ->
            Mix.shell().info("✅ Issues.Tracker started successfully")

          {:error, {:already_started, _pid}} ->
            :ok

          {:error, reason} ->
            Mix.shell().error("❌ Failed to start Issues.Tracker: #{inspect(reason)}")
            System.halt(1)
        end

      _pid ->
        Mix.shell().info("✅ Issues.Tracker already running")
    end

    {opts, args, _invalid} =
      OptionParser.parse(args,
        strict: [
          status: :string,
          priority: :string,
          labels: :string,
          mode: :string,
          format: :string,
          source: :string,
          system: :string,
          assignee: :string,
          milestone: :string,
          due_before: :string,
          due_after: :string,
          search: :string,
          order_by: :string,
          sort: :string,
          color: :boolean,
          dry_run: :boolean,
          auto_start: :boolean,
          skip_review: :boolean,
          verbose: :boolean
        ],
        aliases: [
          s: :status,
          p: :priority,
          l: :labels,
          m: :mode,
          f: :format,
          v: :verbose,
          c: :color,
          o: :order_by,
          q: :search
        ]
      )

    case args do
      ["extract" | rest] -> extract(rest, opts)
      ["list"] -> list(opts)
      ["list" | _] -> list(opts)
      ["start", issue_id] -> start_issue(issue_id, opts)
      ["progress", issue_id, percent] -> update_progress(issue_id, percent, opts)
      ["complete", issue_id] -> complete_issue(issue_id, opts)
      ["sync", system] -> sync(system, opts)
      ["report"] -> report(opts)
      ["stats"] -> stats(opts)
      ["show", issue_id] -> show(issue_id, opts)
      [] -> help()
      _ -> help()
    end
  end

  defp extract(args, opts) do
    mode_str = Keyword.get(opts, :mode, "hybrid")

    mode =
      if mode_str in ~w(hybrid llm pattern), do: String.to_existing_atom(mode_str), else: :hybrid

    source = Keyword.get(opts, :source, "cli")
    auto_start = Keyword.get(opts, :auto_start, false)

    text =
      case args do
        [file_path] ->
          case File.read(file_path) do
            {:ok, content} ->
              Mix.shell().info("📄 Reading from: #{file_path}")
              content

            {:error, reason} ->
              Mix.shell().error("❌ Failed to read file: #{reason}")
              System.halt(1)
          end

        [] ->
          Mix.shell().info("📝 Reading from stdin (Ctrl+D to finish)...")
          IO.read(:stdio, :eof)
      end

    Mix.shell().info("🔍 Extracting issues (mode: #{mode})...")

    case Tracker.create_from_text(text, mode: mode, source: source, auto_start: auto_start) do
      {:ok, issues} ->
        Mix.shell().info("")
        Mix.shell().info("✅ Extracted #{length(issues)} issues:")
        Mix.shell().info("")

        issues
        |> Enum.sort_by(& &1.hierarchical_id)
        |> Enum.each(&print_issue_summary/1)

        total_time = issues |> Enum.map(& &1.estimated_minutes) |> Enum.sum()
        Mix.shell().info("")
        Mix.shell().info("📊 Total estimated time: #{format_time(total_time)}")

        deps_count =
          issues
          |> Enum.filter(&(&1.dependencies != []))
          |> length()

        if deps_count > 0 do
          Mix.shell().info("🔗 Dependencies: #{deps_count}")
        end

      {:error, reason} ->
        Mix.shell().error("❌ Extraction failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp list(opts) do
    filters = build_filters(opts)
    use_color = Keyword.get(opts, :color, true)

    issues = Tracker.list_issues(filters)

    if issues == [] do
      Mix.shell().info("📭 No issues found")
    else
      Mix.shell().info("")
      Mix.shell().info("📋 Issues (#{length(issues)}):")
      Mix.shell().info("")

      issues
      |> Enum.group_by(& &1.status)
      |> Enum.each(fn {status, status_issues} ->
        status_header =
          if use_color do
            colorize(
              "#{status_emoji(status)} #{status} (#{length(status_issues)})",
              status_color(status)
            )
          else
            "#{status_emoji(status)} #{status} (#{length(status_issues)})"
          end

        Mix.shell().info(status_header)

        status_issues
        |> Enum.sort_by(& &1.hierarchical_id)
        |> Enum.each(&print_issue_line(&1, use_color))

        Mix.shell().info("")
      end)
    end
  end

  defp start_issue(issue_id, opts) do
    assignee = Keyword.get(opts, :assignee)

    result =
      case find_issue(issue_id) do
        {:ok, issue} ->
          issue =
            if assignee do
              Tracker.update_issue(issue.id, %{assignee: assignee})
              %{issue | assignee: assignee}
            else
              issue
            end

          Tracker.start_issue(issue.id)

        {:error, :not_found} ->
          {:error, :not_found}
      end

    case result do
      {:ok, issue} ->
        Mix.shell().info("")
        Mix.shell().info("▶️  Started: #{issue.hierarchical_id || issue.id}")
        Mix.shell().info("   #{issue.title}")
        Mix.shell().info("")
        Mix.shell().info("   Status: todo → in_progress")
        Mix.shell().info("   Started: #{issue.started_at}")
        Mix.shell().info("   Estimated: #{format_time(issue.estimated_minutes)}")

      {:error, :not_found} ->
        Mix.shell().error("❌ Issue not found: #{issue_id}")
        System.halt(1)

      {:error, reason} ->
        Mix.shell().error("❌ Failed to start: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp update_progress(issue_id, percent_str, _opts) do
    percent = String.to_integer(percent_str)

    result =
      case find_issue(issue_id) do
        {:ok, issue} -> Tracker.update_progress(issue.id, percent)
        {:error, :not_found} -> {:error, :not_found}
      end

    case result do
      {:ok, issue} ->
        Mix.shell().info("")
        Mix.shell().info("📈 Progress updated: #{issue.hierarchical_id || issue.id}")
        Mix.shell().info("   #{issue.title}")
        Mix.shell().info("")
        Mix.shell().info("   Progress: #{issue.progress_percent}%")
        Mix.shell().info("   Status: #{issue.status}")

        if issue.status == :done do
          Mix.shell().info("")
          Mix.shell().info("🎉 Issue auto-completed!")
        end

      {:error, :not_found} ->
        Mix.shell().error("❌ Issue not found: #{issue_id}")
        System.halt(1)

      {:error, reason} ->
        Mix.shell().error("❌ Failed to update: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp complete_issue(issue_id, _opts) do
    result =
      case find_issue(issue_id) do
        {:ok, issue} -> Tracker.complete_issue(issue.id)
        {:error, :not_found} -> {:error, :not_found}
      end

    case result do
      {:ok, issue} ->
        Mix.shell().info("")
        Mix.shell().info("✅ Completed: #{issue.hierarchical_id || issue.id}")
        Mix.shell().info("   #{issue.title}")
        Mix.shell().info("")
        Mix.shell().info("   Completed at: #{issue.completed_at}")

        actual = issue.actual_minutes || 0
        estimated = issue.estimated_minutes || 0

        if estimated > 0 do
          accuracy = round(actual / estimated * 100)
          Mix.shell().info("   Time: #{format_time(actual)} (#{accuracy}% of estimate)")
        end

      {:error, :not_found} ->
        Mix.shell().error("❌ Issue not found: #{issue_id}")
        System.halt(1)

      {:error, reason} ->
        Mix.shell().error("❌ Failed to complete: #{inspect(reason)}")
        System.halt(1)
    end
  end

  @valid_systems ~w(github gitlab jira linear)

  defp sync(system, opts) do
    system_atom = if system in @valid_systems, do: String.to_existing_atom(system), else: :github
    dry_run = Keyword.get(opts, :dry_run, false)

    Mix.shell().info("")
    Mix.shell().info("🔄 Syncing to #{system}#{if dry_run, do: " (dry run)", else: ""}...")

    case Tracker.sync_to_external(system_atom, dry_run: dry_run) do
      {:ok, results} ->
        Mix.shell().info("")
        Mix.shell().info("✅ Sync complete:")
        Mix.shell().info("   Created: #{results.created}")
        Mix.shell().info("   Updated: #{results.updated}")
        Mix.shell().info("   Closed: #{results.closed}")

        if results.errors != [] do
          Mix.shell().info("")
          Mix.shell().error("   Errors: #{length(results.errors)}")

          Enum.each(results.errors, fn error ->
            Mix.shell().error("   - #{inspect(error)}")
          end)
        end

      {:error, {:adapter_not_found, system}} ->
        Mix.shell().error("❌ Adapter not found: #{system}")
        Mix.shell().info("   Available: github, gitlab, jira, linear")
        System.halt(1)

      {:error, reason} ->
        Mix.shell().error("❌ Sync failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp report(opts) do
    format = Keyword.get(opts, :format, "text")

    stats = Tracker.stats()
    issues = Tracker.list_issues()

    case format do
      "json" ->
        IO.puts(Jason.encode!(stats, pretty: true))

      "markdown" ->
        print_markdown_report(stats, issues)

      _ ->
        print_text_report(stats, issues)
    end
  end

  defp stats(_opts) do
    stats = Tracker.stats()

    Mix.shell().info("")
    Mix.shell().info("📊 Issue Statistics")
    Mix.shell().info("")
    Mix.shell().info("Total: #{stats.total}")
    Mix.shell().info("")

    Mix.shell().info("By Status:")

    Enum.each(stats.by_status, fn {status, count} ->
      Mix.shell().info("  #{status_emoji(status)} #{status}: #{count}")
    end)

    Mix.shell().info("")
    Mix.shell().info("By Priority:")

    Enum.each(stats.by_priority, fn {priority, count} ->
      Mix.shell().info("  #{priority_emoji(priority)} #{priority}: #{count}")
    end)

    Mix.shell().info("")
    Mix.shell().info("Time:")
    Mix.shell().info("  Estimated: #{format_time(stats.estimated_total_minutes)}")
    Mix.shell().info("  Actual: #{format_time(stats.actual_total_minutes)}")

    if stats.estimated_total_minutes > 0 do
      velocity = round(stats.actual_total_minutes / stats.estimated_total_minutes * 100)
      Mix.shell().info("  Velocity: #{velocity}%")
    end
  end

  defp show(issue_id, _opts) do
    case find_issue(issue_id) do
      {:ok, issue} ->
        Mix.shell().info("")
        Mix.shell().info("#{status_emoji(issue.status)} #{issue.hierarchical_id || issue.id}")
        Mix.shell().info("=" |> String.duplicate(60))
        Mix.shell().info("")
        Mix.shell().info("Title: #{issue.title}")
        Mix.shell().info("Status: #{issue.status}")
        Mix.shell().info("Priority: #{issue.priority}")
        Mix.shell().info("Labels: #{Enum.join(issue.labels, ", ")}")
        Mix.shell().info("")

        if issue.description do
          Mix.shell().info("Description:")
          Mix.shell().info(issue.description)
          Mix.shell().info("")
        end

        Mix.shell().info("Progress: #{issue.progress_percent}%")
        Mix.shell().info("Estimated: #{format_time(issue.estimated_minutes)}")
        Mix.shell().info("Actual: #{format_time(issue.actual_minutes)}")

        if issue.started_at do
          Mix.shell().info("Started: #{issue.started_at}")
        end

        if issue.completed_at do
          Mix.shell().info("Completed: #{issue.completed_at}")
        end

        if issue.external_url do
          Mix.shell().info("")
          Mix.shell().info("External: #{issue.external_url}")
        end

      {:error, :not_found} ->
        Mix.shell().error("❌ Issue not found: #{issue_id}")
        System.halt(1)
    end
  end

  defp help do
    Mix.shell().info(@moduledoc)
  end

  # Helper functions

  defp find_issue(id) do
    # Try by hierarchical ID first
    if Issue.valid_hierarchical_id?(id) do
      Tracker.get_by_hierarchical_id(id)
    else
      # Try by UUID
      Tracker.get_issue(id)
    end
  end

  defp build_filters(opts) do
    filters = []

    filters =
      case Keyword.get(opts, :status) do
        nil ->
          filters

        status when status in ~w(todo in_progress blocked done) ->
          [{:status, String.to_existing_atom(status)} | filters]

        _invalid ->
          filters
      end

    filters =
      case Keyword.get(opts, :priority) do
        nil ->
          filters

        priority when priority in ~w(low normal high urgent) ->
          [{:priority, String.to_existing_atom(priority)} | filters]

        _invalid ->
          filters
      end

    filters =
      case Keyword.get(opts, :labels) do
        nil ->
          filters

        labels ->
          label_list =
            labels
            |> String.split(",")
            |> Enum.map(&String.trim/1)
            |> Enum.map(&String.to_existing_atom/1)

          [{:labels, label_list} | filters]
      end

    filters
  end

  defp print_issue_summary(issue) do
    labels = Enum.join(issue.labels, ", ")
    time = format_time(issue.estimated_minutes)

    deps =
      if issue.dependencies != [] do
        " → depends on #{length(issue.dependencies)}"
      else
        ""
      end

    Mix.shell().info(
      "  #{priority_emoji(issue.priority)} #{issue.hierarchical_id || "?"} [#{labels}] #{issue.title} (#{time})#{deps}"
    )
  end

  defp print_issue_line(issue, use_color) do
    progress = "#{issue.progress_percent}%"
    time = "#{issue.actual_minutes || 0}/#{issue.estimated_minutes || "?"}min"
    id = issue.hierarchical_id || String.slice(issue.id, 0, 8)
    title = String.slice(issue.title, 0, 40)

    line =
      if use_color do
        priority_col = priority_color(issue.priority)
        id_colored = colorize(id, priority_col)
        "    #{id_colored} │ #{title} │ #{progress} │ #{time}"
      else
        "    #{id} │ #{title} │ #{progress} │ #{time}"
      end

    Mix.shell().info(line)
  end

  # Color helper functions
  defp colorize(text, color) do
    IO.ANSI.format([color, text, :reset]) |> IO.iodata_to_binary()
  end

  defp status_color(:todo), do: :white
  defp status_color(:in_progress), do: :cyan
  defp status_color(:blocked), do: :red
  defp status_color(:review), do: :yellow
  defp status_color(:done), do: :green
  defp status_color(:cancelled), do: :light_black
  defp status_color(_), do: :white

  defp priority_color(:p0), do: :red
  defp priority_color(:p1), do: :yellow
  defp priority_color(:p2), do: :cyan
  defp priority_color(:p3), do: :green
  defp priority_color(_), do: :white

  defp print_text_report(stats, issues) do
    Mix.shell().info("")
    Mix.shell().info("╔════════════════════════════════════════════════════════════╗")
    Mix.shell().info("║               ISSUE TRACKING REPORT                        ║")
    Mix.shell().info("╚════════════════════════════════════════════════════════════╝")
    Mix.shell().info("")
    Mix.shell().info("Generated: #{DateTime.utc_now() |> DateTime.truncate(:second)}")
    Mix.shell().info("")
    Mix.shell().info("SUMMARY")
    Mix.shell().info("─" |> String.duplicate(60))
    Mix.shell().info("Total issues: #{stats.total}")
    Mix.shell().info("Completed: #{stats.completed} (#{percent(stats.completed, stats.total)}%)")
    Mix.shell().info("In progress: #{stats.in_progress}")
    Mix.shell().info("Blocked: #{stats.blocked}")
    Mix.shell().info("")

    blocked_issues = Enum.filter(issues, &Issue.blocked?/1)

    if blocked_issues != [] do
      Mix.shell().info("BLOCKED ISSUES")
      Mix.shell().info("─" |> String.duplicate(60))

      Enum.each(blocked_issues, fn issue ->
        Mix.shell().info("  ⛔ #{issue.hierarchical_id} - #{issue.title}")
      end)

      Mix.shell().info("")
    end

    Mix.shell().info("TIME TRACKING")
    Mix.shell().info("─" |> String.duplicate(60))
    Mix.shell().info("Estimated: #{format_time(stats.estimated_total_minutes)}")
    Mix.shell().info("Actual: #{format_time(stats.actual_total_minutes)}")
  end

  defp print_markdown_report(stats, issues) do
    IO.puts("""
    # Issue Tracking Report

    Generated: #{DateTime.utc_now() |> DateTime.truncate(:second)}

    ## Summary

    | Metric | Value |
    |--------|-------|
    | Total | #{stats.total} |
    | Completed | #{stats.completed} (#{percent(stats.completed, stats.total)}%) |
    | In Progress | #{stats.in_progress} |
    | Blocked | #{stats.blocked} |

    ## Time Tracking

    - **Estimated**: #{format_time(stats.estimated_total_minutes)}
    - **Actual**: #{format_time(stats.actual_total_minutes)}

    ## Issues by Status

    #{Enum.map_join(stats.by_status, "\n", fn {status, count} -> "- #{status}: #{count}" end)}

    ## All Issues

    | ID | Title | Status | Priority | Progress |
    |----|-------|--------|----------|----------|
    #{Enum.map_join(issues, "\n", &issue_to_markdown_row/1)}
    """)
  end

  defp issue_to_markdown_row(issue) do
    "| #{issue.hierarchical_id || String.slice(issue.id, 0, 8)} | #{issue.title} | #{issue.status} | #{issue.priority} | #{issue.progress_percent}% |"
  end

  defp format_time(nil), do: "N/A"
  defp format_time(0), do: "0min"

  defp format_time(minutes) when minutes < 60 do
    "#{minutes}min"
  end

  defp format_time(minutes) do
    hours = div(minutes, 60)
    mins = rem(minutes, 60)

    if mins == 0 do
      "#{hours}h"
    else
      "#{hours}h #{mins}min"
    end
  end

  defp percent(_part, 0), do: 0
  defp percent(part, total), do: round(part / total * 100)

  defp status_emoji(:created), do: "⚪"
  defp status_emoji(:todo), do: "📋"
  defp status_emoji(:in_progress), do: "🔄"
  defp status_emoji(:blocked), do: "⛔"
  defp status_emoji(:ready), do: "✨"
  defp status_emoji(:review), do: "👀"
  defp status_emoji(:done), do: "✅"
  defp status_emoji(:cancelled), do: "❌"
  defp status_emoji(_), do: "❓"

  defp priority_emoji(:p0), do: "🔴"
  defp priority_emoji(:p1), do: "🟠"
  defp priority_emoji(:p2), do: "🟡"
  defp priority_emoji(:p3), do: "🟢"
  defp priority_emoji(_), do: "⚪"
end
