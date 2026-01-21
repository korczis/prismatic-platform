defmodule Prismatic.Autoevolve.IssueScanner do
  @moduledoc """
  GITLAB ISSUE SCANNER
  ===================

  Scans GitLab project for issues suitable for autonomous evolution processing.
  Implements intelligent filtering and preprocessing for autonomous decision making.

  ## Scanning Strategy

  1. **Fetch All Open Issues** from GitLab API
  2. **Filter by Labels** (enhancement, bug, autoevolve-eligible)
  3. **Exclude Complex Issues** (breaking changes, security, manual-only)
  4. **Enrich with Context** (related MRs, comments, complexity estimates)
  5. **Prepare for Scoring** (normalized data structure)

  ## Issue Classification

  **AUTONOMOUS-ELIGIBLE**:
  - Feature enhancements
  - Bug fixes (non-critical)
  - Documentation improvements
  - Test coverage improvements
  - Performance optimizations
  - Code quality improvements

  **MANUAL-ONLY** (excluded):
  - Security vulnerabilities
  - Breaking changes
  - Database migrations
  - Configuration changes
  - Human review required
  """

  require Logger
  alias Prismatic.Utils.GitLabClient

  @type issue :: %{
          id: integer(),
          iid: integer(),
          title: String.t(),
          description: String.t(),
          state: String.t(),
          labels: [String.t()],
          created_at: String.t(),
          updated_at: String.t(),
          author: map(),
          assignees: [map()],
          milestone: map() | nil,
          web_url: String.t(),
          # Enriched fields
          complexity: atom(),
          autonomous_eligible: boolean(),
          priority: atom(),
          estimated_effort: atom(),
          related_mrs: [map()],
          comment_count: integer(),
          context: map()
        }

  @type scan_options :: %{
          max_issues: integer(),
          include_assigned: boolean(),
          labels_filter: [String.t()],
          exclude_labels: [String.t()],
          min_age_days: integer(),
          max_age_days: integer()
        }

  # Default scanning options
  @default_scan_options %{
    max_issues: 50,
    # Skip assigned issues by default
    include_assigned: false,
    labels_filter: ["enhancement", "bug", "improvement", "optimization", "documentation"],
    exclude_labels: ["security", "breaking-change", "manual-only", "wontfix", "blocked"],
    # Don't process brand new issues
    min_age_days: 1,
    # Don't process very old issues
    max_age_days: 365
  }

  # Labels that make issues autonomous-eligible
  @autonomous_eligible_labels [
    "enhancement",
    "feature",
    "improvement",
    "optimization",
    "performance",
    "documentation",
    "tests",
    "code-quality",
    "refactor",
    "autoevolve-ready"
  ]

  # Labels that exclude issues from autonomous processing
  @manual_only_labels [
    "security",
    "breaking-change",
    "database",
    "migration",
    "configuration",
    "manual-only",
    "needs-discussion",
    "blocked",
    "wontfix",
    "invalid",
    "duplicate",
    "critical"
  ]

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Scans GitLab project for issues suitable for autonomous processing.

  ## Examples

      # Scan with default options
      {:ok, issues} = IssueScanner.scan_issues(%{
        token: "glpat-xxx",
        project_id: "korczis/prismatic-platform"
      })

      # Scan with custom options
      {:ok, issues} = IssueScanner.scan_issues(
        %{token: "glpat-xxx", project_id: "korczis/prismatic-platform"},
        %{max_issues: 20, include_assigned: true}
      )

      # Returns list of enriched issues ready for scoring
  """
  @spec scan_issues(map(), scan_options()) :: {:ok, [issue()]} | {:error, term()}
  def scan_issues(gitlab_config, scan_options \\ @default_scan_options) do
    Logger.info("Scanning GitLab issues for autonomous processing...")

    try do
      # Merge default and provided options
      options = Map.merge(@default_scan_options, scan_options)

      # Fetch raw issues from GitLab
      {:ok, raw_issues} = fetch_gitlab_issues(gitlab_config, options)

      raw_issues_count = Enum.count(raw_issues)
      Logger.debug("Fetched #{raw_issues_count} raw issues from GitLab")

      # Filter and enrich issues
      filtered_issues = filter_issues(raw_issues, options)
      Logger.debug("#{Enum.count(filtered_issues)} issues passed initial filtering")

      enriched_issues = enrich_issues(filtered_issues, gitlab_config)
      Logger.debug("Enriched #{Enum.count(enriched_issues)} issues with context")

      # Final autonomous eligibility check
      eligible_issues = Enum.filter(enriched_issues, & &1.autonomous_eligible)

      Logger.info(
        "Found #{Enum.count(eligible_issues)} issues eligible for autonomous processing"
      )

      {:ok, eligible_issues}
    rescue
      error ->
        Logger.error("Issue scanning failed: #{inspect(error)}")
        {:error, "Issue scanning failed: #{Exception.message(error)}"}
    end
  end

  @doc """
  Gets detailed information about a specific GitLab issue.
  """
  @spec get_issue_details(map(), integer()) :: {:ok, issue()} | {:error, term()}
  def get_issue_details(gitlab_config, issue_id) when is_integer(issue_id) do
    try do
      {:ok, raw_issue} = GitLabClient.get_issue(gitlab_config, issue_id)
      enriched_issue = enrich_single_issue(raw_issue, gitlab_config)

      {:ok, enriched_issue}
    rescue
      error ->
        Logger.error("Failed to get issue #{issue_id}: #{inspect(error)}")
        {:error, "Failed to get issue: #{Exception.message(error)}"}
    end
  end

  @doc """
  Updates GitLab issue with autonomous processing status.
  """
  @spec update_issue_status(map(), integer(), map()) :: {:ok, map()} | {:error, term()}
  def update_issue_status(gitlab_config, issue_id, update_data) do
    try do
      comment = create_status_comment(update_data)
      {:ok, comment_result} = GitLabClient.add_issue_comment(gitlab_config, issue_id, comment)

      # Add autonomous processing label if successful
      if update_data.status == :success do
        {:ok, _label_result} =
          GitLabClient.add_issue_labels(
            gitlab_config,
            issue_id,
            ["autoevolve-processed", "resolved-autonomously"]
          )
      end

      {:ok, comment_result}
    rescue
      error ->
        Logger.error("Failed to update issue #{issue_id}: #{inspect(error)}")
        {:error, "Failed to update issue: #{Exception.message(error)}"}
    end
  end

  # ============================================================================
  # GITLAB API INTEGRATION
  # ============================================================================

  defp fetch_gitlab_issues(gitlab_config, options) do
    GitLabClient.list_issues(gitlab_config, %{
      state: "opened",
      per_page: options.max_issues,
      order_by: "updated_at",
      sort: "desc",
      labels: Enum.join(options.labels_filter, ",")
    })
  end

  # ============================================================================
  # ISSUE FILTERING
  # ============================================================================

  defp filter_issues(raw_issues, options) do
    raw_issues
    |> filter_by_labels(options)
    |> filter_by_assignment(options)
    |> filter_by_age(options)
    |> filter_by_complexity()
  end

  defp filter_by_labels(issues, options) do
    Enum.filter(issues, fn issue ->
      labels = issue["labels"] || []
      label_names = Enum.map(labels, &(&1["name"] || &1))

      # Must have at least one eligible label
      has_eligible_label = Enum.any?(label_names, &(&1 in @autonomous_eligible_labels))

      # Must not have any manual-only labels
      has_manual_only_label = Enum.any?(label_names, &(&1 in @manual_only_labels))

      # Additional exclude labels from options
      has_excluded_label = Enum.any?(label_names, &(&1 in options.exclude_labels))

      has_eligible_label and not has_manual_only_label and not has_excluded_label
    end)
  end

  defp filter_by_assignment(issues, %{include_assigned: false}) do
    # Skip assigned issues unless explicitly requested
    Enum.filter(issues, fn issue ->
      assignees = issue["assignees"] || []
      Enum.empty?(assignees)
    end)
  end

  defp filter_by_assignment(issues, _options), do: issues

  defp filter_by_age(issues, options) do
    now = DateTime.utc_now()
    min_age_seconds = options.min_age_days * 24 * 60 * 60
    max_age_seconds = options.max_age_days * 24 * 60 * 60

    Enum.filter(issues, fn issue ->
      case DateTime.from_iso8601(issue["created_at"]) do
        {:ok, created_at, _offset} ->
          age_seconds = DateTime.diff(now, created_at, :second)
          age_seconds >= min_age_seconds and age_seconds <= max_age_seconds

        {:error, _reason} ->
          # Skip issues with invalid dates
          false
      end
    end)
  end

  defp filter_by_complexity(issues) do
    # Filter out overly complex issues that might require manual intervention
    Enum.filter(issues, fn issue ->
      complexity = estimate_complexity(issue)
      # Exclude :complex and :critical
      complexity in [:simple, :moderate]
    end)
  end

  # ============================================================================
  # ISSUE ENRICHMENT
  # ============================================================================

  defp enrich_issues(issues, gitlab_config) do
    # Process issues in parallel for performance
    Task.async_stream(
      issues,
      fn issue -> enrich_single_issue(issue, gitlab_config) end,
      max_concurrency: 5,
      timeout: 30_000
    )
    |> Enum.map(fn {:ok, enriched_issue} -> enriched_issue end)
  end

  defp enrich_single_issue(raw_issue, gitlab_config) do
    # Convert raw GitLab issue to enriched issue structure
    labels = extract_label_names(raw_issue["labels"] || [])
    complexity = estimate_complexity(raw_issue)
    priority = determine_priority(raw_issue)
    estimated_effort = estimate_effort(raw_issue, complexity)

    # Fetch additional context
    related_mrs = fetch_related_merge_requests(gitlab_config, raw_issue["id"])
    comment_count = get_comment_count(gitlab_config, raw_issue["id"])

    %{
      id: raw_issue["id"],
      iid: raw_issue["iid"],
      title: raw_issue["title"],
      description: raw_issue["description"] || "",
      state: raw_issue["state"],
      labels: labels,
      created_at: raw_issue["created_at"],
      updated_at: raw_issue["updated_at"],
      author: raw_issue["author"] || %{},
      assignees: raw_issue["assignees"] || [],
      milestone: raw_issue["milestone"],
      web_url: raw_issue["web_url"],

      # Enriched fields
      complexity: complexity,
      autonomous_eligible: is_autonomous_eligible(labels, complexity),
      priority: priority,
      estimated_effort: estimated_effort,
      related_mrs: related_mrs,
      comment_count: comment_count,
      context: %{
        has_detailed_description: String.length(raw_issue["description"] || "") > 100,
        has_recent_activity: is_recently_active(raw_issue),
        similar_issues_resolved: count_similar_resolved_issues(gitlab_config, raw_issue)
      }
    }
  end

  defp extract_label_names(labels) do
    Enum.map(labels, fn
      %{"name" => name} -> name
      label when is_binary(label) -> label
      _ -> nil
    end)
    |> Enum.filter(&(&1 != nil))
  end

  defp estimate_complexity(issue) do
    title = String.downcase(issue["title"] || "")
    description = String.downcase(issue["description"] || "")
    combined_text = title <> " " <> description

    # Complexity indicators
    complex_keywords = [
      "architecture",
      "refactor",
      "redesign",
      "rewrite",
      "major",
      "breaking",
      "database",
      "migration",
      "security",
      "authentication",
      "authorization",
      "performance",
      "optimization",
      "infrastructure",
      "deployment"
    ]

    moderate_keywords = [
      "enhance",
      "improve",
      "extend",
      "modify",
      "update",
      "change",
      "feature",
      "functionality",
      "component",
      "module",
      "integration"
    ]

    simple_keywords = [
      "fix",
      "bug",
      "typo",
      "documentation",
      "readme",
      "comment",
      "test",
      "spec",
      "cleanup",
      "format",
      "style"
    ]

    complex_count = Enum.count(complex_keywords, &String.contains?(combined_text, &1))
    moderate_count = Enum.count(moderate_keywords, &String.contains?(combined_text, &1))
    simple_count = Enum.count(simple_keywords, &String.contains?(combined_text, &1))

    # Length-based complexity
    text_length = String.length(combined_text)

    cond do
      complex_count >= 2 or text_length > 2000 -> :critical
      complex_count >= 1 or text_length > 1000 -> :complex
      moderate_count >= 2 or text_length > 500 -> :moderate
      simple_count >= 1 or text_length > 100 -> :simple
      true -> :simple
    end
  end

  defp determine_priority(issue) do
    labels = extract_label_names(issue["labels"] || [])

    cond do
      Enum.any?(labels, &String.contains?(&1, "urgent")) -> :urgent
      Enum.any?(labels, &String.contains?(&1, "high")) -> :high
      Enum.any?(labels, &String.contains?(&1, "low")) -> :low
      true -> :normal
    end
  end

  defp estimate_effort(issue, complexity) do
    # Base effort estimation on complexity and other factors
    base_effort =
      case complexity do
        # < 2 hours
        :simple -> :small
        # 2-8 hours
        :moderate -> :medium
        # 1-3 days
        :complex -> :large
        # > 3 days
        :critical -> :xlarge
      end

    # Adjust based on issue characteristics
    description_length = String.length(issue["description"] || "")
    labels = extract_label_names(issue["labels"] || [])

    adjustment =
      cond do
        # Documentation and tests are usually smaller
        Enum.any?(labels, &(&1 in ["documentation", "tests"])) -> -1
        # Features might be larger
        Enum.any?(labels, &(&1 in ["feature", "enhancement"])) -> +1
        # Very detailed description might indicate complexity
        description_length > 1000 -> +1
        true -> 0
      end

    effort_levels = [:xsmall, :small, :medium, :large, :xlarge]
    effort_levels_count = Enum.count(effort_levels)
    current_index = Enum.find_index(effort_levels, &(&1 == base_effort))
    new_index = max(0, min(effort_levels_count - 1, current_index + adjustment))

    Enum.at(effort_levels, new_index)
  end

  defp is_autonomous_eligible(labels, complexity) do
    # Must have eligible labels
    has_eligible_label = Enum.any?(labels, &(&1 in @autonomous_eligible_labels))

    # Must not have manual-only labels
    has_manual_only_label = Enum.any?(labels, &(&1 in @manual_only_labels))

    # Complexity must be reasonable for autonomous processing
    complexity_ok = complexity in [:simple, :moderate]

    has_eligible_label and not has_manual_only_label and complexity_ok
  end

  defp is_recently_active(issue) do
    case DateTime.from_iso8601(issue["updated_at"]) do
      {:ok, updated_at, _offset} ->
        days_since_update = DateTime.diff(DateTime.utc_now(), updated_at, :day)
        # Active within last 30 days
        days_since_update <= 30

      {:error, _reason} ->
        false
    end
  end

  # ============================================================================
  # ADDITIONAL CONTEXT FETCHING
  # ============================================================================

  defp fetch_related_merge_requests(gitlab_config, issue_id) do
    try do
      case GitLabClient.get_issue_related_merge_requests(gitlab_config, issue_id) do
        {:ok, mrs} -> mrs
        {:error, _reason} -> []
      end
    rescue
      # Gracefully handle API failures
      _error -> []
    end
  end

  defp get_comment_count(gitlab_config, issue_id) do
    try do
      case GitLabClient.get_issue_notes(gitlab_config, issue_id) do
        {:ok, notes} -> Enum.count(notes)
        {:error, _reason} -> 0
      end
    rescue
      # Gracefully handle API failures
      _error -> 0
    end
  end

  defp count_similar_resolved_issues(gitlab_config, issue) do
    try do
      # Search for resolved issues with similar titles
      title_words =
        issue["title"]
        |> String.downcase()
        |> String.split()
        # Skip short words
        |> Enum.filter(&(String.length(&1) > 3))

      if Enum.any?(title_words) do
        search_query = Enum.join(title_words, " ")

        case GitLabClient.search_issues(gitlab_config, %{
               search: search_query,
               state: "closed",
               per_page: 10
             }) do
          {:ok, similar_issues} -> Enum.count(similar_issues)
          {:error, _reason} -> 0
        end
      else
        0
      end
    rescue
      # Gracefully handle API failures
      _error -> 0
    end
  end

  # ============================================================================
  # STATUS UPDATE HELPERS
  # ============================================================================

  defp create_status_comment(update_data) do
    case update_data.status do
      :started ->
        """
        🤖 **Autonomous Evolution Engine**

        Started processing this issue:
        - **Estimated effort**: #{update_data.estimated_effort || "Unknown"}
        - **Complexity**: #{update_data.complexity || "Unknown"}
        - **Priority**: #{update_data.priority || "Normal"}

        Implementation in progress...
        """

      :success ->
        """
        🤖 **Autonomous Evolution Engine** ✅

        Successfully implemented and tested:
        #{format_implementation_details(update_data)}

        Issue resolved autonomously. Quality gates passed.
        """

      :failed ->
        """
        🤖 **Autonomous Evolution Engine** ❌

        Implementation failed:
        - **Error**: #{update_data.error || "Unknown error"}
        - **Reason**: #{update_data.reason || "No additional details"}

        Manual intervention required.
        """

      :rollback ->
        """
        🤖 **Autonomous Evolution Engine** ⚠️

        Implementation was rolled back:
        - **Reason**: #{update_data.reason || "Quality gate failure"}

        Changes reverted. Issue remains open for manual review.
        """
    end
  end

  defp format_implementation_details(update_data) do
    []
    |> maybe_add_detail(update_data.files_modified, fn files ->
      "- **Files modified**: #{Enum.count(files)}"
    end)
    |> maybe_add_detail(update_data.tests_added, fn tests ->
      "- **Tests added**: #{tests}"
    end)
    |> maybe_add_detail(update_data.implementation_time, fn time ->
      "- **Implementation time**: #{format_duration(time)}"
    end)
    |> maybe_add_detail(update_data.quality_score_improvement, fn score ->
      "- **Quality improvement**: +#{score}%"
    end)
    |> Enum.reverse()
    |> Enum.join("\n")
  end

  defp maybe_add_detail(details, nil, _formatter), do: details
  defp maybe_add_detail(details, value, formatter), do: [formatter.(value) | details]

  defp format_duration(ms) when is_integer(ms) do
    cond do
      ms < 60_000 -> "#{div(ms, 1000)}s"
      ms < 3_600_000 -> "#{div(ms, 60_000)}m #{div(rem(ms, 60_000), 1000)}s"
      true -> "#{div(ms, 3_600_000)}h #{div(rem(ms, 3_600_000), 60_000)}m"
    end
  end

  defp format_duration(_), do: "Unknown"
end
