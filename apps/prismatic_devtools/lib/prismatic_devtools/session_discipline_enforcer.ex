defmodule PrismaticDevtools.SessionDisciplineEnforcer do
  @moduledoc """
  Session discipline enforcement infrastructure for the Prismatic Platform.

  Enforces the MANDATORY SESSION DISCIPLINE PROTOCOL added to CLAUDE.md:
  - GitLab issue tracking requirement
  - Continuous commit discipline
  - Push to remote enforcement
  - Local testing verification
  - Hook enforcement (no --no-verify)
  - Guard rails activation

  ## Features

  - Pre-session validation (GitLab token, issue creation)
  - Commit tracking and push verification
  - Hook bypass detection and prevention
  - Session progress monitoring
  - Automatic session context preservation

  ## Integration

  This module integrates with:
  - Git hooks for enforcement
  - GitLab API for issue tracking
  - PrismaticClaude.SessionSync for context
  - Pre-commit orchestrator for validation

  """

  require Logger

  alias PrismaticDevtools.SessionDisciplineEnforcer.{
    GitlabIntegration,
    CommitTracker,
    HookEnforcement,
    SessionMonitor
  }

  @type session_config :: %{
    gitlab_token: String.t(),
    project_id: String.t(),
    session_title: String.t(),
    work_items: [String.t()],
    enforce_hooks: boolean(),
    require_push: boolean()
  }

  @type session_state :: %{
    session_id: String.t(),
    gitlab_issue_id: String.t() | nil,
    commits: [String.t()],
    pushed_commits: [String.t()],
    start_time: DateTime.t(),
    last_activity: DateTime.t(),
    violations: [String.t()]
  }

  @doc """
  Starts a new disciplined session with mandatory validations.

  ## Examples

      config = %{
        gitlab_token: System.get_env("GITLAB_TOKEN"),
        project_id: "korczis/prismatic-platform",
        session_title: "Implement feature X",
        work_items: ["Feature implementation", "Tests", "Documentation"],
        enforce_hooks: true,
        require_push: true
      }

      {:ok, session_state} = SessionDisciplineEnforcer.start_session(config)

  """
  @spec start_session(session_config()) :: {:ok, session_state()} | {:error, String.t()}
  def start_session(config) do
    Logger.info("🚀 Starting disciplined session: #{config.session_title}")

    with {:ok, gitlab_validation} <- validate_gitlab_config(config),
         {:ok, git_validation} <- validate_git_environment(),
         {:ok, issue_id} <- GitlabIntegration.create_session_issue(config),
         {:ok, session_state} <- initialize_session_state(config, issue_id) do

      Logger.info("✅ Session started successfully - Issue: #{issue_id}")
      {:ok, session_state}
    else
      {:error, reason} ->
        Logger.error("❌ Session start failed: #{reason}")
        {:error, reason}
    end
  end

  @doc """
  Records a commit during the session and enforces discipline rules.
  """
  @spec record_commit(session_state(), String.t()) :: {:ok, session_state()} | {:error, String.t()}
  def record_commit(session_state, commit_hash) do
    Logger.info("📝 Recording commit: #{commit_hash}")

    with {:ok, commit_validation} <- validate_commit(commit_hash),
         {:ok, updated_state} <- CommitTracker.add_commit(session_state, commit_hash),
         {:ok, _} <- enforce_push_requirement(updated_state) do

      Logger.info("✅ Commit recorded successfully")
      {:ok, updated_state}
    else
      {:error, reason} ->
        Logger.error("❌ Commit recording failed: #{reason}")
        add_violation(session_state, "Commit recording failed: #{reason}")
    end
  end

  @doc """
  Validates session compliance and generates report.
  """
  @spec validate_session_compliance(session_state()) :: {:ok, map()} | {:error, String.t()}
  def validate_session_compliance(session_state) do
    compliance_checks = %{
      gitlab_issue_exists: validate_gitlab_issue_exists(session_state),
      commits_pushed: validate_all_commits_pushed(session_state),
      hooks_not_bypassed: validate_hooks_not_bypassed(session_state),
      session_context_saved: validate_session_context_saved(session_state),
      violations_resolved: validate_no_violations(session_state)
    }

    passing_checks = compliance_checks |> Enum.filter(fn {_, result} -> result == :ok end) |> length()
    total_checks = map_size(compliance_checks)

    if passing_checks == total_checks do
      {:ok, %{
        compliance_score: 100,
        passing_checks: passing_checks,
        total_checks: total_checks,
        checks: compliance_checks
      }}
    else
      failing_checks =
        compliance_checks
        |> Enum.reject(fn {_, result} -> result == :ok end)
        |> Enum.map(fn {check, {:error, reason}} -> "#{check}: #{reason}" end)

      {:error, "Session compliance failed: #{Enum.join(failing_checks, ", ")}"}
    end
  end

  @doc """
  Ends the session with mandatory compliance validation.
  """
  @spec end_session(session_state()) :: {:ok, map()} | {:error, String.t()}
  def end_session(session_state) do
    Logger.info("🏁 Ending disciplined session")

    with {:ok, compliance_report} <- validate_session_compliance(session_state),
         {:ok, _} <- save_session_context(session_state),
         {:ok, _} <- GitlabIntegration.update_session_issue(session_state, :completed) do

      Logger.info("✅ Session ended successfully with #{compliance_report.compliance_score}% compliance")
      {:ok, compliance_report}
    else
      {:error, reason} ->
        Logger.error("❌ Session end failed: #{reason}")
        {:error, "Session end failed: #{reason}"}
    end
  end

  @doc """
  Monitors session and enforces discipline in real-time.
  """
  @spec monitor_session(session_state()) :: {:ok, session_state()} | {:error, String.t()}
  def monitor_session(session_state) do
    SessionMonitor.check_discipline_compliance(session_state)
  end

  # Private helper functions

  @spec validate_gitlab_config(session_config()) :: {:ok, :validated} | {:error, String.t()}
  defp validate_gitlab_config(config) do
    cond do
      is_nil(config.gitlab_token) or config.gitlab_token == "" ->
        {:error, "GitLab token required - set GITLAB_TOKEN environment variable"}

      is_nil(config.project_id) or config.project_id == "" ->
        {:error, "GitLab project ID required"}

      is_nil(config.session_title) or config.session_title == "" ->
        {:error, "Session title required"}

      true ->
        case GitlabIntegration.validate_token(config.gitlab_token, config.project_id) do
          {:ok, _} -> {:ok, :validated}
          {:error, reason} -> {:error, "GitLab validation failed: #{reason}"}
        end
    end
  end

  @spec validate_git_environment() :: {:ok, :validated} | {:error, String.t()}
  defp validate_git_environment do
    cond do
      not git_repository?() ->
        {:error, "Not in a git repository"}

      not hooks_installed?() ->
        {:error, "Required git hooks not installed"}

      has_uncommitted_changes?() ->
        {:error, "Uncommitted changes detected - commit or stash before starting session"}

      true ->
        {:ok, :validated}
    end
  end

  @spec initialize_session_state(session_config(), String.t()) :: {:ok, session_state()}
  defp initialize_session_state(config, issue_id) do
    session_state = %{
      session_id: generate_session_id(),
      gitlab_issue_id: issue_id,
      commits: [],
      pushed_commits: [],
      start_time: DateTime.utc_now(),
      last_activity: DateTime.utc_now(),
      violations: [],
      config: config
    }

    {:ok, session_state}
  end

  @spec validate_commit(String.t()) :: {:ok, :validated} | {:error, String.t()}
  defp validate_commit(commit_hash) do
    case System.cmd("git", ["rev-parse", "--verify", commit_hash]) do
      {_, 0} -> {:ok, :validated}
      {_, _} -> {:error, "Invalid commit hash: #{commit_hash}"}
    end
  end

  @spec enforce_push_requirement(session_state()) :: {:ok, :enforced} | {:error, String.t()}
  defp enforce_push_requirement(session_state) do
    if session_state.config.require_push do
      unpushed_commits = length(session_state.commits) - length(session_state.pushed_commits)

      if unpushed_commits > 2 do
        {:error, "Too many unpushed commits (#{unpushed_commits}). Push to remote immediately."}
      else
        {:ok, :enforced}
      end
    else
      {:ok, :enforced}
    end
  end

  @spec add_violation(session_state(), String.t()) :: {:error, String.t()}
  defp add_violation(session_state, violation) do
    updated_state = %{session_state | violations: [violation | session_state.violations]}
    Logger.warn("⚠️ Session violation: #{violation}")
    {:error, updated_state}
  end

  # Validation helpers

  @spec validate_gitlab_issue_exists(session_state()) :: :ok | {:error, String.t()}
  defp validate_gitlab_issue_exists(session_state) do
    if session_state.gitlab_issue_id do
      :ok
    else
      {:error, "No GitLab issue associated with session"}
    end
  end

  @spec validate_all_commits_pushed(session_state()) :: :ok | {:error, String.t()}
  defp validate_all_commits_pushed(session_state) do
    unpushed_count = length(session_state.commits) - length(session_state.pushed_commits)

    if unpushed_count == 0 do
      :ok
    else
      {:error, "#{unpushed_count} commits not pushed to remote"}
    end
  end

  @spec validate_hooks_not_bypassed(session_state()) :: :ok | {:error, String.t()}
  defp validate_hooks_not_bypassed(session_state) do
    case HookEnforcement.check_bypass_violations() do
      [] -> :ok
      violations -> {:error, "Hook bypasses detected: #{Enum.join(violations, ", ")}"}
    end
  end

  @spec validate_session_context_saved(session_state()) :: :ok | {:error, String.t()}
  defp validate_session_context_saved(session_state) do
    # Check if session context file exists and is recent
    context_file = ".claude/session-context/#{session_state.session_id}-session.md"

    if File.exists?(context_file) do
      :ok
    else
      {:error, "Session context not saved"}
    end
  end

  @spec validate_no_violations(session_state()) :: :ok | {:error, String.t()}
  defp validate_no_violations(session_state) do
    if Enum.empty?(session_state.violations) do
      :ok
    else
      {:error, "#{length(session_state.violations)} unresolved violations"}
    end
  end

  # Git helpers

  @spec git_repository?() :: boolean()
  defp git_repository? do
    case System.cmd("git", ["rev-parse", "--is-inside-work-tree"]) do
      {"true\n", 0} -> true
      _ -> false
    end
  end

  @spec hooks_installed?() :: boolean()
  defp hooks_installed? do
    required_hooks = ["pre-commit", "commit-msg", "pre-push"]

    Enum.all?(required_hooks, fn hook ->
      hook_path = ".git/hooks/#{hook}"
      File.exists?(hook_path) and File.stat!(hook_path).mode |> band(0o100) != 0
    end)
  end

  @spec has_uncommitted_changes?() :: boolean()
  defp has_uncommitted_changes? do
    case System.cmd("git", ["status", "--porcelain"]) do
      {"", 0} -> false
      {_, 0} -> true
      {_, _} -> true
    end
  end

  @spec generate_session_id() :: String.t()
  defp generate_session_id do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace([":", "-", "."], "")
    random_suffix = :rand.uniform(9999) |> Integer.to_string() |> String.pad_leading(4, "0")

    "session_#{timestamp}_#{random_suffix}"
  end

  @spec save_session_context(session_state()) :: {:ok, String.t()} | {:error, String.t()}
  defp save_session_context(session_state) do
    context_content = format_session_context(session_state)
    context_file = ".claude/session-context/#{session_state.session_id}-session.md"

    File.mkdir_p!(Path.dirname(context_file))

    case File.write(context_file, context_content) do
      :ok -> {:ok, context_file}
      {:error, reason} -> {:error, "Cannot save session context: #{inspect(reason)}"}
    end
  end

  @spec format_session_context(session_state()) :: String.t()
  defp format_session_context(session_state) do
    """
    # Session Context: #{session_state.session_id}

    **Start Time**: #{DateTime.to_iso8601(session_state.start_time)}
    **End Time**: #{DateTime.to_iso8601(DateTime.utc_now())}
    **GitLab Issue**: #{session_state.gitlab_issue_id}
    **Commits**: #{length(session_state.commits)}
    **Pushed Commits**: #{length(session_state.pushed_commits)}

    ## Work Items

    #{format_work_items(session_state.config.work_items)}

    ## Commits Made

    #{format_commits(session_state.commits)}

    ## Session Discipline Compliance

    - GitLab Issue: #{if session_state.gitlab_issue_id, do: "✅", else: "❌"}
    - All Commits Pushed: #{if length(session_state.commits) == length(session_state.pushed_commits), do: "✅", else: "❌"}
    - No Hook Bypasses: #{if Enum.empty?(session_state.violations), do: "✅", else: "❌"}

    ## Violations

    #{format_violations(session_state.violations)}

    ---

    *Generated by PrismaticDevtools.SessionDisciplineEnforcer*
    """
  end

  @spec format_work_items([String.t()]) :: String.t()
  defp format_work_items(work_items) do
    work_items
    |> Enum.map(&"- #{&1}")
    |> Enum.join("\n")
  end

  @spec format_commits([String.t()]) :: String.t()
  defp format_commits(commits) do
    if Enum.empty?(commits) do
      "No commits made during this session."
    else
      commits
      |> Enum.map(fn commit ->
        case System.cmd("git", ["log", "--oneline", "-1", commit]) do
          {line, 0} -> "- #{String.trim(line)}"
          _ -> "- #{commit}"
        end
      end)
      |> Enum.join("\n")
    end
  end

  @spec format_violations([String.t()]) :: String.t()
  defp format_violations(violations) do
    if Enum.empty?(violations) do
      "No violations detected. ✅"
    else
      violations
      |> Enum.map(&"- ❌ #{&1}")
      |> Enum.join("\n")
    end
  end
end