defmodule Prismatic.Auto.Picker do
  @moduledoc """
  GitLab issue fetcher and ranker for the Auto development loop.

  Fetches open issues from GitLab API, filters by eligibility criteria,
  sorts by priority (critical > high > medium > low), and returns
  ranked WorkItems ready for autonomous processing.

  ## Priority Label Mapping

  Uses the standard GitLab scoped label convention:
  - `priority::critical` -> :critical (P0)
  - `priority::high` -> :high (P1)
  - `priority::medium` -> :medium (P2)
  - `priority::low` -> :low (P3)

  ## Eligibility Criteria

  Issues are eligible if they:
  - Have state "opened"
  - Have at least one eligible label (enhancement, bug, feature, etc.)
  - Do NOT have any exclusion labels (security, breaking-change, blocked, etc.)
  - Are not assigned (unless `include_assigned: true`)

  ## Usage

      config = %{token: System.get_env("GITLAB_TOKEN"), project_id: "korczis/prismatic-platform"}
      {:ok, items} = Picker.fetch_and_rank(config)
      # => [%WorkItem{priority: :critical, ...}, %WorkItem{priority: :high, ...}, ...]
  """

  require Logger

  alias Prismatic.Auto.WorkItem
  alias Prismatic.Utils.GitLabClient

  @priority_label_map %{
    "priority::critical" => :critical,
    "priority::high" => :high,
    "priority::medium" => :medium,
    "priority::low" => :low
  }

  @eligible_labels [
    "enhancement",
    "bug",
    "feature",
    "improvement",
    "optimization",
    "documentation",
    "tests",
    "code-quality",
    "refactor",
    "autoevolve-ready",
    "auto-eligible",
    "type::enhancement",
    "type::bug",
    "type::feature",
    "type::improvement"
  ]

  @excluded_labels [
    "security",
    "breaking-change",
    "manual-only",
    "wontfix",
    "blocked",
    "needs-discussion",
    "critical",
    "database",
    "migration"
  ]

  @default_options %{
    max_issues: 20,
    include_assigned: false,
    state: "opened"
  }

  @doc """
  Fetches issues from GitLab, filters for eligibility, and returns ranked WorkItems.

  ## Options

  - `:max_issues` - Maximum issues to fetch (default: 20)
  - `:include_assigned` - Include assigned issues (default: false)
  - `:state` - Issue state filter (default: "opened")
  - `:labels` - Additional label filter (optional)

  ## Examples

      iex> config = %{token: System.get_env("GITLAB_TOKEN"), project_id: "korczis/prismatic-platform"}
      iex> {:ok, items} = Prismatic.Auto.Picker.fetch_and_rank(config)
      iex> is_list(items)
      true
  """
  @spec fetch_and_rank(map(), map()) :: {:ok, [WorkItem.t()]} | {:error, term()}
  def fetch_and_rank(config, opts \\ %{}) do
    options = Map.merge(@default_options, opts)

    with {:ok, issues} <- fetch_issues(config, options) do
      items =
        issues
        |> filter_eligible(options)
        |> Enum.map(&to_work_item/1)
        |> sort_by_priority()
        |> Enum.take(options.max_issues)

      Logger.info("[Auto.Picker] Fetched #{length(items)} eligible issues from GitLab")
      {:ok, items}
    end
  end

  @doc """
  Determines the priority of an issue from its GitLab labels.

  ## Examples

      iex> Prismatic.Auto.Picker.extract_priority(["priority::critical", "type::bug"])
      :critical

      iex> Prismatic.Auto.Picker.extract_priority(["type::bug"])
      :medium
  """
  @spec extract_priority([String.t()]) :: WorkItem.priority()
  def extract_priority(labels) when is_list(labels) do
    labels
    |> Enum.find_value(:medium, fn label ->
      Map.get(@priority_label_map, label)
    end)
  end

  @doc """
  Checks if an issue is eligible for autonomous processing.

  ## Examples

      iex> issue = %{"labels" => [%{"name" => "enhancement"}], "assignees" => []}
      iex> Prismatic.Auto.Picker.eligible?(issue)
      true

      iex> issue = %{"labels" => [%{"name" => "security"}], "assignees" => []}
      iex> Prismatic.Auto.Picker.eligible?(issue)
      false
  """
  @spec eligible?(map(), map()) :: boolean()
  def eligible?(issue, opts \\ %{}) do
    labels = extract_label_names(issue)
    assignees = Map.get(issue, "assignees", [])

    has_eligible = Enum.any?(labels, &(&1 in @eligible_labels))
    has_excluded = Enum.any?(labels, &(&1 in @excluded_labels))
    unassigned = assignees == [] or Map.get(opts, :include_assigned, false)

    has_eligible and not has_excluded and unassigned
  end

  # Private helpers

  defp fetch_issues(config, options) do
    params = %{
      state: options.state,
      per_page: min(options.max_issues * 3, 100),
      order_by: "priority",
      sort: "asc"
    }

    params =
      case Map.get(options, :labels) do
        nil -> params
        labels when is_binary(labels) -> Map.put(params, :labels, labels)
        _ -> params
      end

    GitLabClient.list_issues(config, params)
  end

  defp filter_eligible(issues, options) do
    Enum.filter(issues, &eligible?(&1, options))
  end

  defp to_work_item(issue) do
    labels = extract_label_names(issue)

    WorkItem.new(%{
      gitlab_iid: Map.get(issue, "iid"),
      gitlab_url: Map.get(issue, "web_url"),
      title: Map.get(issue, "title", "Untitled"),
      description: Map.get(issue, "description"),
      priority: extract_priority(labels),
      labels: labels,
      assignee: extract_assignee(issue)
    })
  end

  defp extract_label_names(issue) do
    issue
    |> Map.get("labels", [])
    |> Enum.map(fn
      %{"name" => name} -> name
      name when is_binary(name) -> name
      _ -> ""
    end)
  end

  defp extract_assignee(issue) do
    case Map.get(issue, "assignees", []) do
      [%{"username" => username} | _] -> username
      _ -> nil
    end
  end

  defp sort_by_priority(items) do
    Enum.sort(items, fn a, b ->
      WorkItem.compare_priority(a, b) == :lt
    end)
  end
end
