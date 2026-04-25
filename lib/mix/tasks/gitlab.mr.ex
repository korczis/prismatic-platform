defmodule Mix.Tasks.Gitlab.Mr do
  @moduledoc """
  GitLab Merge Request management with full workflow support.

  ## Commands

      mix gitlab.mr list [--state opened|closed|merged|all] [--author <username>] [--labels bug,feature]
      mix gitlab.mr show <iid>
      mix gitlab.mr create --title "Title" --source <branch> --target <branch> [--description "..."]
      mix gitlab.mr approve <iid>
      mix gitlab.mr merge <iid> [--delete-source] [--squash]
      mix gitlab.mr close <iid>
      mix gitlab.mr reopen <iid>
      mix gitlab.mr comment <iid> --body "Comment text"
      mix gitlab.mr assign <iid> --user <username>
      mix gitlab.mr diff <iid> [--raw]

  ## Configuration

      export GITLAB_TOKEN="glpat-xxx"
      export GITLAB_PROJECT_ID="korczis/prismatic-platform"

  ## Examples

      # List open MRs
      mix gitlab.mr list

      # List MRs by author
      mix gitlab.mr list --author "korczis"

      # Show MR details with diff summary
      mix gitlab.mr show 45

      # Create new MR from feature branch
      mix gitlab.mr create --title "Add GitLab tooling" --source "feature/gitlab-tooling" --target "main"

      # Approve MR
      mix gitlab.mr approve 45

      # Merge with squash
      mix gitlab.mr merge 45 --squash --delete-source

      # Get raw diff
      mix gitlab.mr diff 45 --raw
  """
  use Mix.Task

  @shortdoc "GitLab Merge Request management"

  # Type specifications
  @type opts :: keyword()
  @type iid :: String.t()
  @type api_result :: {:ok, map() | [map()]} | {:error, term()}

  @switches [
    state: :string,
    author: :string,
    labels: :string,
    title: :string,
    description: :string,
    source: :string,
    target: :string,
    body: :string,
    user: :string,
    per_page: :integer,
    json: :boolean,
    raw: :boolean,
    delete_source: :boolean,
    squash: :boolean
  ]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(args) do
    Application.ensure_all_started(:req)

    {opts, args, _} = OptionParser.parse(args, switches: @switches)

    case args do
      ["list" | _] -> list_mrs(opts)
      ["show", iid] -> show_mr(iid, opts)
      ["create" | _] -> create_mr(opts)
      ["approve", iid] -> approve_mr(iid)
      ["merge", iid] -> merge_mr(iid, opts)
      ["close", iid] -> close_mr(iid)
      ["reopen", iid] -> reopen_mr(iid)
      ["comment", iid | _] -> add_comment(iid, opts)
      ["assign", iid | _] -> assign_mr(iid, opts)
      ["diff", iid] -> show_diff(iid, opts)
      [] -> show_help()
      _ -> show_help()
    end
  end

  @spec list_mrs(opts()) :: :ok
  defp list_mrs(opts) do
    state = Keyword.get(opts, :state, "opened")
    author = Keyword.get(opts, :author)
    labels = Keyword.get(opts, :labels)
    per_page = Keyword.get(opts, :per_page, 20)
    json_output = Keyword.get(opts, :json, false)

    query =
      [
        {"state", state},
        {"per_page", to_string(per_page)},
        {"order_by", "updated_at"},
        {"sort", "desc"}
      ]
      |> maybe_add("author_username", author)
      |> maybe_add("labels", labels)
      |> build_query()

    case api_get("/merge_requests?#{query}") do
      {:ok, mrs} when is_list(mrs) ->
        if json_output do
          Mix.shell().info(Jason.encode!(mrs, pretty: true))
        else
          print_mrs_table(mrs)
        end

      {:error, reason} ->
        Mix.shell().error("Error: #{inspect(reason)}")
    end
  end

  @spec show_mr(iid(), opts()) :: :ok
  defp show_mr(iid, opts) do
    json_output = Keyword.get(opts, :json, false)

    case api_get("/merge_requests/#{iid}") do
      {:ok, mr} ->
        if json_output do
          Mix.shell().info(Jason.encode!(mr, pretty: true))
        else
          print_mr_detail(mr)
        end

      {:error, :not_found} ->
        Mix.shell().error("MR !#{iid} not found")

      {:error, reason} ->
        Mix.shell().error("Error: #{inspect(reason)}")
    end
  end

  @spec create_mr(opts()) :: :ok | no_return()
  defp create_mr(opts) do
    title = Keyword.get(opts, :title)
    source = Keyword.get(opts, :source)
    target = Keyword.get(opts, :target, "main")
    description = Keyword.get(opts, :description, "")

    unless title && source do
      Mix.shell().error("Error: --title and --source are required")
      System.halt(1)
    end

    body = %{
      title: title,
      source_branch: source,
      target_branch: target,
      description: description
    }

    case api_post("/merge_requests", body) do
      {:ok, mr} ->
        iid = mr["iid"]
        url = mr["web_url"]
        Mix.shell().info("✅ Created MR !#{iid}: #{title}")
        Mix.shell().info("   Source: #{source} → #{target}")
        Mix.shell().info("   URL: #{url}")

      {:error, reason} ->
        Mix.shell().error("Error creating MR: #{inspect(reason)}")
    end
  end

  @spec approve_mr(iid()) :: :ok
  defp approve_mr(iid) do
    case api_post("/merge_requests/#{iid}/approve", %{}) do
      {:ok, _} ->
        Mix.shell().info("✅ Approved MR !#{iid}")

      {:error, reason} ->
        Mix.shell().error("Error approving MR: #{inspect(reason)}")
    end
  end

  @spec merge_mr(iid(), opts()) :: :ok
  defp merge_mr(iid, opts) do
    delete_source = Keyword.get(opts, :delete_source, false)
    squash = Keyword.get(opts, :squash, false)

    body = %{
      should_remove_source_branch: delete_source,
      squash: squash
    }

    case api_put("/merge_requests/#{iid}/merge", body) do
      {:ok, mr} ->
        state = mr["state"]
        Mix.shell().info("✅ MR !#{iid} #{state}")

        if delete_source do
          Mix.shell().info("   Source branch will be deleted")
        end

        if squash do
          Mix.shell().info("   Commits squashed")
        end

      {:error, reason} ->
        Mix.shell().error("Error merging MR: #{inspect(reason)}")
    end
  end

  @spec close_mr(iid()) :: :ok
  defp close_mr(iid) do
    case api_put("/merge_requests/#{iid}", %{state_event: "close"}) do
      {:ok, _} ->
        Mix.shell().info("✅ Closed MR !#{iid}")

      {:error, reason} ->
        Mix.shell().error("Error closing MR: #{inspect(reason)}")
    end
  end

  @spec reopen_mr(iid()) :: :ok
  defp reopen_mr(iid) do
    case api_put("/merge_requests/#{iid}", %{state_event: "reopen"}) do
      {:ok, _} ->
        Mix.shell().info("✅ Reopened MR !#{iid}")

      {:error, reason} ->
        Mix.shell().error("Error reopening MR: #{inspect(reason)}")
    end
  end

  @spec add_comment(iid(), opts()) :: :ok | no_return()
  defp add_comment(iid, opts) do
    body_text = Keyword.get(opts, :body)

    unless body_text do
      Mix.shell().error("Error: --body is required")
      System.halt(1)
    end

    case api_post("/merge_requests/#{iid}/notes", %{body: body_text}) do
      {:ok, note} ->
        Mix.shell().info("✅ Added comment to MR !#{iid}")
        Mix.shell().info("   Comment ID: #{note["id"]}")

      {:error, reason} ->
        Mix.shell().error("Error adding comment: #{inspect(reason)}")
    end
  end

  @spec assign_mr(iid(), opts()) :: :ok | no_return()
  defp assign_mr(iid, opts) do
    username = Keyword.get(opts, :user)

    unless username do
      Mix.shell().error("Error: --user is required")
      System.halt(1)
    end

    # First lookup user ID
    case api_get_raw("https://gitlab.com/api/v4/users?username=#{username}") do
      {:ok, [user | _]} ->
        user_id = user["id"]

        case api_put("/merge_requests/#{iid}", %{assignee_ids: [user_id]}) do
          {:ok, _} ->
            Mix.shell().info("✅ Assigned MR !#{iid} to @#{username}")

          {:error, reason} ->
            Mix.shell().error("Error assigning MR: #{inspect(reason)}")
        end

      {:ok, []} ->
        Mix.shell().error("User @#{username} not found")

      {:error, reason} ->
        Mix.shell().error("Error looking up user: #{inspect(reason)}")
    end
  end

  @spec show_diff(iid(), opts()) :: :ok
  defp show_diff(iid, opts) do
    raw = Keyword.get(opts, :raw, false)

    case api_get("/merge_requests/#{iid}/changes") do
      {:ok, changes} ->
        if raw do
          print_raw_diff(changes)
        else
          print_diff_summary(changes)
        end

      {:error, :not_found} ->
        Mix.shell().error("MR !#{iid} not found")

      {:error, reason} ->
        Mix.shell().error("Error getting diff: #{inspect(reason)}")
    end
  end

  # Table printing
  @spec print_mrs_table([map()]) :: :ok
  defp print_mrs_table(mrs) do
    header = """
    ┌──────┬────────────────────────────────────────────────────────┬──────────────┬──────────────────────┐
    │ IID  │ Title                                                  │ State        │ Source → Target      │
    ├──────┼────────────────────────────────────────────────────────┼──────────────┼──────────────────────┤
    """

    Mix.shell().info(header)

    Enum.each(mrs, fn mr ->
      iid = String.pad_trailing("!#{mr["iid"]}", 4)
      title = mr["title"] |> String.slice(0, 52) |> String.pad_trailing(54)
      state = format_mr_state(mr["state"])
      source_target = "#{mr["source_branch"]} → #{mr["target_branch"]}" |> String.slice(0, 18) |> String.pad_trailing(20)

      Mix.shell().info("│ #{iid} │ #{title} │ #{state} │ #{source_target} │")
    end)

    Mix.shell().info("└──────┴────────────────────────────────────────────────────────┴──────────────┴──────────────────────┘")
    Mix.shell().info("\nTotal: #{length(mrs)} merge requests")
  end

  @spec print_mr_detail(map()) :: :ok
  defp print_mr_detail(mr) do
    Mix.shell().info("""

    Merge Request !#{mr["iid"]}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    Title:       #{mr["title"]}
    State:       #{format_mr_state(mr["state"])}
    Author:      @#{get_in(mr, ["author", "username"])}
    Assignees:   #{format_assignees(mr["assignees"])}
    Reviewer:    #{format_reviewer(mr)}
    Source:      #{mr["source_branch"]} → #{mr["target_branch"]}
    Merge:       #{format_merge_status(mr)}
    Pipeline:    #{format_pipeline_status(mr)}
    Created:     #{mr["created_at"]}
    Updated:     #{mr["updated_at"]}
    URL:         #{mr["web_url"]}

    Changes:     +#{mr["changes_count"] || "?"} files
    Commits:     #{get_in(mr, ["user_notes_count"]) || "?"} comments

    Description:
    #{mr["description"] || "(no description)"}
    """)
  end

  @spec print_diff_summary(map()) :: :ok
  defp print_diff_summary(changes) do
    files = changes["changes"] || []

    Mix.shell().info("\nDiff Summary")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Files changed: #{length(files)}")

    Enum.each(files, fn file ->
      old_path = file["old_path"]
      new_path = file["new_path"]

      path = if old_path == new_path do
        "📝 #{new_path}"
      else
        "📝 #{old_path} → #{new_path}"
      end

      Mix.shell().info(path)
    end)
  end

  @spec print_raw_diff(map()) :: :ok
  defp print_raw_diff(changes) do
    files = changes["changes"] || []

    Enum.each(files, fn file ->
      Mix.shell().info("diff --git a/#{file["old_path"]} b/#{file["new_path"]}")
      Mix.shell().info(file["diff"] || "")
    end)
  end

  @spec format_mr_state(String.t()) :: String.t()
  defp format_mr_state("opened"), do: "opened (active)"
  defp format_mr_state("merged"), do: "merged"
  defp format_mr_state("closed"), do: "closed"
  defp format_mr_state(state), do: String.pad_trailing(state, 12)

  @spec format_assignees([map()] | nil) :: String.t()
  defp format_assignees(nil), do: "None"
  defp format_assignees([]), do: "None"
  defp format_assignees(assignees) do
    assignees
    |> Enum.map(&("@" <> &1["username"]))
    |> Enum.join(", ")
  end

  @spec format_reviewer(map()) :: String.t()
  defp format_reviewer(mr) do
    case get_in(mr, ["merge_user", "username"]) do
      nil -> "None"
      username -> "@#{username}"
    end
  end

  @spec format_merge_status(map()) :: String.t()
  defp format_merge_status(mr) do
    case mr["merge_status"] do
      "can_be_merged" -> "✅ Ready"
      "cannot_be_merged" -> "❌ Conflicts"
      "checking" -> "🔄 Checking"
      status -> status || "Unknown"
    end
  end

  @spec format_pipeline_status(map()) :: String.t()
  defp format_pipeline_status(mr) do
    case get_in(mr, ["head_pipeline", "status"]) do
      "success" -> "✅ Passed"
      "failed" -> "❌ Failed"
      "running" -> "🔄 Running"
      "pending" -> "⏳ Pending"
      "canceled" -> "🚫 Canceled"
      "skipped" -> "⏭️ Skipped"
      nil -> "None"
      status -> status
    end
  end

  # API helpers (same as gitlab.issues.ex)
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
