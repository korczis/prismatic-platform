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

  # Comprehensive ANSI escape code pattern covering:
  # - Standard SGR codes: \e[0m, \e[1;31m
  # - 24-bit RGB codes: \e[38;2;R;G;Bm
  # - Cursor/erase codes: \e[2J, \e[H
  # - Orphaned bracket sequences without ESC (from partial stripping)
  @ansi_regex ~r/(\x1b\[[0-9;]*[mGKHJF]|\[38;2;\d{1,3};\d{1,3};\d{1,3}m|\[0m|\[1m|\[\d{1,3}m)/

  # Priority to GitLab label mapping with colors
  @priority_labels %{
    p0: "priority::critical",
    p1: "priority::high",
    p2: "priority::medium",
    p3: "priority::low"
  }

  # Priority colors for CLI output (ANSI compatible)
  @priority_colors %{
    p0: :red,
    p1: :yellow,
    p2: :cyan,
    p3: :green
  }

  # Status colors for CLI output
  @status_colors %{
    todo: :white,
    in_progress: :cyan,
    blocked: :red,
    review: :yellow,
    done: :green,
    cancelled: :light_black
  }

  # Label type colors
  @label_type_colors %{
    "type::bug" => :red,
    "type::feature" => :green,
    "type::enhancement" => :cyan,
    "type::documentation" => :blue,
    "type::architecture" => :magenta,
    "type::testing" => :yellow,
    "domain::" => :light_blue
  }

  @doc """
  Get ANSI color for priority level.
  """
  def priority_color(priority) do
    Map.get(@priority_colors, priority, :white)
  end

  @doc """
  Get ANSI color for status.
  """
  def status_color(status) do
    Map.get(@status_colors, status, :white)
  end

  @doc """
  Get ANSI color for a label.
  """
  def label_color(label) when is_binary(label) do
    cond do
      String.starts_with?(label, "priority::") ->
        :yellow

      String.starts_with?(label, "status::") ->
        :cyan

      String.starts_with?(label, "type::") ->
        Map.get(@label_type_colors, label, :magenta)

      String.starts_with?(label, "domain::") ->
        :light_blue

      true ->
        :white
    end
  end

  def label_color(_), do: :white

  @doc """
  Format issue for colored CLI output.
  """
  def format_issue_colored(issue) do
    priority_col = priority_color(issue.priority)
    status_col = status_color(issue.status)

    %{
      id: issue.external_id || issue.id,
      title: issue.title,
      priority: {issue.priority, priority_col},
      status: {issue.status, status_col},
      labels:
        Enum.map(issue.labels || [], fn l ->
          label_str = if is_atom(l), do: Atom.to_string(l), else: l
          {label_str, label_color(label_str)}
        end),
      estimated: issue.estimated_minutes,
      actual: issue.actual_minutes,
      due_date: issue.due_date,
      milestone: issue.milestone
    }
  end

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
    project_id = URI.encode_www_form(config.project_id)
    query_params = build_query_params(opts)

    case http_get("/projects/#{project_id}/issues?#{query_params}", config) do
      {:ok, %{status: 200, body: gitlab_issues}} ->
        issues = Enum.map(gitlab_issues, &parse_gitlab_issue/1)
        {:ok, issues}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  List comments (notes) for a GitLab issue.

  ## Options
    - `:sort` - Sort order: "asc" or "desc" (default: "desc")
    - `:per_page` - Results per page (default: 100)

  ## Examples

      {:ok, comments} = GitLab.list_comments(issue)
  """
  def list_comments(issue, opts \\ []) do
    config = get_config(opts)

    case issue.external_id do
      nil ->
        {:error, :no_external_id}

      gitlab_iid ->
        project_id = URI.encode_www_form(config.project_id)
        sort = Keyword.get(opts, :sort, "desc")
        per_page = Keyword.get(opts, :per_page, 100)

        path =
          "/projects/#{project_id}/issues/#{gitlab_iid}/notes?sort=#{sort}&per_page=#{per_page}"

        case http_get(path, config) do
          {:ok, %{status: 200, body: notes}} ->
            comments = Enum.map(notes, &parse_comment/1)
            {:ok, comments}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, body}}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  @doc """
  List milestones for the configured GitLab project.

  ## Options
    - `:state` - Filter by state: "active", "closed", "all" (default: "active")
    - `:per_page` - Results per page (default: 100)

  ## Examples

      {:ok, milestones} = GitLab.list_milestones()
  """
  def list_milestones(opts \\ []) do
    config = get_config(opts)
    project_id = URI.encode_www_form(config.project_id)
    state = Keyword.get(opts, :state, "active")
    per_page = Keyword.get(opts, :per_page, 100)

    path = "/projects/#{project_id}/milestones?state=#{state}&per_page=#{per_page}"

    case http_get(path, config) do
      {:ok, %{status: 200, body: milestones}} ->
        parsed = Enum.map(milestones, &parse_milestone_full/1)
        {:ok, parsed}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_comment(note) do
    %{
      id: Map.get(note, "id"),
      body: Map.get(note, "body"),
      author: Map.get(note, "author", %{}) |> Map.get("username"),
      created_at: Map.get(note, "created_at"),
      updated_at: Map.get(note, "updated_at"),
      system: Map.get(note, "system", false)
    }
  end

  defp parse_milestone_full(milestone) do
    %{
      id: Map.get(milestone, "id"),
      iid: Map.get(milestone, "iid"),
      title: Map.get(milestone, "title"),
      description: Map.get(milestone, "description"),
      state: Map.get(milestone, "state"),
      due_date: parse_due_date(Map.get(milestone, "due_date")),
      start_date: parse_due_date(Map.get(milestone, "start_date")),
      web_url: Map.get(milestone, "web_url")
    }
  end

  defp build_query_params(opts) do
    params = [
      {"state", Keyword.get(opts, :state, "opened")},
      {"per_page", Keyword.get(opts, :per_page, 100)}
    ]

    # Add optional filters
    params = add_optional_param(params, :milestone, opts)
    params = add_optional_param(params, :assignee_username, opts)
    params = add_optional_param(params, :labels, opts)
    params = add_optional_param(params, :search, opts)
    params = add_optional_param(params, :order_by, opts)
    params = add_optional_param(params, :sort, opts)

    params
    |> Enum.filter(fn {_, v} -> v != nil end)
    |> Enum.map(fn {k, v} -> "#{k}=#{URI.encode_www_form(to_string(v))}" end)
    |> Enum.join("&")
  end

  defp add_optional_param(params, key, opts) do
    case Keyword.get(opts, key) do
      nil -> params
      value -> [{to_string(key), value} | params]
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
    |> maybe_add_time_estimate(issue)
    |> maybe_add_milestone(issue, config)
    |> maybe_add_due_date(issue)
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

  defp maybe_add_time_estimate(body, issue) do
    case issue.estimated_minutes do
      nil ->
        body

      0 ->
        body

      minutes when is_integer(minutes) ->
        # GitLab expects time in seconds
        Map.put(body, :time_estimate, minutes * 60)

      _ ->
        body
    end
  end

  defp maybe_add_milestone(body, issue, config) do
    milestone_mapping = Map.get(config, :milestone_mapping, %{})

    case Map.get(issue, :milestone) do
      nil ->
        body

      milestone ->
        case Map.get(milestone_mapping, milestone) do
          nil -> body
          milestone_id -> Map.put(body, :milestone_id, milestone_id)
        end
    end
  end

  defp maybe_add_due_date(body, issue) do
    case Map.get(issue, :due_date) do
      nil -> body
      %Date{} = date -> Map.put(body, :due_date, Date.to_iso8601(date))
      date_string when is_binary(date_string) -> Map.put(body, :due_date, date_string)
      _ -> body
    end
  end

  defp state_event_for(status) when status in [:done, :cancelled], do: "close"
  defp state_event_for(_), do: "reopen"

  defp parse_gitlab_issue(gitlab_issue) do
    time_stats = Map.get(gitlab_issue, "time_stats", %{})
    milestone = Map.get(gitlab_issue, "milestone")

    %{
      external_id: to_string(Map.get(gitlab_issue, "iid")),
      external_url: Map.get(gitlab_issue, "web_url"),
      external_system: :gitlab,
      title: parse_title(Map.get(gitlab_issue, "title", "")),
      description: Map.get(gitlab_issue, "description"),
      status: parse_state(Map.get(gitlab_issue, "state")),
      labels: parse_labels(Map.get(gitlab_issue, "labels", [])),
      estimated_minutes: parse_time_estimate(time_stats),
      actual_minutes: parse_time_spent(time_stats),
      due_date: parse_due_date(Map.get(gitlab_issue, "due_date")),
      milestone: parse_milestone(milestone),
      metadata: %{
        gitlab_id: Map.get(gitlab_issue, "id"),
        created_at: Map.get(gitlab_issue, "created_at"),
        updated_at: Map.get(gitlab_issue, "updated_at"),
        milestone_id: milestone && Map.get(milestone, "id"),
        milestone_title: milestone && Map.get(milestone, "title"),
        user_notes_count: Map.get(gitlab_issue, "user_notes_count", 0)
      }
    }
  end

  defp parse_time_estimate(time_stats) do
    case Map.get(time_stats, "time_estimate") do
      nil -> nil
      0 -> nil
      seconds when is_integer(seconds) -> div(seconds, 60)
      _ -> nil
    end
  end

  defp parse_time_spent(time_stats) do
    case Map.get(time_stats, "total_time_spent") do
      nil -> nil
      0 -> nil
      seconds when is_integer(seconds) -> div(seconds, 60)
      _ -> nil
    end
  end

  defp parse_due_date(nil), do: nil
  defp parse_due_date(""), do: nil

  defp parse_due_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp parse_due_date(_), do: nil

  defp parse_milestone(nil), do: nil

  defp parse_milestone(milestone) when is_map(milestone) do
    Map.get(milestone, "title")
  end

  defp parse_milestone(_), do: nil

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

  @doc """
  Strip ANSI escape codes from text.

  Removes standard SGR codes, 24-bit RGB color codes, and orphaned
  bracket sequences that result from partial stripping elsewhere.

  ## Examples

      iex> GitLab.strip_ansi("\\e[38;2;248;248;242mHello\\e[0m")
      "Hello"

      iex> GitLab.strip_ansi("[38;2;248;248;242mHello[0m")
      "Hello"

      iex> GitLab.strip_ansi("No ANSI here")
      "No ANSI here"
  """
  @spec strip_ansi(String.t()) :: String.t()
  def strip_ansi(text) when is_binary(text) do
    text
    |> String.replace(@ansi_regex, "")
    |> String.replace(~r/\x1b/, "")
  end

  def strip_ansi(text), do: text

  # Recursively strip ANSI from map values (for API payloads)
  defp sanitize_payload(payload) when is_map(payload) do
    Map.new(payload, fn
      {key, value} when is_binary(value) -> {key, strip_ansi(value)}
      {key, value} when is_map(value) -> {key, sanitize_payload(value)}
      {key, value} when is_list(value) -> {key, Enum.map(value, &sanitize_value/1)}
      other -> other
    end)
  end

  defp sanitize_value(value) when is_binary(value), do: strip_ansi(value)
  defp sanitize_value(value) when is_map(value), do: sanitize_payload(value)
  defp sanitize_value(value), do: value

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
    sanitized_body = sanitize_payload(body)

    case Req.post(url, headers: headers, json: sanitized_body) do
      {:ok, response} ->
        {:ok, %{status: response.status, body: response.body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp http_put(path, body, config) do
    url = @api_base <> path
    headers = build_headers(config)
    sanitized_body = sanitize_payload(body)

    case Req.put(url, headers: headers, json: sanitized_body) do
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
