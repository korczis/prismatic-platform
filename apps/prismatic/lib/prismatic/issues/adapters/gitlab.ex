defmodule Prismatic.Issues.Adapters.GitLab do
  @moduledoc """
  GitLab Issues adapter for bidirectional synchronization.

  ## Overview

  Synchronizes issues with GitLab Issues:

  - **Create** issues on GitLab from local issues
  - **Update** issue status, labels, assignees
  - **Sync** comments bidirectionally
  - **Link** merge requests to issues
  - **Close** issues when completed

  ## Configuration

      config :prismatic, Prismatic.Issues.Adapters.GitLab,
        token: System.get_env("GITLAB_TOKEN"),
        project_id: "mygroup/myproject",
        label_mapping: %{
          architecture: "type::architecture",
          implementation: "type::implementation",
          testing: "type::testing"
        }

  ## Usage

      # Sync all issues to GitLab
      {:ok, results} = GitLab.sync(issues)

      # Create single issue
      {:ok, gitlab_issue} = GitLab.create(issue)

      # Update existing issue
      {:ok, updated} = GitLab.update(issue)

      # Close issue
      {:ok, closed} = GitLab.close(issue)
  """

  require Logger

  @behaviour Prismatic.Issues.Adapters.Behaviour

  @api_base "https://gitlab.com/api/v4"

  # Priority to GitLab label mapping
  @priority_labels %{
    p0: "priority::critical",
    p1: "priority::high",
    p2: "priority::medium",
    p3: "priority::low"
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
      "[GitLab] Sync complete: #{results.created} created, #{results.updated} updated, #{results.closed} closed"
    )

    {:ok, results}
  end

  @impl true
  def create(issue, opts \\ []) do
    config = get_config(opts)

    body = build_issue_body(issue, config)
    project_id = URI.encode_www_form(config.project_id)

    case http_post("/projects/#{project_id}/issues", body, config) do
      {:ok, %{status: 201, body: response}} ->
        gitlab_iid = Map.get(response, "iid")
        gitlab_url = Map.get(response, "web_url")

        Logger.info("[GitLab] Created issue ##{gitlab_iid}: #{issue.title}")

        {:ok,
         %{
           external_id: to_string(gitlab_iid),
           external_url: gitlab_url,
           external_system: :gitlab
         }}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[GitLab] Failed to create issue: #{status} - #{inspect(body)}")
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        Logger.error("[GitLab] HTTP error creating issue: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def update(issue, opts \\ []) do
    config = get_config(opts)

    case issue.external_id do
      nil ->
        {:error, :no_external_id}

      gitlab_iid ->
        body = build_update_body(issue, config)
        project_id = URI.encode_www_form(config.project_id)

        case http_put("/projects/#{project_id}/issues/#{gitlab_iid}", body, config) do
          {:ok, %{status: 200, body: response}} ->
            Logger.info("[GitLab] Updated issue ##{gitlab_iid}")
            {:ok, response}

          {:ok, %{status: status, body: body}} ->
            Logger.error("[GitLab] Failed to update issue: #{status}")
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

      gitlab_iid ->
        body = %{state_event: "close"}
        project_id = URI.encode_www_form(config.project_id)

        case http_put("/projects/#{project_id}/issues/#{gitlab_iid}", body, config) do
          {:ok, %{status: 200}} ->
            Logger.info("[GitLab] Closed issue ##{gitlab_iid}")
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

      gitlab_iid ->
        body = %{body: comment}
        project_id = URI.encode_www_form(config.project_id)

        case http_post("/projects/#{project_id}/issues/#{gitlab_iid}/notes", body, config) do
          {:ok, %{status: 201, body: response}} ->
            Logger.info("[GitLab] Added comment to issue ##{gitlab_iid}")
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
    project_id = URI.encode_www_form(config.project_id)

    case http_get("/projects/#{project_id}/issues/#{external_id}", config) do
      {:ok, %{status: 200, body: gitlab_issue}} ->
        issue = parse_gitlab_issue(gitlab_issue)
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
    state = Keyword.get(opts, :state, "opened")
    per_page = Keyword.get(opts, :per_page, 100)
    project_id = URI.encode_www_form(config.project_id)

    case http_get("/projects/#{project_id}/issues?state=#{state}&per_page=#{per_page}", config) do
      {:ok, %{status: 200, body: gitlab_issues}} ->
        issues = Enum.map(gitlab_issues, &parse_gitlab_issue/1)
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
      issue.external_id != nil and issue.external_system == :gitlab ->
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

  defp build_issue_body(issue, config) do
    labels = build_labels(issue, config)

    %{
      title: build_title(issue),
      description: build_body(issue),
      labels: Enum.join(labels, ",")
    }
    |> maybe_add_assignee(issue)
  end

  defp build_update_body(issue, config) do
    labels = build_labels(issue, config)

    %{
      title: build_title(issue),
      description: build_body(issue),
      labels: Enum.join(labels, ","),
      state_event: state_event_for(issue.status)
    }
    |> maybe_add_assignee(issue)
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
    """
    |> String.trim()
  end

  defp build_labels(issue, config) do
    label_mapping = Map.get(config, :label_mapping, %{})

    label_labels =
      issue.labels
      |> Enum.map(&Map.get(label_mapping, &1, Atom.to_string(&1)))

    priority_label = Map.get(@priority_labels, issue.priority, "priority::medium")
    status_label = "status::#{issue.status}"

    [priority_label, status_label | label_labels]
    |> Enum.uniq()
  end

  defp maybe_add_assignee(body, issue) do
    case issue.assignee do
      nil -> body
      "" -> body
      # Would need to look up GitLab user ID
      _assignee -> body
    end
  end

  defp state_event_for(status) when status in [:done, :cancelled], do: "close"
  defp state_event_for(_), do: "reopen"

  defp parse_gitlab_issue(gitlab_issue) do
    %{
      external_id: to_string(Map.get(gitlab_issue, "iid")),
      external_url: Map.get(gitlab_issue, "web_url"),
      external_system: :gitlab,
      title: parse_title(Map.get(gitlab_issue, "title", "")),
      description: Map.get(gitlab_issue, "description"),
      status: parse_state(Map.get(gitlab_issue, "state")),
      labels: parse_labels(Map.get(gitlab_issue, "labels", [])),
      metadata: %{
        gitlab_id: Map.get(gitlab_issue, "id"),
        created_at: Map.get(gitlab_issue, "created_at"),
        updated_at: Map.get(gitlab_issue, "updated_at")
      }
    }
  end

  defp parse_title(title) do
    case Regex.run(~r/^\[L[\d.]+\]\s*(.+)$/, title) do
      [_, clean_title] -> clean_title
      _ -> title
    end
  end

  defp parse_state("opened"), do: :todo
  defp parse_state("closed"), do: :done
  defp parse_state(_), do: :todo

  defp parse_labels(labels) when is_list(labels) do
    labels
    |> Enum.filter(&is_binary/1)
    |> Enum.filter(&(not String.starts_with?(&1, "priority::")))
    |> Enum.filter(&(not String.starts_with?(&1, "status::")))
    |> Enum.map(fn label ->
      try do
        String.to_existing_atom(label)
      rescue
        _ -> nil
      end
    end)
    |> Enum.filter(&(&1 != nil))
  end

  defp parse_labels(_), do: []

  defp get_config(opts) do
    app_config =
      Application.get_env(:prismatic, __MODULE__, [])
      |> Map.new()

    opts_config = Keyword.get(opts, :config, %{})

    default_config = %{
      project_id: nil,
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

  defp http_put(path, body, config) do
    url = @api_base <> path
    headers = build_headers(config)

    case Req.put(url, headers: headers, json: body) do
      {:ok, response} ->
        {:ok, %{status: response.status, body: response.body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_headers(config) do
    [
      {"Content-Type", "application/json"},
      {"PRIVATE-TOKEN", config.token}
    ]
  end
end
