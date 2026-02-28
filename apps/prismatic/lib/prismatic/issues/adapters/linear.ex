defmodule Prismatic.Issues.Adapters.Linear do
  @moduledoc """
  Linear Issues adapter for bidirectional synchronization.

  ## Overview

  Synchronizes issues with Linear:

  - **Create** issues on Linear from local issues
  - **Update** issue status, labels, assignees
  - **Sync** comments bidirectionally
  - **Link** related issues
  - **Close** issues when completed

  ## Configuration

      config :prismatic, Prismatic.Issues.Adapters.Linear,
        api_key: System.get_env("LINEAR_API_KEY"),
        team_id: "TEAM_ID",
        label_mapping: %{
          architecture: "label-uuid-1",
          implementation: "label-uuid-2",
          testing: "label-uuid-3"
        }

  ## Usage

      # Sync all issues to Linear
      {:ok, results} = Linear.sync(issues)

      # Create single issue
      {:ok, linear_issue} = Linear.create(issue)

      # Update existing issue
      {:ok, updated} = Linear.update(issue)

      # Close issue
      {:ok, closed} = Linear.close(issue)
  """

  require Logger

  @behaviour Prismatic.Issues.Adapters.Behaviour

  @api_url "https://api.linear.app/graphql"

  # Priority mapping (Linear uses 0-4, 0 = no priority, 1 = urgent, 4 = low)
  @priority_mapping %{
    # Urgent
    p0: 1,
    # High
    p1: 2,
    # Medium
    p2: 3,
    # Low
    p3: 4
  }

  @impl true
  def sync(issues, opts \\ []) when is_list(issues) do
    config = get_config(opts)

    results =
      issues
      |> Enum.map(&sync_issue(&1, config))
      |> Enum.reduce(%{created: 0, updated: 0, closed: 0, errors: []}, fn
        {:created, _}, acc -> %{acc | created: acc.created + 1}
        {:updated, _}, acc -> %{acc | updated: acc.updated + 1}
        {:closed, _}, acc -> %{acc | closed: acc.closed + 1}
        {:error, error}, acc -> %{acc | errors: [error | acc.errors]}
      end)

    Logger.info(
      "[Linear] Sync complete: #{results.created} created, #{results.updated} updated, #{results.closed} closed"
    )

    {:ok, results}
  end

  @impl true
  def create(issue, opts \\ []) do
    config = get_config(opts)

    mutation = """
    mutation CreateIssue($input: IssueCreateInput!) {
      issueCreate(input: $input) {
        success
        issue {
          id
          identifier
          url
        }
      }
    }
    """

    variables = %{
      input: %{
        teamId: config.team_id,
        title: build_title(issue),
        description: build_description(issue),
        priority: Map.get(@priority_mapping, issue.priority, 3),
        labelIds: build_label_ids(issue, config)
      }
    }

    case graphql_request(mutation, variables, config) do
      {:ok, %{"data" => %{"issueCreate" => %{"success" => true, "issue" => linear_issue}}}} ->
        Logger.info("[Linear] Created issue #{linear_issue["identifier"]}: #{issue.title}")

        {:ok,
         %{
           external_id: linear_issue["id"],
           external_url: linear_issue["url"],
           external_system: :linear,
           metadata: %{identifier: linear_issue["identifier"]}
         }}

      {:ok, %{"errors" => errors}} ->
        Logger.error("[Linear] Failed to create issue: #{inspect(errors)}")
        {:error, {:graphql_error, errors}}

      {:error, reason} ->
        Logger.error("[Linear] HTTP error creating issue: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def update(issue, opts \\ []) do
    config = get_config(opts)

    case issue.external_id do
      nil ->
        {:error, :no_external_id}

      linear_id ->
        mutation = """
        mutation UpdateIssue($id: String!, $input: IssueUpdateInput!) {
          issueUpdate(id: $id, input: $input) {
            success
            issue {
              id
              identifier
              url
            }
          }
        }
        """

        variables = %{
          id: linear_id,
          input: %{
            title: build_title(issue),
            description: build_description(issue),
            priority: Map.get(@priority_mapping, issue.priority, 3),
            labelIds: build_label_ids(issue, config)
          }
        }

        case graphql_request(mutation, variables, config) do
          {:ok, %{"data" => %{"issueUpdate" => %{"success" => true, "issue" => linear_issue}}}} ->
            Logger.info("[Linear] Updated issue #{linear_issue["identifier"]}")
            {:ok, linear_issue}

          {:ok, %{"errors" => errors}} ->
            {:error, {:graphql_error, errors}}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  @impl true
  def close(issue, opts \\ []) do
    config = get_config(opts)

    case issue.external_id do
      nil ->
        {:error, :no_external_id}

      linear_id ->
        # Get the "Done" state for the team
        case get_done_state(config) do
          {:ok, state_id} ->
            mutation = """
            mutation UpdateIssueState($id: String!, $stateId: String!) {
              issueUpdate(id: $id, input: {stateId: $stateId}) {
                success
              }
            }
            """

            variables = %{id: linear_id, stateId: state_id}

            case graphql_request(mutation, variables, config) do
              {:ok, %{"data" => %{"issueUpdate" => %{"success" => true}}}} ->
                Logger.info("[Linear] Closed issue #{linear_id}")
                {:ok, :closed}

              {:ok, %{"errors" => errors}} ->
                {:error, {:graphql_error, errors}}

              {:error, reason} ->
                {:error, reason}
            end

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  @impl true
  def add_comment(issue, comment, opts \\ []) do
    config = get_config(opts)

    case issue.external_id do
      nil ->
        {:error, :no_external_id}

      linear_id ->
        mutation = """
        mutation CreateComment($input: CommentCreateInput!) {
          commentCreate(input: $input) {
            success
            comment {
              id
            }
          }
        }
        """

        variables = %{
          input: %{
            issueId: linear_id,
            body: comment
          }
        }

        case graphql_request(mutation, variables, config) do
          {:ok, %{"data" => %{"commentCreate" => %{"success" => true, "comment" => created}}}} ->
            Logger.info("[Linear] Added comment to issue #{linear_id}")
            {:ok, created}

          {:ok, %{"errors" => errors}} ->
            {:error, {:graphql_error, errors}}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  @impl true
  def fetch(external_id, opts \\ []) do
    config = get_config(opts)

    query = """
    query GetIssue($id: String!) {
      issue(id: $id) {
        id
        identifier
        title
        description
        url
        priority
        state {
          name
          type
        }
        labels {
          nodes {
            id
            name
          }
        }
        createdAt
        updatedAt
      }
    }
    """

    variables = %{id: external_id}

    case graphql_request(query, variables, config) do
      {:ok, %{"data" => %{"issue" => nil}}} ->
        {:error, :not_found}

      {:ok, %{"data" => %{"issue" => linear_issue}}} ->
        issue = parse_linear_issue(linear_issue)
        {:ok, issue}

      {:ok, %{"errors" => errors}} ->
        {:error, {:graphql_error, errors}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  def list_remote(opts \\ []) do
    config = get_config(opts)
    first = Keyword.get(opts, :first, 100)

    query = """
    query ListIssues($teamId: String!, $first: Int!) {
      team(id: $teamId) {
        issues(first: $first) {
          nodes {
            id
            identifier
            title
            description
            url
            priority
            state {
              name
              type
            }
            labels {
              nodes {
                id
                name
              }
            }
            createdAt
            updatedAt
          }
        }
      }
    }
    """

    variables = %{teamId: config.team_id, first: first}

    case graphql_request(query, variables, config) do
      {:ok, %{"data" => %{"team" => %{"issues" => %{"nodes" => linear_issues}}}}} ->
        issues = Enum.map(linear_issues, &parse_linear_issue/1)
        {:ok, issues}

      {:ok, %{"errors" => errors}} ->
        {:error, {:graphql_error, errors}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private functions

  defp sync_issue(issue, config) do
    cond do
      issue.external_id != nil and issue.external_system == :linear ->
        case update(issue, config: config) do
          {:ok, _} ->
            if issue.status in [:done, :cancelled] do
              close(issue, config: config)
              {:closed, issue}
            else
              {:updated, issue}
            end

          {:error, error} ->
            {:error, %{issue_id: issue.id, operation: :update, error: error}}
        end

      true ->
        case create(issue, config: config) do
          {:ok, external_info} ->
            {:created, Map.merge(issue, external_info)}

          {:error, error} ->
            {:error, %{issue_id: issue.id, operation: :create, error: error}}
        end
    end
  end

  defp build_title(issue) do
    prefix =
      case issue.hierarchical_id do
        nil -> ""
        hid -> "[#{hid}] "
      end

    prefix <> issue.title
  end

  defp build_description(issue) do
    """
    #{issue.description || ""}

    ---

    **Issue ID:** `#{issue.id}`
    **Priority:** #{issue.priority}
    **Status:** #{issue.status}
    **Estimated:** #{issue.estimated_minutes || "N/A"} minutes

    #{if issue.hierarchical_id, do: "**Hierarchical ID:** #{issue.hierarchical_id}", else: ""}
    """
    |> String.trim()
  end

  defp build_label_ids(issue, config) do
    label_mapping = Map.get(config, :label_mapping, %{})

    issue.labels
    |> Enum.map(&Map.get(label_mapping, &1))
    |> Enum.filter(&(&1 != nil))
  end

  defp get_done_state(config) do
    query = """
    query GetWorkflowStates($teamId: String!) {
      team(id: $teamId) {
        states {
          nodes {
            id
            name
            type
          }
        }
      }
    }
    """

    variables = %{teamId: config.team_id}

    case graphql_request(query, variables, config) do
      {:ok, %{"data" => %{"team" => %{"states" => %{"nodes" => states}}}}} ->
        done_state = Enum.find(states, fn s -> s["type"] == "completed" end)

        case done_state do
          nil -> {:error, :no_done_state}
          state -> {:ok, state["id"]}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_linear_issue(linear_issue) do
    state = Map.get(linear_issue, "state", %{})
    labels = get_in(linear_issue, ["labels", "nodes"]) || []

    %{
      external_id: Map.get(linear_issue, "id"),
      external_url: Map.get(linear_issue, "url"),
      external_system: :linear,
      title: parse_title(Map.get(linear_issue, "title", "")),
      description: Map.get(linear_issue, "description"),
      status: parse_state_type(Map.get(state, "type")),
      labels: parse_labels(labels),
      priority: parse_priority(Map.get(linear_issue, "priority")),
      metadata: %{
        identifier: Map.get(linear_issue, "identifier"),
        created_at: Map.get(linear_issue, "createdAt"),
        updated_at: Map.get(linear_issue, "updatedAt")
      }
    }
  end

  defp parse_title(title) do
    case Regex.run(~r/^\[L[\d.]+\]\s*(.+)$/, title) do
      [_, clean_title] -> clean_title
      _ -> title
    end
  end

  defp parse_state_type("completed"), do: :done
  defp parse_state_type("cancelled"), do: :cancelled
  defp parse_state_type("started"), do: :in_progress
  defp parse_state_type("unstarted"), do: :todo
  defp parse_state_type("backlog"), do: :todo
  defp parse_state_type(_), do: :todo

  defp parse_labels(labels) do
    labels
    |> Enum.map(&Map.get(&1, "name"))
    |> Enum.filter(&(&1 != nil))
    |> Enum.map(fn label ->
      try do
        String.to_existing_atom(label)
      rescue
        _ -> nil
      end
    end)
    |> Enum.filter(&(&1 != nil))
  end

  # Urgent
  defp parse_priority(1), do: :p0
  # High
  defp parse_priority(2), do: :p1
  # Medium
  defp parse_priority(3), do: :p2
  # Low
  defp parse_priority(4), do: :p3
  defp parse_priority(_), do: :p2

  defp get_config(opts) do
    app_config =
      Application.get_env(:prismatic, __MODULE__, [])
      |> Map.new()

    opts_config = Keyword.get(opts, :config, %{})

    default_config = %{
      api_key: nil,
      team_id: nil,
      label_mapping: %{}
    }

    default_config
    |> Map.merge(app_config)
    |> Map.merge(opts_config)
  end

  defp graphql_request(query, variables, config) do
    body = %{
      query: query,
      variables: variables
    }

    headers = [
      {"Content-Type", "application/json"},
      {"Authorization", config.api_key}
    ]

    case Req.post(@api_url, headers: headers, json: body) do
      {:ok, %{status: 200, body: response}} ->
        {:ok, response}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
