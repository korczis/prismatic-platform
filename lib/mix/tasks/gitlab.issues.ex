defmodule Mix.Tasks.Gitlab.Issues do
  @moduledoc """
  GitLab Issues management with full CRUD operations.

  ## Commands

      mix gitlab.issues list [--state opened|closed|all] [--labels bug,feature] [--milestone "v1.0"]
      mix gitlab.issues show <iid>
      mix gitlab.issues create --title "Title" [--description "..."] [--labels "bug,p1"]
      mix gitlab.issues close <iid>
      mix gitlab.issues reopen <iid>
      mix gitlab.issues comment <iid> --body "Comment text"
      mix gitlab.issues assign <iid> --user <username>

  ## Configuration

      export GITLAB_TOKEN="glpat-xxx"
      export GITLAB_PROJECT_ID="korczis/prismatic-platform"

  ## Examples

      # List open issues
      mix gitlab.issues list

      # List issues with specific labels
      mix gitlab.issues list --labels "bug,priority::high"

      # Show issue details
      mix gitlab.issues show 123

      # Create new issue
      mix gitlab.issues create --title "Fix login bug" --labels "bug,priority::critical"

      # Close issue
      mix gitlab.issues close 123

      # Add comment
      mix gitlab.issues comment 123 --body "Fixed in commit abc123"
  """
  use Mix.Task

  @shortdoc "GitLab Issues management"

  # Type specifications
  @type opts :: keyword()
  @type iid :: String.t()
  @type api_result :: {:ok, map() | [map()]} | {:error, term()}

  @switches [
    state: :string,
    labels: :string,
    milestone: :string,
    milestone_id: :integer,
    title: :string,
    description: :string,
    body: :string,
    user: :string,
    per_page: :integer,
    json: :boolean
  ]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(args) do
    Application.ensure_all_started(:req)

    {opts, args, _} = OptionParser.parse(args, switches: @switches)

    case args do
      ["list" | _] -> list_issues(opts)
      ["show", iid] -> show_issue(iid, opts)
      ["create" | _] -> create_issue(opts)
      ["close", iid] -> close_issue(iid)
      ["reopen", iid] -> reopen_issue(iid)
      ["comment", iid | _] -> add_comment(iid, opts)
      ["assign", iid | _] -> assign_issue(iid, opts)
      [] -> show_help()
      _ -> show_help()
    end
  end

  @spec list_issues(opts()) :: :ok
  defp list_issues(opts) do
    state = Keyword.get(opts, :state, "opened")
    labels = Keyword.get(opts, :labels)
    milestone = Keyword.get(opts, :milestone)
    per_page = Keyword.get(opts, :per_page, 20)
    json_output = Keyword.get(opts, :json, false)

    query =
      [
        {"state", state},
        {"per_page", to_string(per_page)},
        {"order_by", "updated_at"},
        {"sort", "desc"}
      ]
      |> maybe_add("labels", labels)
      |> maybe_add("milestone", milestone)
      |> build_query()

    case api_get("/issues?#{query}") do
      {:ok, issues} when is_list(issues) ->
        if json_output do
          Mix.shell().info(Jason.encode!(issues, pretty: true))
        else
          print_issues_table(issues)
        end

      {:error, reason} ->
        Mix.shell().error("Error: #{inspect(reason)}")
    end
  end

  @spec show_issue(iid(), opts()) :: :ok
  defp show_issue(iid, opts) do
    json_output = Keyword.get(opts, :json, false)

    case api_get("/issues/#{iid}") do
      {:ok, issue} ->
        if json_output do
          Mix.shell().info(Jason.encode!(issue, pretty: true))
        else
          print_issue_detail(issue)
        end

      {:error, :not_found} ->
        Mix.shell().error("Issue ##{iid} not found")

      {:error, reason} ->
        Mix.shell().error("Error: #{inspect(reason)}")
    end
  end

  @spec create_issue(opts()) :: :ok | no_return()
  defp create_issue(opts) do
    title = Keyword.get(opts, :title)
    description = Keyword.get(opts, :description, "")
    labels = Keyword.get(opts, :labels, "")
    milestone_id = Keyword.get(opts, :milestone_id)

    unless title do
      Mix.shell().error("Error: --title is required")
      System.halt(1)
    end

    body = %{
      title: title,
      description: description,
      labels: labels
    }

    # Add milestone_id if provided
    body = if milestone_id, do: Map.put(body, :milestone_id, milestone_id), else: body

    case api_post("/issues", body) do
      {:ok, issue} ->
        iid = issue["iid"]
        url = issue["web_url"]
        Mix.shell().info("✅ Created issue ##{iid}: #{title}")
        Mix.shell().info("   URL: #{url}")

      {:error, reason} ->
        Mix.shell().error("Error creating issue: #{inspect(reason)}")
    end
  end

  @spec close_issue(iid()) :: :ok
  defp close_issue(iid) do
    case api_put("/issues/#{iid}", %{state_event: "close"}) do
      {:ok, _} ->
        Mix.shell().info("✅ Closed issue ##{iid}")

      {:error, reason} ->
        Mix.shell().error("Error closing issue: #{inspect(reason)}")
    end
  end

  @spec reopen_issue(iid()) :: :ok
  defp reopen_issue(iid) do
    case api_put("/issues/#{iid}", %{state_event: "reopen"}) do
      {:ok, _} ->
        Mix.shell().info("✅ Reopened issue ##{iid}")

      {:error, reason} ->
        Mix.shell().error("Error reopening issue: #{inspect(reason)}")
    end
  end

  @spec add_comment(iid(), opts()) :: :ok | no_return()
  defp add_comment(iid, opts) do
    body_text = Keyword.get(opts, :body)

    unless body_text do
      Mix.shell().error("Error: --body is required")
      System.halt(1)
    end

    case api_post("/issues/#{iid}/notes", %{body: body_text}) do
      {:ok, note} ->
        Mix.shell().info("✅ Added comment to issue ##{iid}")
        Mix.shell().info("   Comment ID: #{note["id"]}")

      {:error, reason} ->
        Mix.shell().error("Error adding comment: #{inspect(reason)}")
    end
  end

  @spec assign_issue(iid(), opts()) :: :ok | no_return()
  defp assign_issue(iid, opts) do
    username = Keyword.get(opts, :user)

    unless username do
      Mix.shell().error("Error: --user is required")
      System.halt(1)
    end

    # First lookup user ID
    case api_get_raw("https://gitlab.com/api/v4/users?username=#{username}") do
      {:ok, [user | _]} ->
        user_id = user["id"]

        case api_put("/issues/#{iid}", %{assignee_ids: [user_id]}) do
          {:ok, _} ->
            Mix.shell().info("✅ Assigned issue ##{iid} to @#{username}")

          {:error, reason} ->
            Mix.shell().error("Error assigning issue: #{inspect(reason)}")
        end

      {:ok, []} ->
        Mix.shell().error("User @#{username} not found")

      {:error, reason} ->
        Mix.shell().error("Error looking up user: #{inspect(reason)}")
    end
  end

  # Table printing
  @spec print_issues_table([map()]) :: :ok
  defp print_issues_table(issues) do
    header = """
    ┌────────┬──────────────────────────────────────────────────────┬────────────┬──────────────────────┐
    │ IID    │ Title                                                │ State      │ Labels               │
    ├────────┼──────────────────────────────────────────────────────┼────────────┼──────────────────────┤
    """

    Mix.shell().info(header)

    Enum.each(issues, fn issue ->
      iid = String.pad_trailing(to_string(issue["iid"]), 6)
      title = issue["title"] |> String.slice(0, 50) |> String.pad_trailing(52)
      state = format_state(issue["state"])
      labels = issue["labels"] |> Enum.take(2) |> Enum.join(",") |> String.slice(0, 18) |> String.pad_trailing(20)

      Mix.shell().info("│ #{iid} │ #{title} │ #{state} │ #{labels} │")
    end)

    Mix.shell().info("└────────┴──────────────────────────────────────────────────────┴────────────┴──────────────────────┘")
    Mix.shell().info("\nTotal: #{length(issues)} issues")
  end

  @spec print_issue_detail(map()) :: :ok
  defp print_issue_detail(issue) do
    Mix.shell().info("""

    Issue ##{issue["iid"]}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    Title:       #{issue["title"]}
    State:       #{format_state(issue["state"])}
    Author:      @#{get_in(issue, ["author", "username"])}
    Assignees:   #{format_assignees(issue["assignees"])}
    Labels:      #{Enum.join(issue["labels"] || [], ", ")}
    Milestone:   #{get_in(issue, ["milestone", "title"]) || "None"}
    Created:     #{issue["created_at"]}
    Updated:     #{issue["updated_at"]}
    URL:         #{issue["web_url"]}

    Description:
    #{issue["description"] || "(no description)"}
    """)
  end

  @spec format_state(String.t()) :: String.t()
  defp format_state("opened"), do: "opened (active)"
  defp format_state("closed"), do: "closed"
  defp format_state(state), do: String.pad_trailing(state, 10)

  @spec format_assignees([map()] | nil) :: String.t()
  defp format_assignees(nil), do: "None"
  defp format_assignees([]), do: "None"
  defp format_assignees(assignees) do
    assignees
    |> Enum.map(&("@" <> &1["username"]))
    |> Enum.join(", ")
  end

  # API helpers
  @spec api_get(String.t()) :: api_result()
  defp api_get(path) do
    url = api_base() <> path
    headers = build_headers()

    case Req.get(url, headers: headers) do
      {:ok, %{status: 200, body: body}} -> {:ok, body}
      {:ok, %{status: 404}} -> {:error, :not_found}
      {:ok, %{status: status, body: body}} -> {:error, {status, body}}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec api_get_raw(String.t()) :: api_result()
  defp api_get_raw(url) do
    headers = build_headers()

    case Req.get(url, headers: headers) do
      {:ok, %{status: 200, body: body}} -> {:ok, body}
      {:ok, %{status: 404}} -> {:error, :not_found}
      {:ok, %{status: status, body: body}} -> {:error, {status, body}}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec api_post(String.t(), map()) :: api_result()
  defp api_post(path, body) do
    url = api_base() <> path
    headers = build_headers()

    case Req.post(url, headers: headers, json: body) do
      {:ok, %{status: status, body: resp}} when status in [200, 201] -> {:ok, resp}
      {:ok, %{status: status, body: resp}} -> {:error, {status, resp}}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec api_put(String.t(), map()) :: api_result()
  defp api_put(path, body) do
    url = api_base() <> path
    headers = build_headers()

    case Req.put(url, headers: headers, json: body) do
      {:ok, %{status: 200, body: resp}} -> {:ok, resp}
      {:ok, %{status: status, body: resp}} -> {:error, {status, resp}}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec api_base() :: String.t()
  defp api_base do
    project_id = System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform"
    encoded_project = URI.encode_www_form(project_id)
    "https://gitlab.com/api/v4/projects/#{encoded_project}"
  end

  @spec build_headers() :: [{String.t(), String.t()}] | no_return()
  defp build_headers do
    token = System.get_env("GITLAB_TOKEN")

    unless token do
      Mix.shell().error("Error: GITLAB_TOKEN environment variable not set")
      System.halt(1)
    end

    [
      {"Content-Type", "application/json"},
      {"PRIVATE-TOKEN", token}
    ]
  end

  @spec maybe_add([{String.t(), String.t()}], String.t(), String.t() | nil) :: [{String.t(), String.t()}]
  defp maybe_add(params, _key, nil), do: params
  defp maybe_add(params, key, value), do: [{key, value} | params]

  @spec build_query([{String.t(), String.t()}]) :: String.t()
  defp build_query(params) do
    params
    |> Enum.map(fn {k, v} -> "#{k}=#{URI.encode_www_form(v)}" end)
    |> Enum.join("&")
  end

  @spec show_help() :: :ok
  defp show_help do
    Mix.shell().info(@moduledoc)
  end
end
