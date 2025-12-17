defmodule Prismatic.Issues.Adapters.GitHub do
  @moduledoc """
  GitHub Issues adapter for bidirectional synchronization.

  ## Overview

  Synchronizes issues with GitHub Issues:

  - **Create** issues on GitHub from local issues
  - **Update** issue status, labels, assignees
  - **Sync** comments bidirectionally
  - **Link** pull requests to issues
  - **Close** issues when completed

  ## Configuration

      config :prismatic, Prismatic.Issues.Adapters.GitHub,
        token: System.get_env("GITHUB_TOKEN"),
        owner: "myorg",
        repo: "myrepo",
        label_mapping: %{
          architecture: "type/architecture",
          implementation: "type/implementation",
          testing: "type/testing"
        }

  ## Usage

      # Sync all issues to GitHub
      {:ok, results} = GitHub.sync(issues)

      # Create single issue
      {:ok, github_issue} = GitHub.create(issue)

      # Update existing issue
      {:ok, updated} = GitHub.update(issue)

      # Close issue
      {:ok, closed} = GitHub.close(issue)
  """

  # alias Prismatic.Issues.Issue  # Reserved for future GitHub integration
  require Logger

  @behaviour Prismatic.Issues.Adapters.Behaviour

  @type sync_result :: %{
          created: non_neg_integer(),
          updated: non_neg_integer(),
          closed: non_neg_integer(),
          errors: [map()]
        }

  @api_base "https://api.github.com"

  # Status to GitHub state mapping
  @status_to_state %{
    created: "open",
    todo: "open",
    in_progress: "open",
    blocked: "open",
    ready: "open",
    review: "open",
    done: "closed",
    cancelled: "closed"
  }

  # Priority to GitHub label mapping
  @priority_labels %{
    p0: "priority/critical",
    p1: "priority/high",
    p2: "priority/normal",
    p3: "priority/low"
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
      "[GitHub] Sync complete: #{results.created} created, #{results.updated} updated, #{results.closed} closed"
    )

    {:ok, results}
  end

  @impl true
  def create(issue, opts \\ []) do
    config = get_config(opts)

    body = build_issue_body(issue, config)

    case http_post("/repos/#{config.owner}/#{config.repo}/issues", body, config) do
      {:ok, %{status: 201, body: response}} ->
        github_number = Map.get(response, "number")
        github_url = Map.get(response, "html_url")

        Logger.info("[GitHub] Created issue ##{github_number}: #{issue.title}")

        {:ok,
         %{
           external_id: to_string(github_number),
           external_url: github_url,
           external_system: :github
         }}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[GitHub] Failed to create issue: #{status} - #{inspect(body)}")
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        Logger.error("[GitHub] HTTP error creating issue: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def update(issue, opts \\ []) do
    config = get_config(opts)

    case issue.external_id do
      nil ->
        {:error, :no_external_id}

      github_number ->
        body = build_update_body(issue, config)

        case http_patch(
               "/repos/#{config.owner}/#{config.repo}/issues/#{github_number}",
               body,
               config
             ) do
          {:ok, %{status: 200, body: response}} ->
            Logger.info("[GitHub] Updated issue ##{github_number}")
            {:ok, response}

          {:ok, %{status: status, body: body}} ->
            Logger.error("[GitHub] Failed to update issue: #{status}")
            {:error, {:api_error, status, body}}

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

      github_number ->
        body = %{state: "closed"}

        case http_patch(
               "/repos/#{config.owner}/#{config.repo}/issues/#{github_number}",
               body,
               config
             ) do
          {:ok, %{status: 200}} ->
            Logger.info("[GitHub] Closed issue ##{github_number}")
            {:ok, :closed}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, body}}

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

      github_number ->
        body = %{body: comment}

        case http_post(
               "/repos/#{config.owner}/#{config.repo}/issues/#{github_number}/comments",
               body,
               config
             ) do
          {:ok, %{status: 201, body: response}} ->
            Logger.info("[GitHub] Added comment to issue ##{github_number}")
            {:ok, response}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, body}}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  @impl true
  def fetch(external_id, opts \\ []) do
    config = get_config(opts)

    case http_get("/repos/#{config.owner}/#{config.repo}/issues/#{external_id}", config) do
      {:ok, %{status: 200, body: github_issue}} ->
        issue = parse_github_issue(github_issue, config)
        {:ok, issue}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  def list_remote(opts \\ []) do
    config = get_config(opts)
    state = Keyword.get(opts, :state, "open")
    per_page = Keyword.get(opts, :per_page, 100)

    case http_get(
           "/repos/#{config.owner}/#{config.repo}/issues?state=#{state}&per_page=#{per_page}",
           config
         ) do
      {:ok, %{status: 200, body: github_issues}} ->
        issues = Enum.map(github_issues, &parse_github_issue(&1, config))
        {:ok, issues}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private functions

  defp sync_issue(issue, config) do
    cond do
      # Issue has external ID - update existing
      issue.external_id != nil and issue.external_system == :github ->
        case update(issue, config: config) do
          {:ok, _} ->
            # Check if should close
            if issue.status in [:done, :cancelled] do
              close(issue, config: config)
              {:closed, issue}
            else
              {:updated, issue}
            end

          {:error, error} ->
            {:error, %{issue_id: issue.id, operation: :update, error: error}}
        end

      # No external ID - create new
      true ->
        case create(issue, config: config) do
          {:ok, external_info} ->
            # Update local issue with external info
            {:created, Map.merge(issue, external_info)}

          {:error, error} ->
            {:error, %{issue_id: issue.id, operation: :create, error: error}}
        end
    end
  end

  defp build_issue_body(issue, config) do
    labels = build_labels(issue, config)

    %{
      title: build_title(issue),
      body: build_body(issue),
      labels: labels,
      assignees: build_assignees(issue)
    }
    |> maybe_add_milestone(issue, config)
  end

  defp build_update_body(issue, config) do
    labels = build_labels(issue, config)

    %{
      title: build_title(issue),
      body: build_body(issue),
      labels: labels,
      state: Map.get(@status_to_state, issue.status, "open"),
      assignees: build_assignees(issue)
    }
  end

  defp build_title(issue) do
    prefix =
      case issue.hierarchical_id do
        nil -> ""
        hid -> "[#{hid}] "
      end

    prefix <> issue.title
  end

  defp build_body(issue) do
    """
    #{issue.description || ""}

    ---

    **Issue ID:** `#{issue.id}`
    **Priority:** #{issue.priority}
    **Status:** #{issue.status}
    **Estimated:** #{issue.estimated_minutes || "N/A"} minutes

    #{if issue.hierarchical_id, do: "**Hierarchical ID:** #{issue.hierarchical_id}", else: ""}

    #{build_metadata_section(issue)}
    """
    |> String.trim()
  end

  defp build_metadata_section(issue) do
    case issue.metadata do
      nil ->
        ""

      %{} = meta when map_size(meta) == 0 ->
        ""

      meta ->
        """

        <details>
        <summary>Metadata</summary>

        ```json
        #{Jason.encode!(meta, pretty: true)}
        ```

        </details>
        """
    end
  end

  defp build_labels(issue, config) do
    # Map internal labels to GitHub labels
    label_mapping = Map.get(config, :label_mapping, %{})

    label_labels =
      issue.labels
      |> Enum.map(&Map.get(label_mapping, &1, Atom.to_string(&1)))

    priority_label = Map.get(@priority_labels, issue.priority, "priority/normal")

    status_label = "status/#{issue.status}"

    [priority_label, status_label | label_labels]
    |> Enum.uniq()
  end

  defp build_assignees(issue) do
    case issue.assignee do
      nil -> []
      "" -> []
      assignee -> [assignee]
    end
  end

  defp maybe_add_milestone(body, _issue, _config) do
    # NOTE(PLAT-19002): Milestone mapping not yet implemented - pass through
    body
  end

  defp parse_github_issue(github_issue, _config) do
    %{
      external_id: to_string(Map.get(github_issue, "number")),
      external_url: Map.get(github_issue, "html_url"),
      external_system: :github,
      title: parse_title(Map.get(github_issue, "title", "")),
      description: Map.get(github_issue, "body"),
      status: parse_state(Map.get(github_issue, "state")),
      labels: parse_labels(Map.get(github_issue, "labels", [])),
      assignee: parse_assignee(Map.get(github_issue, "assignees", [])),
      metadata: %{
        github_id: Map.get(github_issue, "id"),
        created_at: Map.get(github_issue, "created_at"),
        updated_at: Map.get(github_issue, "updated_at")
      }
    }
  end

  defp parse_title(title) do
    # Remove hierarchical ID prefix if present
    case Regex.run(~r/^\[L[\d.]+\]\s*(.+)$/, title) do
      [_, clean_title] -> clean_title
      _ -> title
    end
  end

  defp parse_state("open"), do: :todo
  defp parse_state("closed"), do: :done
  defp parse_state(_), do: :todo

  defp parse_labels(labels) do
    labels
    |> Enum.map(&Map.get(&1, "name"))
    |> Enum.filter(&(&1 != nil))
    |> Enum.filter(&(not String.starts_with?(&1, "priority/")))
    |> Enum.filter(&(not String.starts_with?(&1, "status/")))
    |> Enum.map(fn label ->
      try do
        String.to_existing_atom(label)
      rescue
        _ -> nil
      end
    end)
    |> Enum.filter(&(&1 != nil))
  end

  defp parse_assignee([]), do: nil
  defp parse_assignee([first | _]), do: Map.get(first, "login")

  defp get_config(opts) do
    app_config =
      Application.get_env(:prismatic, __MODULE__, [])
      |> Map.new()

    opts_config =
      Keyword.get(opts, :config, %{})

    default_config = %{
      owner: nil,
      repo: nil,
      token: nil,
      label_mapping: %{}
    }

    default_config
    |> Map.merge(app_config)
    |> Map.merge(opts_config)
  end

  # HTTP helpers

  defp http_get(path, config) do
    url = @api_base <> path
    headers = build_headers(config)

    case Req.get(url, headers: headers) do
      {:ok, response} ->
        {:ok, %{status: response.status, body: response.body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp http_post(path, body, config) do
    url = @api_base <> path
    headers = build_headers(config)

    case Req.post(url, headers: headers, json: body) do
      {:ok, response} ->
        {:ok, %{status: response.status, body: response.body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp http_patch(path, body, config) do
    url = @api_base <> path
    headers = build_headers(config)

    case Req.patch(url, headers: headers, json: body) do
      {:ok, response} ->
        {:ok, %{status: response.status, body: response.body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_headers(config) do
    [
      {"Accept", "application/vnd.github+json"},
      {"Authorization", "Bearer #{config.token}"},
      {"X-GitHub-Api-Version", "2022-11-28"}
    ]
  end
end
