defmodule Prismatic.Session.GitLabEnforcer do
  @moduledoc """
  MANDATORY GitLab Session Tracking Enforcer

  This module provides MANDATORY enforcement of GitLab issue creation and lifecycle
  management for EVERY Claude Code session without exception.

  AUTHORITY: COSMIC CLEARANCE - Ultimate Enforcement
  BYPASS: FORBIDDEN - No escape flags allowed
  """

  require Logger

  @gitlab_api_url "https://gitlab.com/api/v4"
  @project_id "korczis/prismatic-platform"

  defstruct [:session_id, :gitlab_issue_id, :issue_url, :created_at, :last_updated]

  @type t :: %__MODULE__{
          session_id: String.t(),
          gitlab_issue_id: integer(),
          issue_url: String.t(),
          created_at: DateTime.t(),
          last_updated: DateTime.t()
        }

  @doc """
  MANDATORY issue creation - cannot be bypassed

  Creates GitLab issue for session with automatic enforcement.
  If this fails, the session MUST be blocked.
  """
  def create_mandatory_issue(session_data) do
    Logger.info("[GitLabEnforcer] Creating MANDATORY GitLab issue for session #{session_data.id}")

    issue_data = %{
      title: generate_session_title(session_data),
      description: generate_session_description(session_data),
      labels: ["session-tracking", "mandatory", "automated", "archer-supreme"]
    }

    case create_gitlab_issue(issue_data) do
      {:ok, issue} ->
        enforcer = %__MODULE__{
          session_id: session_data.id,
          gitlab_issue_id: issue["id"],
          issue_url: issue["web_url"],
          created_at: DateTime.utc_now(),
          last_updated: DateTime.utc_now()
        }

        # Store association
        store_association(session_data.id, enforcer)

        # Add initial progress comment
        add_initial_comment(issue["id"], session_data)

        Logger.info("[GitLabEnforcer] ✅ MANDATORY issue created: #{issue["web_url"]}")
        {:ok, enforcer}

      {:error, reason} ->
        # CRITICAL: Session cannot proceed without issue
        Logger.error(
          "[GitLabEnforcer] ❌ MANDATORY GitLab issue creation failed: #{classify_gitlab_error(reason)}"
        )

        raise "MANDATORY GitLab issue creation failed: #{reason}. Session blocked."
    end
  end

  @doc """
  Add progress comment to GitLab issue (automatic)
  """
  def add_progress_comment(session_id, action, progress) do
    case get_enforcer_for_session(session_id) do
      {:ok, enforcer} ->
        comment = generate_progress_comment(action, progress)

        case add_gitlab_comment(enforcer.gitlab_issue_id, comment) do
          {:ok, _} ->
            Logger.info("[GitLabEnforcer] Progress comment added for session #{session_id}")
            {:ok, :comment_added}

          {:error, reason} ->
            Logger.error(
              "[GitLabEnforcer] Failed to add progress comment: #{classify_gitlab_error(reason)}"
            )

            {:error, reason}
        end

      {:error, reason} ->
        Logger.error("[GitLabEnforcer] No enforcer found for session #{session_id}: #{reason}")
        {:error, :no_enforcer}
    end
  end

  @doc """
  Complete session and close GitLab issue
  """
  def complete_session(session_id, summary) do
    case get_enforcer_for_session(session_id) do
      {:ok, enforcer} ->
        # Add final summary comment
        final_comment = generate_completion_comment(session_id, summary)
        add_gitlab_comment(enforcer.gitlab_issue_id, final_comment)

        # Close the issue
        close_gitlab_issue(enforcer.gitlab_issue_id, "Session completed successfully")

        # Archive the association
        archive_session_association(session_id)

        Logger.info("[GitLabEnforcer] ✅ Session #{session_id} completed and GitLab issue closed")
        {:ok, :session_completed}

      {:error, reason} ->
        Logger.error("[GitLabEnforcer] Cannot complete session #{session_id}: #{reason}")
        {:error, reason}
    end
  end

  # Private functions

  defp generate_session_title(session_data) do
    timestamp = DateTime.utc_now() |> DateTime.to_date() |> Date.to_string()
    "🔄 Session #{timestamp}: #{session_data.description || "Claude Code Session"}"
  end

  defp generate_session_description(session_data) do
    """
    # Claude Code Session Tracking

    **Session ID**: `#{session_data.id}`
    **Created**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Type**: Mandatory Session Tracking (ARCHER SUPREME)

    ## Initial Context
    #{session_data.initial_context || "No initial context provided"}

    ## Objectives
    #{session_data.objectives || "Session objectives to be determined"}

    ## Progress Tracking
    This issue will be automatically updated with real-time progress comments throughout the session.

    - [ ] Session Started (0%)
    - [ ] Initial Setup (10-20%)
    - [ ] Core Tasks (20-80%)
    - [ ] Quality Validation (80-90%)
    - [ ] Session Completion (100%)

    ---
    **Authority**: COSMIC CLEARANCE - Mandatory Session Tracking
    **Enforcement**: ABSOLUTE - Cannot Be Bypassed
    """
  end

  defp generate_progress_comment(action, progress) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

    """
    ## 🔄 Progress Update: #{action}

    **Time**: #{timestamp}
    **Progress**: #{progress.percentage || 0}% complete
    **Action**: #{action}
    **Status**: #{progress.status || :in_progress}

    #{if progress.files_modified && !Enum.empty?(progress.files_modified) do
      "**Files Modified**: #{Enum.join(progress.files_modified, ", ")}"
    else
      ""
    end}

    #{if progress.quality_gates do
      "**Quality Gates**: #{progress.quality_gates}"
    else
      ""
    end}

    #{if progress.notes do
      "**Notes**: #{progress.notes}"
    else
      ""
    end}
    """
  end

  defp generate_completion_comment(session_id, summary) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

    """
    ## ✅ Session Completion Summary

    **Session ID**: `#{session_id}`
    **Completed**: #{timestamp}
    **Final Status**: COMPLETED

    ## Summary
    #{summary.description || "Session completed successfully"}

    ## Deliverables
    #{if summary.deliverables && !Enum.empty?(summary.deliverables) do
      summary.deliverables |> Enum.map(&"- #{&1}") |> Enum.join("\n")
    else
      "No specific deliverables documented"
    end}

    ## Quality Status
    - **Compilation**: #{summary.compilation_status || "Not checked"}
    - **Tests**: #{summary.test_status || "Not checked"}
    - **Quality Gates**: #{summary.quality_status || "Not checked"}

    ## Next Steps
    #{if summary.next_steps && !Enum.empty?(summary.next_steps) do
      summary.next_steps |> Enum.map(&"- #{&1}") |> Enum.join("\n")
    else
      "No specific next steps documented"
    end}

    ---
    **Session successfully completed and tracked via mandatory GitLab integration.**
    """
  end

  defp create_gitlab_issue(issue_data) do
    token = get_gitlab_token()
    url = "#{@gitlab_api_url}/projects/#{URI.encode(@project_id, &URI.char_unreserved?/1)}/issues"

    headers = [
      {"PRIVATE-TOKEN", token},
      {"Content-Type", "application/json"}
    ]

    # Strip ANSI codes from all string values before sending to GitLab
    sanitized_data = sanitize_gitlab_payload(issue_data)

    case Req.post(url, json: sanitized_data, headers: headers) do
      {:ok, %{status: 201, body: issue}} ->
        {:ok, issue}

      {:ok, %{status: status, body: _body}} ->
        {:error, "HTTP #{status}"}

      {:error, _reason} ->
        {:error, "request_failed"}
    end
  end

  defp add_gitlab_comment(issue_id, comment) do
    token = get_gitlab_token()

    url =
      "#{@gitlab_api_url}/projects/#{URI.encode(@project_id, &URI.char_unreserved?/1)}/issues/#{issue_id}/notes"

    headers = [
      {"PRIVATE-TOKEN", token},
      {"Content-Type", "application/json"}
    ]

    comment_data = %{body: strip_ansi(comment)}

    case Req.post(url, json: comment_data, headers: headers) do
      {:ok, %{status: 201, body: note}} ->
        {:ok, note}

      {:ok, %{status: status, body: _body}} ->
        {:error, "HTTP #{status}"}

      {:error, _reason} ->
        {:error, "request_failed"}
    end
  end

  defp close_gitlab_issue(issue_id, close_note) do
    token = get_gitlab_token()

    url =
      "#{@gitlab_api_url}/projects/#{URI.encode(@project_id, &URI.char_unreserved?/1)}/issues/#{issue_id}"

    headers = [
      {"PRIVATE-TOKEN", token},
      {"Content-Type", "application/json"}
    ]

    update_data = %{
      state_event: "close",
      description: close_note
    }

    case Req.put(url, json: update_data, headers: headers) do
      {:ok, %{status: 200, body: issue}} ->
        {:ok, issue}

      {:ok, %{status: status, body: _body}} ->
        {:error, "HTTP #{status}"}

      {:error, _reason} ->
        {:error, "request_failed"}
    end
  end

  defp add_initial_comment(issue_id, session_data) do
    initial_comment = """
    ## 🚀 Session Started

    **Time**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Session ID**: `#{session_data.id}`
    **Progress**: 0% complete

    Session tracking initiated. This issue will be automatically updated with progress throughout the session.

    **Initial Setup**:
    - [x] GitLab issue created
    - [x] Session association stored
    - [x] Real-time tracking activated

    Ready for session execution...
    """

    add_gitlab_comment(issue_id, initial_comment)
  end

  defp store_association(session_id, enforcer) do
    # Store in ETS table for fast lookup
    table_name = :mandatory_session_tracking

    # Ensure table exists
    case :ets.info(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table])

      _ ->
        :ok
    end

    :ets.insert(table_name, {session_id, enforcer})
  end

  defp get_enforcer_for_session(session_id) do
    table_name = :mandatory_session_tracking

    case :ets.lookup(table_name, session_id) do
      [{^session_id, enforcer}] ->
        {:ok, enforcer}

      [] ->
        {:error, :not_found}
    end
  end

  defp archive_session_association(session_id) do
    table_name = :mandatory_session_tracking
    :ets.delete(table_name, session_id)
  end

  defp get_gitlab_token do
    case System.get_env("GITLAB_TOKEN") do
      nil ->
        raise "GITLAB_TOKEN environment variable not set. Mandatory session tracking requires GitLab API access."

      token ->
        token
    end
  end

  # ANSI escape code pattern for stripping from GitLab payloads
  @ansi_regex ~r/(\x1b\[[0-9;]*[mGKHJF]|\[38;2;\d{1,3};\d{1,3};\d{1,3}m|\[0m|\[1m|\[\d{1,3}m)/

  defp strip_ansi(text) when is_binary(text) do
    text
    |> String.replace(@ansi_regex, "")
    |> String.replace(~r/\x1b/, "")
  end

  defp strip_ansi(text), do: text

  defp sanitize_gitlab_payload(data) when is_map(data) do
    Map.new(data, fn
      {key, value} when is_binary(value) -> {key, strip_ansi(value)}
      {key, values} when is_list(values) -> {key, Enum.map(values, &sanitize_value/1)}
      {key, value} when is_map(value) -> {key, sanitize_gitlab_payload(value)}
      other -> other
    end)
  end

  defp sanitize_value(value) when is_binary(value), do: strip_ansi(value)
  defp sanitize_value(value), do: value

  defp classify_gitlab_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_gitlab_error(reason) when is_binary(reason), do: reason
  defp classify_gitlab_error(_reason), do: "unknown_gitlab_error"
end
