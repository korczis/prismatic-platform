defmodule Prismatic.Issues.ChatGPTGitLabBridge do
  @moduledoc """
  Bridge module connecting ChatGPT consultation outcomes with GitLab issue management.

  This module enables bi-directional integration between ChatGPT consultations
  and GitLab project management, automatically creating issues from AI insights
  and tracking consultation sessions in GitLab.

  ## Features

  - **Automatic Issue Creation**: Extract action items from ChatGPT consultations
    and create corresponding GitLab issues
  - **Session Tracking**: Create GitLab issues to track consultation sessions
  - **Bi-directional Sync**: Link consultation outcomes to GitLab milestones
  - **Action Item Extraction**: Parse ChatGPT responses for actionable items
  - **Priority Mapping**: Map ChatGPT recommendations to GitLab priority labels

  ## Usage

      # Create issue from consultation outcome
      {:ok, issue} = ChatGPTGitLabBridge.create_issue_from_consultation(consultation_result)

      # Extract and create multiple issues from action items
      {:ok, issues} = ChatGPTGitLabBridge.process_action_items(consultation_result)

      # Track consultation session in GitLab
      {:ok, session_issue} = ChatGPTGitLabBridge.create_session_tracker(session)

  ## Configuration

      config :prismatic, Prismatic.Issues.ChatGPTGitLabBridge,
        auto_create_issues: true,
        default_labels: ["ai-generated", "chatgpt-consultation"],
        session_tracking: true
  """

  require Logger

  alias Prismatic.Issues.Adapters.GitLab, as: GitLabAdapter

  @default_labels ["ai-generated", "chatgpt-consultation"]
  @action_item_patterns [
    ~r/(?:TODO|FIXME|ACTION|TASK):\s*(.+)/i,
    ~r/\[\s*\]\s+(.+)/,
    ~r/(?:should|must|need to|implement|add|create|fix|update|refactor)\s+(.+)/i,
    ~r/(?:^|\n)\s*[-*]\s+(.+?)(?:\n|$)/
  ]

  @priority_keywords %{
    p0: ["critical", "urgent", "blocker", "immediately", "asap", "breaking"],
    p1: ["high priority", "important", "soon", "major"],
    p2: ["medium", "moderate", "should", "recommended"],
    p3: ["low priority", "nice to have", "eventually", "minor"]
  }

  @type_keywords %{
    bug: ["fix", "bug", "error", "broken", "issue", "problem"],
    feature: ["implement", "add", "new feature", "create", "build"],
    enhancement: ["improve", "optimize", "enhance", "upgrade", "refactor"],
    documentation: ["document", "docs", "readme", "guide", "explain"],
    testing: ["test", "spec", "coverage", "validation"]
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Process a complete ChatGPT consultation result and create GitLab issues.

  This is the main entry point for the bridge. It:
  1. Extracts action items from the consultation
  2. Classifies each action item by type and priority
  3. Creates GitLab issues for each item
  4. Creates a session tracking issue linking all related issues

  ## Options

    * `:auto_create` - Create issues automatically (default: true)
    * `:session_tracking` - Create session tracker issue (default: true)
    * `:labels` - Additional labels to apply (default: ["ai-generated", "chatgpt-consultation"])
    * `:milestone` - GitLab milestone to assign issues to
    * `:assignee` - Username to assign issues to

  ## Examples

      {:ok, result} = ChatGPTGitLabBridge.process_consultation(consultation, [
        labels: ["sprint-1"],
        milestone: "v1.0.0"
      ])
  """
  @spec process_consultation(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def process_consultation(consultation_result, opts \\ []) do
    auto_create = Keyword.get(opts, :auto_create, true)
    session_tracking = Keyword.get(opts, :session_tracking, true)

    with {:ok, action_items} <- extract_action_items(consultation_result),
         {:ok, classified_items} <- classify_action_items(action_items),
         {:ok, issues} <- maybe_create_issues(classified_items, auto_create, opts),
         {:ok, session_issue} <-
           maybe_create_session_tracker(consultation_result, issues, session_tracking, opts) do
      result = %{
        action_items_found: Enum.count(action_items),
        issues_created: Enum.count(issues),
        session_issue: session_issue,
        issues: issues,
        consultation_id: Map.get(consultation_result, :id)
      }

      Logger.info(
        "[ChatGPT→GitLab] Processed consultation: #{result.action_items_found} items, #{result.issues_created} issues created"
      )

      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("[ChatGPT→GitLab] Failed to process consultation: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Extract action items from a ChatGPT consultation result.

  Parses the consultation output to find actionable items using
  pattern matching and NLP-like heuristics.

  ## Examples

      {:ok, items} = ChatGPTGitLabBridge.extract_action_items(%{
        response: "You should implement caching. TODO: Add Redis support."
      })
  """
  @spec extract_action_items(map()) :: {:ok, list(map())} | {:error, term()}
  def extract_action_items(consultation_result) do
    content = extract_content(consultation_result)

    action_items =
      @action_item_patterns
      |> Enum.flat_map(fn pattern ->
        Regex.scan(pattern, content, capture: :all_but_first)
        |> List.flatten()
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(String.length(&1) > 10 and String.length(&1) < 500))
      end)
      |> Enum.uniq()
      |> Enum.map(fn item ->
        %{
          title: truncate_title(item),
          description: item,
          source: :chatgpt_consultation,
          extracted_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)

    {:ok, action_items}
  end

  @doc """
  Classify action items by type and priority.

  Analyzes the content of each action item to determine:
  - Type: bug, feature, enhancement, documentation, testing
  - Priority: p0 (critical), p1 (high), p2 (medium), p3 (low)
  """
  @spec classify_action_items(list(map())) :: {:ok, list(map())} | {:error, term()}
  def classify_action_items(action_items) do
    classified =
      Enum.map(action_items, fn item ->
        item_type = detect_type(item.description)

        item
        |> Map.put(:type, item_type)
        |> Map.put(:priority, detect_priority(item.description))
        |> Map.put(:labels, build_labels_with_type(item_type))
      end)

    {:ok, classified}
  end

  @doc """
  Create a single GitLab issue from a classified action item.

  ## Options

    * `:labels` - Additional labels to apply
    * `:milestone` - Milestone to assign
    * `:assignee` - Username to assign
  """
  @spec create_issue_from_action_item(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def create_issue_from_action_item(action_item, opts \\ []) do
    additional_labels = Keyword.get(opts, :labels, [])

    issue = %{
      id: generate_issue_id(),
      title: action_item.title,
      description: build_issue_description(action_item),
      priority: action_item.priority,
      status: :todo,
      labels: action_item.labels ++ additional_labels,
      assignee: Keyword.get(opts, :assignee),
      milestone: Keyword.get(opts, :milestone),
      metadata: %{
        source: :chatgpt_consultation,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        action_item: action_item
      }
    }

    case GitLabAdapter.create(issue, opts) do
      {:ok, external_info} ->
        merged_issue = Map.merge(issue, external_info)

        Logger.info(
          "[ChatGPT→GitLab] Created issue ##{external_info.external_id}: #{issue.title}"
        )

        {:ok, merged_issue}

      {:error, reason} = error ->
        Logger.warning("[ChatGPT→GitLab] Failed to create issue: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Create a session tracking issue that links to all issues created from a consultation.

  The session tracker provides:
  - Overview of the consultation session
  - Links to all created issues
  - Summary of action items and recommendations
  """
  @spec create_session_tracker(map(), list(map()), keyword()) :: {:ok, map()} | {:error, term()}
  def create_session_tracker(consultation_result, created_issues, opts \\ []) do
    session_id = Map.get(consultation_result, :session_id, generate_session_id())
    consultation_type = Map.get(consultation_result, :type, "general")
    question = Map.get(consultation_result, :question, "ChatGPT Consultation")

    issue = %{
      id: generate_issue_id(),
      title: "[Session] #{consultation_type}: #{truncate_title(question)}",
      description: build_session_description(consultation_result, created_issues),
      priority: :p2,
      status: :todo,
      labels: @default_labels ++ ["session-tracker", "type::#{consultation_type}"],
      assignee: Keyword.get(opts, :assignee),
      milestone: Keyword.get(opts, :milestone),
      metadata: %{
        session_id: session_id,
        consultation_type: consultation_type,
        issues_created: Enum.count(created_issues),
        issue_ids: Enum.map(created_issues, & &1.external_id),
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    case GitLabAdapter.create(issue, opts) do
      {:ok, external_info} ->
        merged_issue = Map.merge(issue, external_info)
        Logger.info("[ChatGPT→GitLab] Created session tracker ##{external_info.external_id}")
        {:ok, merged_issue}

      {:error, reason} = error ->
        Logger.warning("[ChatGPT→GitLab] Failed to create session tracker: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Add a comment to an existing GitLab issue with ChatGPT insights.

  Useful for updating existing issues with new AI recommendations.
  """
  @spec add_consultation_comment(map() | String.t(), String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def add_consultation_comment(issue_or_id, comment_content, opts \\ []) do
    issue =
      case issue_or_id do
        %{external_id: _} = issue -> issue
        id when is_binary(id) -> %{external_id: id}
      end

    formatted_comment = """
    ## ChatGPT Consultation Insight

    #{comment_content}

    ---
    *Generated by ChatGPT Integration - #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}*
    """

    GitLabAdapter.add_comment(issue, formatted_comment, opts)
  end

  @doc """
  Sync consultation outcomes with existing GitLab milestones.

  Creates issues under the appropriate milestone based on the consultation context.
  """
  @spec sync_with_milestone(map(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def sync_with_milestone(consultation_result, milestone_title, opts \\ []) do
    opts_with_milestone = Keyword.put(opts, :milestone, milestone_title)
    process_consultation(consultation_result, opts_with_milestone)
  end

  @doc """
  Get configuration for the bridge.
  """
  @spec get_config() :: map()
  def get_config do
    app_config = Application.get_env(:prismatic, __MODULE__, [])

    %{
      auto_create_issues: Keyword.get(app_config, :auto_create_issues, true),
      default_labels: Keyword.get(app_config, :default_labels, @default_labels),
      session_tracking: Keyword.get(app_config, :session_tracking, true),
      priority_keywords: @priority_keywords,
      type_keywords: @type_keywords
    }
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp extract_content(consultation_result) do
    cond do
      Map.has_key?(consultation_result, :response) ->
        consultation_result.response

      Map.has_key?(consultation_result, :content) ->
        consultation_result.content

      Map.has_key?(consultation_result, :message) ->
        consultation_result.message

      Map.has_key?(consultation_result, :insights) ->
        Enum.join(consultation_result.insights, "\n")

      Map.has_key?(consultation_result, :action_items) and
          is_list(Map.get(consultation_result, :action_items)) ->
        Enum.join(consultation_result.action_items, "\n")

      is_binary(consultation_result) ->
        consultation_result

      true ->
        inspect(consultation_result)
    end
  end

  defp detect_type(content) do
    content_lower = String.downcase(content)

    Enum.find_value(@type_keywords, :enhancement, fn {type, keywords} ->
      if Enum.any?(keywords, &String.contains?(content_lower, &1)) do
        type
      end
    end)
  end

  defp detect_priority(content) do
    content_lower = String.downcase(content)

    Enum.find_value(@priority_keywords, :p2, fn {priority, keywords} ->
      if Enum.any?(keywords, &String.contains?(content_lower, &1)) do
        priority
      end
    end)
  end

  defp build_labels_with_type(item_type) do
    type_label = "type::#{item_type}"
    @default_labels ++ [type_label]
  end

  defp truncate_title(text) do
    text
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> String.slice(0, 100)
    |> then(fn title ->
      if String.length(text) > 100, do: title <> "...", else: title
    end)
  end

  defp build_issue_description(action_item) do
    """
    ## Description

    #{action_item.description}

    ## Context

    - **Source**: ChatGPT Consultation
    - **Type**: #{action_item.type}
    - **Priority**: #{action_item.priority}
    - **Extracted**: #{action_item.extracted_at |> DateTime.to_string()}

    ## Action Required

    Please review this AI-generated action item and take appropriate action.

    ---
    *This issue was automatically created from a ChatGPT consultation session.*
    """
  end

  defp build_session_description(consultation_result, created_issues) do
    question = Map.get(consultation_result, :question, "N/A")
    consultation_type = Map.get(consultation_result, :type, "general")
    session_id = Map.get(consultation_result, :session_id, "N/A")

    issue_links =
      case created_issues do
        [] ->
          "*No issues created*"

        issues ->
          issues
          |> Enum.map(fn issue ->
            "- ##{issue.external_id}: #{issue.title}"
          end)
          |> Enum.join("\n")
      end

    summary = extract_summary(consultation_result)

    """
    ## ChatGPT Consultation Session

    **Session ID**: `#{session_id}`
    **Type**: #{consultation_type}
    **Date**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}

    ### Question/Topic

    #{question}

    ### Summary

    #{summary}

    ### Created Issues (#{Enum.count(created_issues)})

    #{issue_links}

    ### Metadata

    - **Action Items Extracted**: #{Enum.count(created_issues)}
    - **Auto-Generated**: Yes
    - **Integration**: ChatGPT → GitLab Bridge

    ---
    *This session tracker was automatically created by the ChatGPT-GitLab integration.*
    """
  end

  defp extract_summary(consultation_result) do
    cond do
      Map.has_key?(consultation_result, :summary) ->
        consultation_result.summary

      Map.has_key?(consultation_result, :response) ->
        consultation_result.response
        |> String.slice(0, 500)
        |> then(fn text ->
          if String.length(Map.get(consultation_result, :response, "")) > 500 do
            text <> "..."
          else
            text
          end
        end)

      true ->
        "*No summary available*"
    end
  end

  defp maybe_create_issues(_items, false, _opts), do: {:ok, []}
  defp maybe_create_issues([], _auto_create, _opts), do: {:ok, []}

  defp maybe_create_issues(items, true, opts) do
    results =
      Enum.map(items, fn item ->
        case create_issue_from_action_item(item, opts) do
          {:ok, issue} -> {:ok, issue}
          {:error, _reason} -> nil
        end
      end)
      |> Enum.filter(&(&1 != nil))
      |> Enum.map(fn {:ok, issue} -> issue end)

    {:ok, results}
  end

  defp maybe_create_session_tracker(_consultation, _issues, false, _opts), do: {:ok, nil}

  defp maybe_create_session_tracker(consultation, issues, true, opts) do
    create_session_tracker(consultation, issues, opts)
  end

  defp generate_issue_id do
    "chatgpt-#{:erlang.system_time(:millisecond)}-#{:rand.uniform(9999)}"
  end

  defp generate_session_id do
    "session-#{Date.utc_today() |> Date.to_string()}-#{:rand.uniform(9999)}"
  end
end
