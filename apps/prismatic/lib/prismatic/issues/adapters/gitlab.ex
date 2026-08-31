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

  Next to the `Prismatic.Issues.Adapters.Behaviour` callbacks, which translate local
  issue structs, the module exposes a *raw* REST surface (`create_issue_raw/2`,
  `update_issue_raw/3`, `get_issue_raw/2`, `list_issues_raw/2`, `find_milestone_by_title/2`,
  `create_milestone/2`, `update_milestone/3`, `create_issue_link/4`, `list_issue_links/2`)
  used by the milestone-planning subsystem to project typed specs into GitLab.

  ## Configuration

      config :prismatic, Prismatic.Issues.Adapters.GitLab,
        token: System.get_env("GITLAB_TOKEN"),
        project_id: "mygroup/myproject",
        api_base: "https://gitlab.com/api/v4",
        label_mapping: %{
          architecture: "type::architecture",
          implementation: "type::implementation",
          testing: "type::testing"
        }

  Every public function takes `opts` as its last argument:

    - `:config` — map merged over the application config (`project_id`, `token`,
      `api_base`, `label_mapping`, `req_options`, `auth_scheme` — `:private_token`
      (default, `PRIVATE-TOKEN` header) or `:bearer` for OAuth access tokens)
    - `:req_options` — keyword list merged into every `Req` call, after
      `config[:req_options]`. Tests inject
      `plug: {Req.Test, Prismatic.Issues.Adapters.GitLab}` here so no socket is opened.

  A missing `project_id` or `token` short-circuits to `{:error, :missing_project_id}` or
  `{:error, :missing_token}` before any request is built.

  ## Usage

      # Sync all issues to GitLab
      {:ok, results} = GitLab.sync(issues)

      # Create single issue
      {:ok, gitlab_issue} = GitLab.create(issue)

      # Update existing issue
      {:ok, updated} = GitLab.update(issue)

      # Close issue
      {:ok, closed} = GitLab.close(issue)

      # Raw surface used by milestone planning
      {:ok, milestone} = GitLab.find_milestone_by_title("Sprint 12")
      {:ok, issue} = GitLab.create_issue_raw(%{title: "Wire it", labels: ["type::feature"]})

  Two listing APIs coexist: `list_remote/1` (one page, `state=opened` by default, returns issue
  structs) predates `list_issues_raw/2` (paginated, `state=all`, raw maps, fails closed when the
  page budget is exceeded). New code should use the raw listing.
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

  # Attribute allow-lists for the raw REST surface. Only present, non-nil keys are sent.
  @milestone_create_keys [:title, :description, :due_date, :start_date]
  @milestone_update_keys [:title, :description, :due_date, :start_date, :state_event]
  @issue_create_keys [:title, :description, :labels, :milestone_id, :assignee_ids, :due_date]
  @issue_update_keys [
    :title,
    :description,
    :labels,
    :add_labels,
    :remove_labels,
    :milestone_id,
    :state_event,
    :due_date
  ]
  @issue_list_keys [:milestone, :search, :in, :state, :labels, :per_page, :page, :order_by, :sort]

  # Attributes whose list values GitLab expects as a comma-separated string.
  @csv_keys [:labels, :add_labels, :remove_labels]
  # Attributes that accept a `Date` and are sent as ISO 8601.
  @date_keys [:due_date, :start_date]

  @default_max_pages 10

  @typedoc "Milestone as returned by the raw surface and `list_milestones/1`."
  @type milestone :: %{
          id: integer() | nil,
          iid: integer() | nil,
          title: String.t() | nil,
          description: String.t() | nil,
          state: String.t() | nil,
          due_date: Date.t() | nil,
          start_date: Date.t() | nil,
          web_url: String.t() | nil
        }

  @typedoc """
  Issue as returned by the raw surface: the `fetch/2` shape plus `:id`, `:iid`, `:web_url`,
  `:state` (raw GitLab state string), `:created_at`, `:updated_at`, with `:labels` as the raw
  label strings and `:milestone` as `%{id, iid, title}` or `nil`.
  """
  @type raw_issue :: %{required(atom()) => term()}

  @typedoc "Issue link entry as returned by `create_issue_link/4` and `list_issue_links/2`."
  @type issue_link :: %{
          issue_link_id: integer() | nil,
          link_type: String.t() | nil,
          iid: integer() | nil,
          state: String.t() | nil,
          title: String.t() | nil,
          source_iid: integer() | nil,
          target_iid: integer() | nil
        }

  @typedoc "Failure reasons shared by every request-issuing function."
  @type error_reason ::
          {:api_error, non_neg_integer(), term()}
          | {:unexpected_response, term()}
          | :missing_project_id
          | :missing_token
          | :not_found
          | Exception.t()

  @doc """
  Get ANSI color for priority level.
  """
  @spec priority_color(atom() | String.t() | nil) :: atom()
  def priority_color(priority) do
    Map.get(@priority_colors, priority, :white)
  end

  @doc """
  Get ANSI color for status.
  """
  @spec status_color(atom() | String.t() | nil) :: atom()
  def status_color(status) do
    Map.get(@status_colors, status, :white)
  end

  @doc """
  Get ANSI color for a label.
  """
  @spec label_color(term()) :: atom()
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
  @spec format_issue_colored(struct() | map()) :: map()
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
  @spec sync([struct()], keyword()) :: {:ok, map()}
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
    project_id = project_segment(config)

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
        project_id = project_segment(config)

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
  @spec close(struct(), keyword()) :: {:ok, :closed} | {:error, :no_external_id | error_reason()}
  def close(issue, opts \\ []) do
    config = get_config(opts)

    case issue.external_id do
      nil ->
        {:error, :no_external_id}

      gitlab_iid ->
        body = %{state_event: "close"}
        project_id = project_segment(config)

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
  @spec add_comment(struct(), String.t(), keyword()) ::
          {:ok, map()} | {:error, :no_external_id | error_reason()}
  def add_comment(issue, comment, opts \\ []) do
    config = get_config(opts)

    case issue.external_id do
      nil ->
        {:error, :no_external_id}

      gitlab_iid ->
        body = %{body: comment}
        project_id = project_segment(config)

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
  @spec fetch(term(), keyword()) :: {:ok, struct()} | {:error, error_reason()}
  def fetch(external_id, opts \\ []) do
    config = get_config(opts)
    project_id = project_segment(config)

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
  @spec list_remote(keyword()) :: {:ok, [struct()]} | {:error, error_reason()}
  def list_remote(opts \\ []) do
    config = get_config(opts)
    project_id = project_segment(config)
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
  @spec list_comments(struct(), keyword()) ::
          {:ok, [map()]} | {:error, :no_external_id | error_reason()}
  def list_comments(issue, opts \\ []) do
    config = get_config(opts)

    case issue.external_id do
      nil ->
        {:error, :no_external_id}

      gitlab_iid ->
        project_id = project_segment(config)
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
  @spec list_milestones(keyword()) :: {:ok, [milestone()]} | {:error, error_reason()}
  def list_milestones(opts \\ []) do
    config = get_config(opts)
    project_id = project_segment(config)
    state = Keyword.get(opts, :state, "active")
    per_page = Keyword.get(opts, :per_page, 100)

    query =
      %{"state" => state, "per_page" => per_page}
      |> then(fn query ->
        case Keyword.get(opts, :search) do
          nil -> query
          search -> Map.put(query, "search", search)
        end
      end)
      |> URI.encode_query()

    path = "/projects/#{project_id}/milestones?#{query}"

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

  # ---------------------------------------------------------------------------
  # Raw REST surface (milestone planning)
  # ---------------------------------------------------------------------------

  @doc """
  Find a project milestone by its exact title.

  Issues `GET /projects/:id/milestones?title=<title>&state=all&per_page=100`. GitLab's
  `title` filter is exact already; the client-side match keeps that guarantee even if the
  server relaxes it.

  Returns `{:ok, milestone}` when found, `{:ok, nil}` when no milestone carries the title.

  ## Examples

      {:ok, %{id: 42, title: "Sprint 12"}} = GitLab.find_milestone_by_title("Sprint 12")
      {:ok, nil} = GitLab.find_milestone_by_title("does not exist")
  """
  @spec find_milestone_by_title(String.t(), keyword()) ::
          {:ok, milestone() | nil} | {:error, error_reason()}
  def find_milestone_by_title(title, opts \\ []) when is_binary(title) do
    config = get_config(opts)
    query = URI.encode_query(%{"title" => title, "state" => "all", "per_page" => 100})
    path = "/projects/#{project_segment(config)}/milestones?#{query}"

    case http_get(path, config) do
      {:ok, %{status: 200, body: milestones}} when is_list(milestones) ->
        case Enum.find(milestones, &(Map.get(&1, "title") == title)) do
          nil -> {:ok, nil}
          milestone -> {:ok, parse_milestone_full(milestone)}
        end

      {:ok, %{status: 200, body: body}} ->
        {:error, {:unexpected_response, body}}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Create a project milestone.

  Issues `POST /projects/:id/milestones`. Accepted attributes: `:title` (required by
  GitLab), `:description`, `:due_date`, `:start_date`. Dates may be `Date` structs or ISO 8601
  strings; `nil` attributes are omitted from the request.

  ## Examples

      {:ok, %{id: id, iid: iid}} =
        GitLab.create_milestone(%{title: "Sprint 12", due_date: ~D[2026-09-30]})
  """
  @spec create_milestone(map(), keyword()) :: {:ok, milestone()} | {:error, error_reason()}
  def create_milestone(attrs, opts \\ []) when is_map(attrs) do
    config = get_config(opts)
    body = request_body(attrs, @milestone_create_keys)
    path = "/projects/#{project_segment(config)}/milestones"

    case http_post(path, body, config) do
      {:ok, %{status: 201, body: milestone}} when is_map(milestone) ->
        Logger.info("[GitLab] Created milestone ##{Map.get(milestone, "iid")}")
        {:ok, parse_milestone_full(milestone)}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[GitLab] Failed to create milestone: #{status}")
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Update a project milestone by its numeric `milestone_id` (the global `id`, not the `iid`).

  Issues `PUT /projects/:id/milestones/:milestone_id`. Accepted attributes: `:title`,
  `:description`, `:due_date`, `:start_date`, `:state_event` (`"close"` | `"activate"`).
  `nil` attributes are omitted from the request.

  ## Examples

      {:ok, %{state: "closed"}} = GitLab.update_milestone(42, %{state_event: "close"})
  """
  @spec update_milestone(pos_integer() | String.t(), map(), keyword()) ::
          {:ok, milestone()} | {:error, error_reason()}
  def update_milestone(milestone_id, attrs, opts \\ []) when is_map(attrs) do
    config = get_config(opts)
    body = request_body(attrs, @milestone_update_keys)
    path = "/projects/#{project_segment(config)}/milestones/#{milestone_id}"

    case http_put(path, body, config) do
      {:ok, %{status: 200, body: milestone}} when is_map(milestone) ->
        Logger.info("[GitLab] Updated milestone #{milestone_id}")
        {:ok, parse_milestone_full(milestone)}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[GitLab] Failed to update milestone #{milestone_id}: #{status}")
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Create an issue from raw GitLab attributes (no local issue struct involved).

  Issues `POST /projects/:id/issues`. Accepted attributes: `:title`, `:description`,
  `:labels` (list, joined with `","`, or a CSV string), `:milestone_id`, `:assignee_ids`,
  `:due_date`. `nil` attributes are omitted.

  The result is the `fetch/2` issue shape extended with `:id`, `:iid`, `:web_url`, `:state`,
  `:updated_at`, raw string `:labels` and `:milestone` as `%{id, iid, title}` or `nil`.

  ## Examples

      {:ok, %{iid: iid, web_url: url}} =
        GitLab.create_issue_raw(%{title: "Wire it", labels: ["type::feature"], milestone_id: 42})
  """
  @spec create_issue_raw(map(), keyword()) :: {:ok, raw_issue()} | {:error, error_reason()}
  def create_issue_raw(attrs, opts \\ []) when is_map(attrs) do
    config = get_config(opts)
    body = request_body(attrs, @issue_create_keys)
    path = "/projects/#{project_segment(config)}/issues"

    case http_post(path, body, config) do
      {:ok, %{status: 201, body: issue}} when is_map(issue) ->
        Logger.info("[GitLab] Created issue ##{Map.get(issue, "iid")} (raw)")
        {:ok, parse_issue_raw(issue)}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[GitLab] Failed to create issue (raw): #{status}")
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Update an issue by `iid` from raw GitLab attributes.

  Issues `PUT /projects/:id/issues/:iid`. Accepted attributes: `:title`, `:description`,
  `:labels`, `:add_labels`, `:remove_labels` (lists joined with `","`), `:milestone_id`,
  `:state_event` (`"close"` | `"reopen"`), `:due_date`. `nil` attributes are omitted.

  ## Examples

      {:ok, %{state: "closed"}} = GitLab.update_issue_raw(17, %{state_event: "close"})
  """
  @spec update_issue_raw(pos_integer() | String.t(), map(), keyword()) ::
          {:ok, raw_issue()} | {:error, error_reason()}
  def update_issue_raw(iid, attrs, opts \\ []) when is_map(attrs) do
    config = get_config(opts)
    body = request_body(attrs, @issue_update_keys)
    path = "/projects/#{project_segment(config)}/issues/#{iid}"

    case http_put(path, body, config) do
      {:ok, %{status: 200, body: issue}} when is_map(issue) ->
        Logger.info("[GitLab] Updated issue ##{iid} (raw)")
        {:ok, parse_issue_raw(issue)}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[GitLab] Failed to update issue ##{iid} (raw): #{status}")
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Fetch a single issue by `iid` in the raw shape (see `create_issue_raw/2`).

  Issues `GET /projects/:id/issues/:iid`. A 404 is returned as `{:error, :not_found}`.

  ## Examples

      {:ok, %{iid: 17}} = GitLab.get_issue_raw(17)
      {:error, :not_found} = GitLab.get_issue_raw(999_999)
  """
  @spec get_issue_raw(pos_integer() | String.t(), keyword()) ::
          {:ok, raw_issue()} | {:error, error_reason()}
  def get_issue_raw(iid, opts \\ []) do
    config = get_config(opts)
    path = "/projects/#{project_segment(config)}/issues/#{iid}"

    case http_get(path, config) do
      {:ok, %{status: 200, body: issue}} when is_map(issue) ->
        {:ok, parse_issue_raw(issue)}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  List project issues in the raw shape, following pagination.

  Issues `GET /projects/:id/issues` with query parameters taken from `params`:
  `:milestone` (title), `:search`, `:in` (e.g. `"description"`), `:state` (default `"all"`),
  `:labels` (list or CSV), `:per_page` (default 100), `:page` (first page, default 1),
  `:order_by`, `:sort`.

  Pagination follows the `x-next-page` response header (falling back to `x-total-pages`)
  up to `opts[:max_pages]` pages (default #{@default_max_pages}). When more pages remain
  beyond that budget the call fails with `{:error, {:pagination_truncated, next_page}}`
  instead of returning a silently incomplete list — raise `:max_pages` if you need more.

  ## Examples

      {:ok, issues} = GitLab.list_issues_raw(%{milestone: "Sprint 12", state: "opened"})
      {:ok, issues} = GitLab.list_issues_raw(%{search: "spec:abc", in: "description"}, max_pages: 2)
  """
  @spec list_issues_raw(map(), keyword()) :: {:ok, [raw_issue()]} | {:error, error_reason()}
  def list_issues_raw(params \\ %{}, opts \\ []) when is_map(params) do
    config = get_config(opts)
    max_pages = opts |> Keyword.get(:max_pages, @default_max_pages) |> max(1)
    first_page = params |> fetch_attr(:page) |> to_page_number() || 1
    query = params |> issue_list_query() |> Map.delete("page")
    path = "/projects/#{project_segment(config)}/issues"

    fetch_issue_pages(path, query, config, first_page, max_pages, [])
  end

  @doc """
  Link two issues of the configured project.

  Issues `POST /projects/:id/issues/:iid/links` with `target_project_id` set to the
  configured project (numeric id or `namespace/path`, sent verbatim in the JSON body, which
  is how GitLab resolves projects from a JSON payload) and `target_issue_iid`.

  `link_type` defaults to `"relates_to"` and is passed through unchanged (`"blocks"` and
  `"is_blocked_by"` need a paid tier; GitLab answers with an error the caller receives).
  A `409` (link already exists) is reported as `{:ok, :already_linked}`.

  ## Examples

      {:ok, %{link_type: "relates_to", target_iid: 18}} = GitLab.create_issue_link(17, 18)
      {:ok, :already_linked} = GitLab.create_issue_link(17, 18)
  """
  @spec create_issue_link(
          pos_integer() | String.t(),
          pos_integer() | String.t(),
          String.t() | keyword(),
          keyword()
        ) :: {:ok, issue_link() | :already_linked} | {:error, error_reason()}
  def create_issue_link(iid, target_iid, link_type \\ "relates_to", opts \\ [])

  def create_issue_link(iid, target_iid, opts, []) when is_list(opts) do
    create_issue_link(iid, target_iid, "relates_to", opts)
  end

  def create_issue_link(iid, target_iid, link_type, opts)
      when is_binary(link_type) and is_list(opts) do
    config = get_config(opts)
    path = "/projects/#{project_segment(config)}/issues/#{iid}/links"

    body = %{
      target_project_id: config.project_id,
      target_issue_iid: target_iid,
      link_type: link_type
    }

    case http_post(path, body, config) do
      {:ok, %{status: 201, body: link}} when is_map(link) ->
        Logger.info("[GitLab] Linked issue ##{iid} #{link_type} ##{target_iid}")
        {:ok, parse_issue_link(link)}

      {:ok, %{status: 409}} ->
        {:ok, :already_linked}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[GitLab] Failed to link issue ##{iid} to ##{target_iid}: #{status}")
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  List the issues linked to `iid`.

  Issues `GET /projects/:id/issues/:iid/links`. Each entry carries the linked issue's
  `:iid`, `:title`, `:state`, the `:link_type` and GitLab's `:issue_link_id`.

  ## Examples

      {:ok, [%{iid: 18, link_type: "relates_to"}]} = GitLab.list_issue_links(17)
  """
  @spec list_issue_links(pos_integer() | String.t(), keyword()) ::
          {:ok, [issue_link()]} | {:error, error_reason()}
  def list_issue_links(iid, opts \\ []) do
    config = get_config(opts)
    path = "/projects/#{project_segment(config)}/issues/#{iid}/links"

    case http_get(path, config) do
      {:ok, %{status: 200, body: links}} when is_list(links) ->
        {:ok, Enum.map(links, &parse_issue_link/1)}

      {:ok, %{status: 200, body: body}} ->
        {:error, {:unexpected_response, body}}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # -- raw surface helpers ----------------------------------------------------

  # Reached only when a further page was announced but the page budget is
  # spent: fail closed. A silently truncated listing would make reconciliation
  # miss issues and the next apply create duplicates.
  defp fetch_issue_pages(_path, _query, _config, page, 0, _acc),
    do: {:error, {:pagination_truncated, page}}

  defp fetch_issue_pages(path, query, config, page, remaining, acc) do
    full_query = query |> Map.put("page", Integer.to_string(page)) |> URI.encode_query()

    case http_get("#{path}?#{full_query}", config) do
      {:ok, %{status: 200, body: []}} ->
        {:ok, collect_pages(acc)}

      {:ok, %{status: 200, body: issues} = response} when is_list(issues) ->
        acc = [Enum.map(issues, &parse_issue_raw/1) | acc]

        case next_page(Map.get(response, :headers, %{}), page) do
          nil -> {:ok, collect_pages(acc)}
          next -> fetch_issue_pages(path, query, config, next, remaining - 1, acc)
        end

      {:ok, %{status: 200, body: body}} ->
        {:error, {:unexpected_response, body}}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp collect_pages(pages), do: pages |> Enum.reverse() |> Enum.concat()

  # GitLab paginates with `x-next-page` (empty on the last page) and `x-total-pages`.
  # Req exposes response headers as a map of lists; older configurations yield tuples.
  defp next_page(headers, current_page) do
    case header_page_number(headers, "x-next-page") do
      next when is_integer(next) and next > current_page ->
        next

      _ ->
        case header_page_number(headers, "x-total-pages") do
          total when is_integer(total) and current_page < total -> current_page + 1
          _ -> nil
        end
    end
  end

  defp header_page_number(headers, name), do: headers |> header_value(name) |> to_page_number()

  defp header_value(headers, name) when is_map(headers) do
    case Map.get(headers, name) do
      [first | _] -> first
      value when is_binary(value) -> value
      _ -> nil
    end
  end

  defp header_value(headers, name) when is_list(headers) do
    case List.keyfind(headers, name, 0) do
      {_name, [first | _]} -> first
      {_name, value} when is_binary(value) -> value
      _ -> nil
    end
  end

  defp header_value(_headers, _name), do: nil

  defp to_page_number(nil), do: nil
  defp to_page_number(page) when is_integer(page) and page > 0, do: page

  defp to_page_number(page) when is_binary(page) do
    case Integer.parse(String.trim(page)) do
      {number, ""} when number > 0 -> number
      _ -> nil
    end
  end

  defp to_page_number(_), do: nil

  defp issue_list_query(params) do
    Enum.reduce(@issue_list_keys, %{"state" => "all", "per_page" => "100"}, fn key, acc ->
      case fetch_attr(params, key) do
        nil -> acc
        value -> Map.put(acc, Atom.to_string(key), query_value(key, value))
      end
    end)
  end

  defp query_value(key, list) when key in @csv_keys and is_list(list), do: Enum.join(list, ",")
  defp query_value(_key, %Date{} = date), do: Date.to_iso8601(date)
  defp query_value(_key, value), do: to_string(value)

  # Builds a request body from `attrs`, keeping only allow-listed, non-nil keys.
  defp request_body(attrs, allowed_keys) do
    Enum.reduce(allowed_keys, %{}, fn key, acc ->
      case fetch_attr(attrs, key) do
        nil -> acc
        value -> Map.put(acc, key, normalize_attr(key, value))
      end
    end)
  end

  defp fetch_attr(attrs, key) when is_map(attrs) do
    case Map.fetch(attrs, key) do
      {:ok, value} -> value
      :error -> Map.get(attrs, Atom.to_string(key))
    end
  end

  defp fetch_attr(_attrs, _key), do: nil

  defp normalize_attr(key, %Date{} = date) when key in @date_keys, do: Date.to_iso8601(date)
  defp normalize_attr(key, list) when key in @csv_keys and is_list(list), do: Enum.join(list, ",")
  defp normalize_attr(_key, value), do: value

  defp parse_issue_raw(gitlab_issue) do
    gitlab_issue
    |> parse_gitlab_issue()
    |> Map.merge(%{
      labels: gitlab_issue |> Map.get("labels", []) |> List.wrap() |> Enum.filter(&is_binary/1),
      milestone: parse_milestone_ref(Map.get(gitlab_issue, "milestone"))
    })
  end

  defp parse_milestone_ref(%{} = milestone) do
    %{
      id: Map.get(milestone, "id"),
      iid: Map.get(milestone, "iid"),
      title: Map.get(milestone, "title")
    }
  end

  defp parse_milestone_ref(_), do: nil

  # Handles both the `POST .../links` response (`source_issue`/`target_issue`/`link_type`)
  # and the `GET .../links` entries (a linked issue with `issue_link_id`/`link_type` inlined).
  defp parse_issue_link(link) when is_map(link) do
    target = Map.get(link, "target_issue") || %{}

    %{
      issue_link_id: Map.get(link, "issue_link_id"),
      link_type: Map.get(link, "link_type"),
      iid: Map.get(link, "iid") || Map.get(target, "iid"),
      state: Map.get(link, "state") || Map.get(target, "state"),
      title: Map.get(link, "title") || Map.get(target, "title"),
      source_iid: link |> Map.get("source_issue", %{}) |> Map.get("iid"),
      target_iid: Map.get(target, "iid")
    }
  end

  defp parse_issue_link(_),
    do: %{issue_link_id: nil, link_type: nil, iid: nil, state: nil, title: nil}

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
      id: Map.get(gitlab_issue, "id"),
      iid: Map.get(gitlab_issue, "iid"),
      web_url: Map.get(gitlab_issue, "web_url"),
      state: Map.get(gitlab_issue, "state"),
      created_at: Map.get(gitlab_issue, "created_at"),
      updated_at: Map.get(gitlab_issue, "updated_at"),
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
    |> Enum.flat_map(&known_label_atom/1)
  end

  defp parse_labels(_), do: []

  # Local issue labels are atoms; a GitLab label with no atom counterpart is not a local
  # label and is dropped, which is reported at debug level rather than swallowed.
  defp known_label_atom(label) do
    [String.to_existing_atom(label)]
  rescue
    _e in [ArgumentError] ->
      Logger.debug("[GitLab] Dropping label without a local atom: #{label}")
      []
  end

  defp get_config(opts) do
    app_config =
      Application.get_env(:prismatic, __MODULE__, [])
      |> Map.new()

    opts_config = Keyword.get(opts, :config, %{})

    default_config = %{
      project_id: nil,
      token: nil,
      label_mapping: %{},
      api_base: @api_base,
      req_options: []
    }

    merged =
      default_config
      |> Map.merge(app_config)
      |> Map.merge(opts_config)

    req_options =
      Keyword.merge(
        keyword_or_empty(Map.get(merged, :req_options)),
        keyword_or_empty(Keyword.get(opts, :req_options))
      )

    %{
      merged
      | api_base: api_base_or_default(Map.get(merged, :api_base)),
        req_options: req_options
    }
  end

  defp keyword_or_empty(options) when is_list(options), do: options
  defp keyword_or_empty(_), do: []

  defp api_base_or_default(base) when is_binary(base) and base != "",
    do: String.trim_trailing(base, "/")

  defp api_base_or_default(_), do: @api_base

  # URL segment for the configured project: numeric ids pass through, paths are encoded.
  defp project_segment(%{project_id: project_id}) when is_binary(project_id),
    do: URI.encode_www_form(project_id)

  defp project_segment(%{project_id: project_id}) when is_integer(project_id),
    do: Integer.to_string(project_id)

  defp project_segment(_config), do: ""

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

  # HTTP helpers — `http_request/4` is the only place that talks to Req.

  defp http_get(path, config), do: http_request(:get, path, config, [])

  defp http_post(path, body, config),
    do: http_request(:post, path, config, json: sanitize_payload(body))

  defp http_put(path, body, config),
    do: http_request(:put, path, config, json: sanitize_payload(body))

  defp http_request(method, path, config, extra_options) do
    with :ok <- ensure_credentials(config) do
      options =
        [method: method, url: api_url(config, path), headers: build_headers(config)]
        |> Keyword.merge(extra_options)
        |> Keyword.merge(keyword_or_empty(Map.get(config, :req_options)))

      case Req.request(options) do
        {:ok, %Req.Response{} = response} ->
          {:ok, %{status: response.status, body: response.body, headers: response.headers}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp api_url(config, path), do: api_base_or_default(Map.get(config, :api_base)) <> path

  defp ensure_credentials(config) do
    cond do
      not present?(Map.get(config, :project_id)) -> {:error, :missing_project_id}
      not present?(Map.get(config, :token)) -> {:error, :missing_token}
      true -> :ok
    end
  end

  defp present?(nil), do: false
  defp present?(""), do: false
  defp present?(value) when is_binary(value) or is_integer(value), do: true
  defp present?(_), do: false

  # Personal access tokens travel in `PRIVATE-TOKEN`; OAuth access tokens (for
  # example the one `glab` keeps after a browser login) must be sent as
  # `Authorization: Bearer`. `config.auth_scheme` selects the header.
  defp build_headers(%{auth_scheme: :bearer} = config) do
    [
      {"Content-Type", "application/json"},
      {"Authorization", "Bearer " <> config.token}
    ]
  end

  defp build_headers(config) do
    [
      {"Content-Type", "application/json"},
      {"PRIVATE-TOKEN", config.token}
    ]
  end
end
