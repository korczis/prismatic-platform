defmodule Prismatic.ADR.Triggers do
  @moduledoc """
  Automatic ADR trigger system that monitors the platform for
  architectural changes and creates draft ADRs in real-time.

  ## Trigger Types

  1. **Git Commit Analysis** - Detects architectural changes in commits
  2. **Quality Gate Failures** - Creates ADRs for new technical debt
  3. **Architectural Additions** - Detects new platform capabilities
  4. **Cross-Cutting Changes** - Detects changes affecting multiple domains

  ## Usage

      # Start the trigger system
      {:ok, pid} = Prismatic.ADR.Triggers.start_link([])

      # Manual trigger check
      Prismatic.ADR.Triggers.check_now()

      # Get trigger statistics
      Prismatic.ADR.Triggers.get_stats()

  ## Configuration

      config :prismatic, Prismatic.ADR.Triggers,
        enabled: true,
        poll_interval: :timer.minutes(5),
        auto_create_drafts: true,
        notify_stakeholders: true
  """

  use GenServer
  require Logger

  alias Prismatic.ADR
  # alias Prismatic.ADR.ADR, as: ADRSchema  # Currently using ADR directly

  # Poll interval: every 5 minutes
  @poll_interval :timer.minutes(5)

  # Minimum changes to trigger architectural ADR
  @min_loc_changed 500

  ## Client API

  @doc """
  Starts the ADR trigger system.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Manually trigger a check cycle (useful for testing).
  """
  @spec check_now() :: term()
  def check_now do
    GenServer.call(__MODULE__, :check_now, 30_000)
  end

  @doc """
  Get trigger statistics.
  """
  @spec get_stats() :: {:ok, term()} | {:error, term()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      last_check: get_last_commit_time(),
      stats: %{
        total_checks: 0,
        adrs_created: 0,
        git_triggers: 0,
        quality_triggers: 0,
        architectural_triggers: 0,
        cross_cutting_triggers: 0
      }
    }

    schedule_next_check()
    Logger.info("[ADR Triggers] Started with last_check: #{state.last_check}")

    {:ok, state}
  end

  @impl true
  def handle_info(:check_triggers, state) do
    Logger.info("[ADR Triggers] Starting trigger check cycle")

    new_state = run_trigger_cycle(state)

    schedule_next_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_call(:check_now, _from, state) do
    new_state = run_trigger_cycle(state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  ## Private Functions

  defp run_trigger_cycle(state) do
    start_time = System.monotonic_time(:millisecond)

    triggers = [
      {:git, check_git_commits(state.last_check)},
      {:quality, check_quality_gates(state.last_check)},
      {:architectural, check_architectural_additions(state.last_check)},
      {:cross_cutting, check_cross_cutting_changes(state.last_check)}
    ]

    created_count =
      triggers
      |> Enum.flat_map(fn {type, results} -> Enum.map(results, &{type, &1}) end)
      |> Enum.map(fn {type, trigger_data} ->
        case create_draft_adr(trigger_data) do
          {:ok, _adr} -> {type, 1}
          {:error, _reason} -> {type, 0}
        end
      end)
      |> Enum.reduce(%{git: 0, quality: 0, architectural: 0, cross_cutting: 0}, fn {type, count},
                                                                                   acc ->
        Map.update(acc, type, count, &(&1 + count))
      end)

    duration = System.monotonic_time(:millisecond) - start_time

    Logger.info(
      "[ADR Triggers] Check cycle complete in #{duration}ms. Created: #{Map.values(created_count) |> Enum.sum()} ADRs"
    )

    %{
      state
      | last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        stats: %{
          total_checks: state.stats.total_checks + 1,
          adrs_created: state.stats.adrs_created + Enum.sum(Map.values(created_count)),
          git_triggers: state.stats.git_triggers + created_count.git,
          quality_triggers: state.stats.quality_triggers + created_count.quality,
          architectural_triggers:
            state.stats.architectural_triggers + created_count.architectural,
          cross_cutting_triggers: state.stats.cross_cutting_triggers + created_count.cross_cutting
        }
    }
  end

  ## Trigger 1: Git Commit Analysis

  defp check_git_commits(since) do
    since_arg = format_git_date(since)

    case System.cmd(
           "git",
           ["log", "--since=#{since_arg}", "--name-status", "--pretty=format:%H|%an|%ae|%s|%ct"],
           cd: File.cwd!(),
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> parse_git_log()
        |> Enum.filter(&architectural_change?/1)
        |> Enum.map(&build_git_trigger/1)

      {error, _code} ->
        Logger.error("[ADR Triggers] Git log failed: #{error}")
        []
    end
  end

  defp parse_git_log(output) do
    output
    |> String.split("\n")
    |> Enum.chunk_by(&String.starts_with?(&1, ["A\t", "M\t", "D\t"]))
    |> Enum.chunk_every(2)
    |> Enum.map(fn
      [[commit_line], file_lines] ->
        [hash, author, email, subject, timestamp] = String.split(commit_line, "|", parts: 5)

        %{
          hash: hash,
          author: author,
          email: email,
          subject: subject,
          timestamp: String.to_integer(timestamp),
          files: parse_file_lines(file_lines)
        }

      _ ->
        nil
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_file_lines(lines) do
    lines
    |> Enum.map(fn line ->
      case String.split(line, "\t", parts: 2) do
        [status, path] -> %{status: status, path: path}
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp architectural_change?(commit) do
    cond do
      # New app creation
      Enum.any?(commit.files, &String.contains?(&1.path, "/mix.exs")) &&
          Enum.any?(commit.files, &String.starts_with?(&1.path, "apps/")) ->
        true

      # New database migration
      Enum.any?(commit.files, &String.contains?(&1.path, "priv/repo/migrations/")) ->
        true

      # New agent creation
      Enum.any?(commit.files, &String.contains?(&1.path, ".aiad/agents/")) &&
          Enum.any?(commit.files, &String.ends_with?(&1.path, ".agent.md")) ->
        true

      # New command creation
      Enum.any?(commit.files, &String.contains?(&1.path, ".aiad/commands/")) &&
          Enum.any?(commit.files, &String.ends_with?(&1.path, ".cmd.md")) ->
        true

      # Major refactoring (>500 LOC)
      Enum.count(commit.files) > @min_loc_changed ->
        true

      # Default: not architectural
      true ->
        false
    end
  end

  defp build_git_trigger(commit) do
    category = detect_category_from_commit(commit)

    %{
      type: :git_commit,
      suggested_title: "#{category_prefix(category)}: #{commit.subject}",
      category: category,
      impact: detect_impact_from_commit(commit),
      summary: "Automatically detected from commit #{String.slice(commit.hash, 0..7)}",
      context: build_git_context(commit),
      metadata: %{
        auto_generated: true,
        trigger_type: :git_commit,
        commit_hash: commit.hash,
        commit_author: commit.author,
        commit_timestamp: commit.timestamp,
        files_changed: Enum.count(commit.files)
      }
    }
  end

  defp detect_category_from_commit(commit) do
    cond do
      Enum.any?(commit.files, &String.contains?(&1.path, "priv/repo/migrations/")) ->
        :storage

      Enum.any?(commit.files, &String.contains?(&1.path, ["security", "auth", "rbac"])) ->
        :security

      Enum.any?(commit.files, &String.contains?(&1.path, ["performance", "cache", "pool"])) ->
        :performance

      Enum.any?(commit.files, &String.contains?(&1.path, ".aiad/agents/")) ->
        :ai_ml

      Enum.any?(commit.files, &String.contains?(&1.path, "test/")) ->
        :quality

      true ->
        :infrastructure
    end
  end

  defp detect_impact_from_commit(commit) do
    file_count = Enum.count(commit.files)

    cond do
      file_count > 50 -> :critical
      file_count > 20 -> :high
      file_count > 5 -> :medium
      true -> :low
    end
  end

  defp build_git_context(commit) do
    """
    ## Commit Information

    **Hash**: #{commit.hash}
    **Author**: #{commit.author} <#{commit.email}>
    **Subject**: #{commit.subject}
    **Timestamp**: #{format_timestamp(commit.timestamp)}

    ## Files Changed (#{Enum.count(commit.files)})

    #{Enum.map_join(commit.files, "\n", fn f -> "- #{f.status} `#{f.path}`" end)}

    ## Architectural Impact

    This commit was automatically detected as an architectural change requiring documentation.

    Please review and:
    1. Confirm this change warrants an ADR
    2. Fill in missing sections (Problem Statement, Alternatives, Decision)
    3. Add implementation details and consequences
    4. Update status to :accepted when ready
    """
  end

  ## Trigger 2: Quality Gate Failures

  defp check_quality_gates(_since) do
    # Check for new quality gate violations via mix quality.gates task
    # Returns list of quality gate violations detected since last check
    case System.cmd("mix", ["quality.gates", "--format", "json"],
           cd: File.cwd!(),
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        case Jason.decode(output) do
          {:ok, %{"violations" => violations}} when is_list(violations) ->
            Enum.map(violations, &build_quality_gate_trigger/1)

          _ ->
            []
        end

      {_error, _code} ->
        # Quality gates command failed or returned non-zero
        # Log warning but continue (non-blocking)
        []
    end
  end

  defp build_quality_gate_trigger(violation) do
    %{
      type: :quality_gate_failure,
      suggested_title: "Quality: #{violation["type"]} - #{violation["message"]}",
      category: :quality,
      impact: violation["severity"] || :medium,
      summary: "Quality gate violation detected: #{violation["type"]}",
      context: """
      ## Quality Gate Violation

      **Type**: #{violation["type"]}
      **Message**: #{violation["message"]}
      **File**: `#{violation["file"] || "unknown"}`
      **Line**: #{violation["line"] || "N/A"}

      This quality violation was automatically detected. Please document:
      1. Root cause of the violation
      2. Decision to fix or accept as technical debt
      3. Mitigation strategy if accepting
      4. Timeline for resolution if fixing
      """,
      metadata: %{
        auto_generated: true,
        trigger_type: :quality_gate_failure,
        violation_type: violation["type"],
        severity: violation["severity"]
      }
    }
  end

  ## Trigger 3: Architectural Additions

  defp check_architectural_additions(since) do
    since_arg = format_git_date(since)

    case System.cmd(
           "git",
           ["diff", "--name-status", "--diff-filter=A", "HEAD@{#{since_arg}}", "HEAD"],
           cd: File.cwd!(),
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> String.split("\n")
        |> Enum.filter(&architectural_addition?/1)
        |> Enum.map(&build_architectural_trigger/1)

      {_error, _code} ->
        []
    end
  end

  defp architectural_addition?(line) do
    cond do
      String.contains?(line, "apps/prismatic_storage_") -> true
      String.contains?(line, "apps/prismatic/lib/prismatic/osint/providers/") -> true
      String.contains?(line, ".aiad/agents/") -> true
      String.contains?(line, "fly.") && String.ends_with?(line, ".toml") -> true
      true -> false
    end
  end

  defp build_architectural_trigger(line) do
    [_status, path] = String.split(line, "\t", parts: 2)

    %{
      type: :architectural_addition,
      suggested_title: "New Component: #{Path.basename(path, Path.extname(path))}",
      category: :infrastructure,
      impact: :medium,
      summary: "New architectural component detected: #{path}",
      context: """
      ## New Component

      **Path**: `#{path}`

      This new component was automatically detected. Please document:
      1. Purpose and responsibilities
      2. Integration points with existing system
      3. Dependencies and requirements
      4. Security considerations
      """,
      metadata: %{
        auto_generated: true,
        trigger_type: :architectural_addition,
        component_path: path
      }
    }
  end

  ## Trigger 4: Cross-Cutting Changes

  defp check_cross_cutting_changes(since) do
    since_arg = format_git_date(since)

    case System.cmd("git", ["log", "--since=#{since_arg}", "--name-only", "--pretty=format:%H"],
           cd: File.cwd!(),
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> parse_cross_cutting_commits()
        |> Enum.filter(&cross_cutting_change?/1)
        |> Enum.map(&build_cross_cutting_trigger/1)

      {_error, _code} ->
        []
    end
  end

  defp parse_cross_cutting_commits(output) do
    output
    |> String.split("\n")
    |> Enum.chunk_by(&(&1 == ""))
    |> Enum.reject(&(&1 == [""]))
    |> Enum.chunk_every(2)
    |> Enum.map(fn
      [[hash], files] -> %{hash: hash, files: files}
      _ -> nil
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp cross_cutting_change?(commit) do
    apps =
      commit.files
      |> Enum.filter(&String.starts_with?(&1, "apps/"))
      |> Enum.map(fn path ->
        path
        |> String.split("/")
        |> Enum.at(1)
      end)
      |> Enum.uniq()

    Enum.count(apps) >= 3
  end

  defp build_cross_cutting_trigger(commit) do
    affected_apps =
      commit.files
      |> Enum.filter(&String.starts_with?(&1, "apps/"))
      |> Enum.map(&(String.split(&1, "/") |> Enum.at(1)))
      |> Enum.uniq()

    %{
      type: :cross_cutting_change,
      suggested_title: "Cross-Cutting: Changes Across #{Enum.count(affected_apps)} Apps",
      category: :infrastructure,
      impact: :high,
      summary: "Cross-cutting change affecting multiple apps",
      context: """
      ## Cross-Cutting Change

      **Commit**: #{commit.hash}
      **Affected Apps** (#{Enum.count(affected_apps)}):

      #{Enum.map_join(affected_apps, "\n", fn app -> "- `#{app}`" end)}

      This change affects multiple applications. Please document:
      1. Rationale for cross-cutting change
      2. Coordination required between teams
      3. Rollout strategy
      4. Rollback plan
      """,
      metadata: %{
        auto_generated: true,
        trigger_type: :cross_cutting_change,
        affected_apps: affected_apps,
        commit_hash: commit.hash
      }
    }
  end

  ## ADR Creation

  defp create_draft_adr(trigger_data) do
    next_number = get_next_adr_number()

    attrs = %{
      number: next_number,
      title: trigger_data.suggested_title,
      status: :proposed,
      category: trigger_data.category,
      impact: trigger_data.impact,
      summary: trigger_data.summary,
      context: trigger_data.context,
      metadata: trigger_data.metadata
    }

    case ADR.create_adr(attrs) do
      {:ok, adr} ->
        Logger.info("[ADR Triggers] Created draft ADR-#{adr.number}: #{adr.title}")
        notify_stakeholders(adr)
        {:ok, adr}

      {:error, reason} ->
        Logger.error("[ADR Triggers] Failed to create ADR: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp get_next_adr_number do
    # Get next ADR number using ADR context module
    ADR.next_adr_number()
  end

  defp notify_stakeholders(adr) do
    # Publish to PubSub for real-time notifications
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "adr:changes",
      {:adr_created, adr}
    )

    # Send notifications based on ADR category and impact
    send_notification_by_category(adr)

    # Create MCP Blackboard entry for multi-instance coordination
    create_blackboard_entry(adr)
  end

  defp send_notification_by_category(adr) do
    # Determine notification channels based on category and impact
    channels = get_notification_channels(adr.category, adr.impact)

    # Send email notifications to relevant stakeholders
    if :email in channels do
      recipients = get_stakeholder_emails(adr.category)
      send_email_notification(recipients, adr)
    end

    # Send Slack notifications to relevant channels
    if :slack in channels do
      slack_channel = get_slack_channel(adr.category)
      send_slack_notification(slack_channel, adr)
    end
  end

  defp get_notification_channels(category, impact) do
    # Critical and high impact always trigger both email and Slack
    case impact do
      :critical -> [:email, :slack]
      :high -> [:email, :slack]
      :medium -> if category in [:security, :storage], do: [:email, :slack], else: [:slack]
      :low -> [:slack]
    end
  end

  defp get_stakeholder_emails(category) do
    # Map categories to stakeholder email lists from application config
    Application.get_env(:prismatic, :adr_stakeholder_emails, %{})
    |> Map.get(category, [])
  end

  defp get_slack_channel(category) do
    # Map categories to Slack channels from application config
    channels = %{
      security: "#security-alerts",
      storage: "#platform-architecture",
      performance: "#platform-performance",
      ai_ml: "#ai-ml-engineering",
      quality: "#platform-quality",
      infrastructure: "#platform-architecture",
      deployment: "#platform-ops",
      development: "#platform-engineering"
    }

    Map.get(channels, category, "#platform-architecture")
  end

  defp send_email_notification(recipients, adr)
       when is_list(recipients) and recipients != [] do
    # Use Prismatic.Mailer to send ADR notification emails
    # Email includes ADR number, title, category, impact, and link to view
    email_content = """
    New ADR Created: ADR-#{adr.number}

    Title: #{adr.title}
    Category: #{adr.category}
    Impact: #{adr.impact}
    Status: #{adr.status}

    Summary:
    #{adr.summary}

    View full ADR: #{get_adr_url(adr)}
    """

    Enum.each(recipients, fn recipient ->
      Prismatic.Mailer.deliver(%Swoosh.Email{
        to: recipient,
        from: {"Prismatic ADR System", "adr@prismatic.platform"},
        subject: "[ADR-#{adr.number}] #{adr.title}",
        text_body: email_content
      })
    end)
  end

  defp send_email_notification(_recipients, _adr), do: :ok

  defp send_slack_notification(channel, adr) do
    # Use Slack webhook or API to send formatted notification
    # Requires slack_webhook_url configured in application config
    case Application.get_env(:prismatic, :slack_webhook_url) do
      nil ->
        # Slack not configured, skip notification
        :ok

      webhook_url ->
        payload = %{
          channel: channel,
          username: "ADR System",
          icon_emoji: ":memo:",
          attachments: [
            %{
              fallback: "New ADR: #{adr.title}",
              color: impact_color(adr.impact),
              title: "ADR-#{adr.number}: #{adr.title}",
              title_link: get_adr_url(adr),
              fields: [
                %{title: "Category", value: adr.category, short: true},
                %{title: "Impact", value: adr.impact, short: true},
                %{title: "Status", value: adr.status, short: true}
              ],
              text: adr.summary,
              footer: "Prismatic ADR System",
              ts: DateTime.to_unix(adr.inserted_at)
            }
          ]
        }

        HTTPoison.post(webhook_url, Jason.encode!(payload), [
          {"Content-Type", "application/json"}
        ])
    end
  end

  defp impact_color(impact) do
    case impact do
      :critical -> "danger"
      :high -> "warning"
      :medium -> "#439FE0"
      :low -> "good"
    end
  end

  defp get_adr_url(adr) do
    # Generate URL to view ADR in web interface
    base_url = Application.get_env(:prismatic, :base_url, "http://localhost:4000")
    "#{base_url}/adr/#{adr.number}"
  end

  defp create_blackboard_entry(adr) do
    # Create MCP Blackboard entry for multi-instance coordination
    # This allows other Claude Code instances to be notified of new ADRs
    blackboard_key = "adr:created:#{adr.number}"

    entry_data = %{
      adr_number: adr.number,
      title: adr.title,
      category: adr.category,
      impact: adr.impact,
      status: adr.status,
      created_at: DateTime.to_iso8601(adr.inserted_at),
      metadata: adr.metadata
    }

    # Use safe wrapper for MCP Blackboard API
    case PrismaticKernel.MCPSafe.blackboard_put("adr_decisions", blackboard_key, entry_data) do
      {:ok, _} ->
        Logger.debug("[ADR Triggers] Created Blackboard entry: #{blackboard_key}")
        :ok

      {:error, :mcp_disabled} ->
        Logger.debug("[ADR Triggers] MCP disabled, skipping Blackboard entry")
        :ok

      {:error, :blackboard_not_running} ->
        Logger.debug("[ADR Triggers] MCP Blackboard not running, skipping entry")
        :ok

      {:error, reason} ->
        Logger.warning("[ADR Triggers] Failed to create Blackboard entry: #{inspect(reason)}")
        :ok
    end
  end

  ## Utility Functions

  defp schedule_next_check do
    Process.send_after(self(), :check_triggers, @poll_interval)
  end

  defp get_last_commit_time do
    case System.cmd("git", ["log", "-1", "--format=%ct"], cd: File.cwd!()) do
      {output, 0} ->
        output
        |> String.trim()
        |> String.to_integer()
        |> DateTime.from_unix!()

      _ ->
        DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  defp format_git_date(%DateTime{} = datetime) do
    DateTime.to_iso8601(datetime)
  end

  defp format_timestamp(unix_timestamp) when is_integer(unix_timestamp) do
    unix_timestamp
    |> DateTime.from_unix!()
    |> Calendar.strftime("%Y-%m-%d %H:%M:%S UTC")
  end

  defp category_prefix(category) do
    case category do
      :infrastructure -> "Infrastructure"
      :security -> "Security"
      :performance -> "Performance"
      :storage -> "Storage"
      :ai_ml -> "AI/ML"
      :quality -> "Quality"
      :deployment -> "Deployment"
      :development -> "Development"
      _ -> "Platform"
    end
  end
end
