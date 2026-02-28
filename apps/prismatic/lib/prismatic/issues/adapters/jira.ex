defmodule Prismatic.Issues.Adapters.Jira do
  @moduledoc """
  Jira Issues adapter for bidirectional synchronization.

  ## Overview

  Synchronizes issues with Jira:

  - **Create** issues on Jira from local issues
  - **Update** issue status, labels, assignees
  - **Transition** issues through workflows
  - **Sync** comments bidirectionally
  - **Close** issues when completed

  ## Configuration

      config :prismatic, Prismatic.Issues.Adapters.Jira,
        base_url: "https://mycompany.atlassian.net",
        email: System.get_env("JIRA_EMAIL"),
        api_token: System.get_env("JIRA_API_TOKEN"),
        project_key: "PROJ",
        issue_type: "Task",
        priority_mapping: %{
          p0: "Highest",
          p1: "High",
          p2: "Medium",
          p3: "Low"
        }

  ## Usage

      # Sync all issues to Jira
      {:ok, results} = Jira.sync(issues)

      # Create single issue
      {:ok, jira_issue} = Jira.create(issue)

      # Update existing issue
      {:ok, updated} = Jira.update(issue)

      # Close issue
      {:ok, closed} = Jira.close(issue)
  """

  require Logger

  @behaviour Prismatic.Issues.Adapters.Behaviour

  # Priority mapping
  @priority_mapping %{
    p0: "Highest",
    p1: "High",
    p2: "Medium",
    p3: "Low"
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
      "[Jira] Sync complete: #{results.created} created, #{results.updated} updated, #{results.closed} closed"
    )

    {:ok, results}
  end

  @impl true
  def create(issue, opts \\ []) do
    config = get_config(opts)

    body = build_create_body(issue, config)

    case http_post("/rest/api/3/issue", body, config) do
      {:ok, %{status: 201, body: response}} ->
        jira_key = Map.get(response, "key")
        jira_id = Map.get(response, "id")

        Logger.info("[Jira] Created issue #{jira_key}: #{issue.title}")

        {:ok,
         %{
           external_id: jira_key,
           external_url: "#{config.base_url}/browse/#{jira_key}",
           external_system: :jira,
           metadata: %{jira_id: jira_id}
         }}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[Jira] Failed to create issue: #{status} - #{inspect(body)}")
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        Logger.error("[Jira] HTTP error creating issue: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def update(issue, opts \\ []) do
    config = get_config(opts)

    case issue.external_id do
      nil ->
        {:error, :no_external_id}

      jira_key ->
        body = build_update_body(issue, config)

        case http_put("/rest/api/3/issue/#{jira_key}", body, config) do
          {:ok, %{status: status}} when status in [200, 204] ->
            Logger.info("[Jira] Updated issue #{jira_key}")
            {:ok, %{key: jira_key}}

          {:ok, %{status: status, body: body}} ->
            Logger.error("[Jira] Failed to update issue: #{status}")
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

      jira_key ->
        # Jira requires transitions to close issues
        # First get available transitions, then apply the close transition
        case get_close_transition(jira_key, config) do
          {:ok, transition_id} ->
            body = %{transition: %{id: transition_id}}

            case http_post("/rest/api/3/issue/#{jira_key}/transitions", body, config) do
              {:ok, %{status: 204}} ->
                Logger.info("[Jira] Closed issue #{jira_key}")
                {:ok, :closed}

              {:ok, %{status: status, body: body}} ->
                {:error, {:api_error, status, body}}

              {:error, reason} ->
                {:error, reason}
            end

          {:error, :no_close_transition} ->
            Logger.warning("[Jira] No close transition available for #{jira_key}")
            {:error, :no_close_transition}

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

      jira_key ->
        body = %{
          body: %{
            type: "doc",
            version: 1,
            content: [
              %{
                type: "paragraph",
                content: [%{type: "text", text: comment}]
              }
            ]
          }
        }

        case http_post("/rest/api/3/issue/#{jira_key}/comment", body, config) do
          {:ok, %{status: 201, body: response}} ->
            Logger.info("[Jira] Added comment to issue #{jira_key}")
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

    case http_get("/rest/api/3/issue/#{external_id}", config) do
      {:ok, %{status: 200, body: jira_issue}} ->
        issue = parse_jira_issue(jira_issue, config)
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
    project_key = config.project_key
    max_results = Keyword.get(opts, :max_results, 100)

    jql = URI.encode("project = #{project_key} ORDER BY created DESC")

    case http_get("/rest/api/3/search?jql=#{jql}&maxResults=#{max_results}", config) do
      {:ok, %{status: 200, body: response}} ->
        jira_issues = Map.get(response, "issues", [])
        issues = Enum.map(jira_issues, &parse_jira_issue(&1, config))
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
      issue.external_id != nil and issue.external_system == :jira ->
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

  defp build_create_body(issue, config) do
    %{
      fields: %{
        project: %{key: config.project_key},
        issuetype: %{name: config.issue_type || "Task"},
        summary: build_title(issue),
        description: build_description(issue),
        priority: %{name: Map.get(@priority_mapping, issue.priority, "Medium")},
        labels: build_labels(issue)
      }
    }
  end

  defp build_update_body(issue, _config) do
    %{
      fields: %{
        summary: build_title(issue),
        description: build_description(issue),
        priority: %{name: Map.get(@priority_mapping, issue.priority, "Medium")},
        labels: build_labels(issue)
      }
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

  defp build_description(issue) do
    %{
      type: "doc",
      version: 1,
      content: [
        %{
          type: "paragraph",
          content: [%{type: "text", text: issue.description || "No description"}]
        },
        %{
          type: "paragraph",
          content: [
            %{type: "text", text: "Issue ID: #{issue.id}", marks: [%{type: "code"}]}
          ]
        }
      ]
    }
  end

  defp build_labels(issue) do
    issue.labels
    |> Enum.map(&Atom.to_string/1)
    |> Enum.map(&String.replace(&1, "_", "-"))
  end

  defp get_close_transition(jira_key, config) do
    case http_get("/rest/api/3/issue/#{jira_key}/transitions", config) do
      {:ok, %{status: 200, body: response}} ->
        transitions = Map.get(response, "transitions", [])

        close_transition =
          Enum.find(transitions, fn t ->
            name = String.downcase(Map.get(t, "name", ""))
            name in ["done", "close", "closed", "resolve", "resolved", "complete", "completed"]
          end)

        case close_transition do
          nil -> {:error, :no_close_transition}
          t -> {:ok, Map.get(t, "id")}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_jira_issue(jira_issue, config) do
    fields = Map.get(jira_issue, "fields", %{})
    key = Map.get(jira_issue, "key")

    %{
      external_id: key,
      external_url: "#{config.base_url}/browse/#{key}",
      external_system: :jira,
      title: parse_title(Map.get(fields, "summary", "")),
      description: parse_description(Map.get(fields, "description")),
      status: parse_status(Map.get(fields, "status")),
      labels: Map.get(fields, "labels", []),
      priority: parse_priority(Map.get(fields, "priority")),
      metadata: %{
        jira_id: Map.get(jira_issue, "id"),
        created: Map.get(fields, "created"),
        updated: Map.get(fields, "updated")
      }
    }
  end

  defp parse_title(title) do
    case Regex.run(~r/^\[L[\d.]+\]\s*(.+)$/, title) do
      [_, clean_title] -> clean_title
      _ -> title
    end
  end

  defp parse_description(nil), do: nil

  defp parse_description(%{"content" => content}) when is_list(content) do
    content
    |> Enum.flat_map(&extract_text/1)
    |> Enum.join("\n")
  end

  defp parse_description(_), do: nil

  defp extract_text(%{"type" => "paragraph", "content" => content}) do
    Enum.flat_map(content, &extract_text/1)
  end

  defp extract_text(%{"type" => "text", "text" => text}), do: [text]
  defp extract_text(_), do: []

  defp parse_status(%{"statusCategory" => %{"key" => "done"}}), do: :done
  defp parse_status(%{"statusCategory" => %{"key" => "new"}}), do: :todo
  defp parse_status(%{"statusCategory" => %{"key" => "indeterminate"}}), do: :in_progress
  defp parse_status(_), do: :todo

  defp parse_priority(%{"name" => "Highest"}), do: :p0
  defp parse_priority(%{"name" => "High"}), do: :p1
  defp parse_priority(%{"name" => "Medium"}), do: :p2
  defp parse_priority(%{"name" => "Low"}), do: :p3
  defp parse_priority(%{"name" => "Lowest"}), do: :p3
  defp parse_priority(_), do: :p2

  defp get_config(opts) do
    app_config =
      Application.get_env(:prismatic, __MODULE__, [])
      |> Map.new()

    opts_config = Keyword.get(opts, :config, %{})

    default_config = %{
      base_url: nil,
      email: nil,
      api_token: nil,
      project_key: nil,
      issue_type: "Task"
    }

    default_config
    |> Map.merge(app_config)
    |> Map.merge(opts_config)
  end

  # HTTP helpers

  defp http_get(path, config) do
    url = config.base_url <> path
    headers = build_headers(config)

    case Req.get(url, headers: headers) do
      {:ok, response} ->
        {:ok, %{status: response.status, body: response.body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp http_post(path, body, config) do
    url = config.base_url <> path
    headers = build_headers(config)

    case Req.post(url, headers: headers, json: body) do
      {:ok, response} ->
        {:ok, %{status: response.status, body: response.body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp http_put(path, body, config) do
    url = config.base_url <> path
    headers = build_headers(config)

    case Req.put(url, headers: headers, json: body) do
      {:ok, response} ->
        {:ok, %{status: response.status, body: response.body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_headers(config) do
    auth = Base.encode64("#{config.email}:#{config.api_token}")

    [
      {"Content-Type", "application/json"},
      {"Authorization", "Basic #{auth}"}
    ]
  end
end
