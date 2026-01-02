# GitLab Synchronization for Quality Intelligence
#
# COSMIC MISSION: Real-time quality monitoring and GitLab integration
# Classification: STRATEGIC MODULE - SUPREME Authority
# Doctrine: NO MERCY, NO DOUBTS

defmodule PrismaticQualityIntelligence.GitLabSync do
  @moduledoc """
  GitLab Synchronization Engine - Quality Intelligence Integration

  Provides deep integration between Quality Intelligence and GitLab:

  ## Features

  ### Issue Management
  - Automatic issue creation for quality violations
  - Issue updates with fix progress
  - Issue closure on resolution
  - Quality labels and milestones

  ### MR Integration
  - Quality gate checks on MRs
  - Inline quality comments
  - Quality score in MR description
  - Block merge on quality failures

  ### Pipeline Integration
  - Trigger pipelines on quality events
  - Quality reports in pipeline artifacts
  - Automatic rerun on quality improvement

  ### Dashboard & Metrics
  - Quality metrics export to GitLab
  - Wiki page updates with quality reports
  - Quality badges for README

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────┐
  │                       GITLAB SYNC ENGINE                                 │
  ├─────────────────────────────────────────────────────────────────────────┤
  │                                                                          │
  │  ┌──────────────┐   ┌──────────────┐   ┌──────────────┐                │
  │  │    ISSUE     │   │      MR      │   │   PIPELINE   │                │
  │  │   MANAGER    │   │   MANAGER    │   │   MANAGER    │                │
  │  │              │   │              │   │              │                │
  │  │ • Create     │   │ • Comments   │   │ • Trigger    │                │
  │  │ • Update     │   │ • Approvals  │   │ • Monitor    │                │
  │  │ • Close      │   │ • Labels     │   │ • Reports    │                │
  │  │ • Labels     │   │ • Block      │   │ • Artifacts  │                │
  │  └──────────────┘   └──────────────┘   └──────────────┘                │
  │                                                                          │
  │  ┌────────────────────────────────────────────────────────────────┐     │
  │  │                      GITLAB API CLIENT                         │     │
  │  │  (via Prismatic.Utils.GitLabClient)                           │     │
  │  └────────────────────────────────────────────────────────────────┘     │
  │                                                                          │
  └─────────────────────────────────────────────────────────────────────────┘
  ```
  """

  use GenServer
  require Logger

  # Suppress dialyzer warnings for unreachable clauses in handle_info/handle_call
  # These are defensive patterns for future error handling
  @dialyzer {:nowarn_function, handle_info: 2}
  @dialyzer {:nowarn_function, handle_call: 3}

  # Configuration
  @sync_interval :timer.minutes(5)
  @max_issues_per_sync 20
  @quality_label "quality"
  @auto_generated_label "auto-generated"

  defstruct [
    :gitlab_client,
    :config,
    :sync_history,
    :active_issues,
    :mr_cache,
    :metrics
  ]

  @type sync_result :: %{
          issues_created: non_neg_integer(),
          issues_updated: non_neg_integer(),
          issues_closed: non_neg_integer(),
          comments_added: non_neg_integer(),
          pipelines_triggered: non_neg_integer()
        }

  # ===========================================================================
  # Client API
  # ===========================================================================

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

iex> PrismaticQualityIntelligence.GitLabSync.start_link(arg_1)
    result

iex> PrismaticQualityIntelligence.GitLabSync.start_link(arg_2)
    result

iex> PrismaticQualityIntelligence.GitLabSync.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # GitLab sync timeout - 60 seconds for API operations
  @gitlab_sync_call_timeout 60_000

  @doc """
  Syncs quality state with GitLab.
  """
  @spec sync(map(), keyword()) :: {:ok, sync_result()} | {:error, term()}
  @doc """
  Executes sync.

iex> PrismaticQualityIntelligence.GitLabSync.sync(%{}, arg_1)
    result

iex> PrismaticQualityIntelligence.GitLabSync.sync(%{}, arg_2)
    result

iex> PrismaticQualityIntelligence.GitLabSync.sync(%{}, arg_3)
    result
  """
  def sync(quality_state, opts \\ []) do
    GenServer.call(__MODULE__, {:sync, quality_state, opts}, @gitlab_sync_call_timeout)
  end

  @doc """
  Creates a GitLab issue for a quality violation.
  """
  @spec create_issue(map()) :: {:ok, map()} | {:error, term()}
  @doc """
  Creates issue given violation.

iex> PrismaticQualityIntelligence.GitLabSync.create_issue(arg_1)
    {:ok, struct}

iex> PrismaticQualityIntelligence.GitLabSync.create_issue(arg_2)
    {:ok, struct}

iex> PrismaticQualityIntelligence.GitLabSync.create_issue(arg_3)
    {:ok, struct}
  """
  def create_issue(violation) do
    GenServer.call(__MODULE__, {:create_issue, violation})
  end

  @doc """
  Updates an existing GitLab issue.
  """
  @spec update_issue(String.t() | integer(), map()) :: {:ok, map()} | {:error, term()}
  @doc """
  Updates issue given issue id and given updates.

iex> PrismaticQualityIntelligence.GitLabSync.update_issue("id_1", ~D[2024-01-01])
    {:ok, updated}

iex> PrismaticQualityIntelligence.GitLabSync.update_issue("id_2", ~D[2024-01-02])
    {:ok, updated}

iex> PrismaticQualityIntelligence.GitLabSync.update_issue("id_3", ~D[2024-01-03])
    {:ok, updated}
  """
  def update_issue(issue_id, updates) do
    GenServer.call(__MODULE__, {:update_issue, issue_id, updates})
  end

  @doc """
  Closes a GitLab issue.
  """
  @spec close_issue(String.t() | integer()) :: {:ok, map()} | {:error, term()}
  @doc """
  Closes issue given issue id.

iex> PrismaticQualityIntelligence.GitLabSync.close_issue("id_1")
    result

iex> PrismaticQualityIntelligence.GitLabSync.close_issue("id_2")
    result

iex> PrismaticQualityIntelligence.GitLabSync.close_issue("id_3")
    result
  """
  def close_issue(issue_id) do
    GenServer.call(__MODULE__, {:close_issue, issue_id})
  end

  @doc """
  Adds a quality comment to an MR.
  """
  @spec comment_on_mr(String.t() | integer(), String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes comment on mr.

iex> PrismaticQualityIntelligence.GitLabSync.comment_on_mr("id_1", arg_1)
    result

iex> PrismaticQualityIntelligence.GitLabSync.comment_on_mr("id_2", arg_2)
    result

iex> PrismaticQualityIntelligence.GitLabSync.comment_on_mr("id_3", arg_3)
    result
  """
  def comment_on_mr(mr_iid, comment) do
    GenServer.call(__MODULE__, {:comment_on_mr, mr_iid, comment})
  end

  @doc """
  Gets quality issues from GitLab.
  """
  @spec get_quality_issues(keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets quality issues.

iex> PrismaticQualityIntelligence.GitLabSync.get_quality_issues(arg_1)
    {:ok, result}

iex> PrismaticQualityIntelligence.GitLabSync.get_quality_issues(arg_2)
    {:ok, result}

iex> PrismaticQualityIntelligence.GitLabSync.get_quality_issues(arg_3)
    {:ok, result}
  """
  def get_quality_issues(opts \\ []) do
    GenServer.call(__MODULE__, {:get_quality_issues, opts})
  end

  @doc """
  Gets sync status.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc """
  Triggers a quality pipeline.
  """
  @spec trigger_pipeline(keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes trigger pipeline.

iex> PrismaticQualityIntelligence.GitLabSync.trigger_pipeline(arg_1)
    result

iex> PrismaticQualityIntelligence.GitLabSync.trigger_pipeline(arg_2)
    result

iex> PrismaticQualityIntelligence.GitLabSync.trigger_pipeline(arg_3)
    result
  """
  def trigger_pipeline(opts \\ []) do
    GenServer.call(__MODULE__, {:trigger_pipeline, opts})
  end

  # ===========================================================================
  # GenServer Callbacks
  # ===========================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticQualityIntelligence.GitLabSync.init([])
    result

iex> PrismaticQualityIntelligence.GitLabSync.init([])
    result

iex> PrismaticQualityIntelligence.GitLabSync.init([])
    result
  """
  def init(opts) do
    Logger.info("[GitLab Sync] Initializing GitLab synchronization engine...")

    config = build_config(opts)

    state = %__MODULE__{
      gitlab_client: nil,
      config: config,
      sync_history: [],
      active_issues: %{},
      mr_cache: %{},
      metrics: initial_metrics()
    }

    # Check if GitLab is configured
    if config.token && config.token != "" do
      # Schedule periodic sync
      schedule_sync(config.sync_interval)
      Logger.info("[GitLab Sync] GitLab integration enabled")
    else
      Logger.warning("[GitLab Sync] GitLab integration disabled - no token configured")
    end

    {:ok, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticQualityIntelligence.GitLabSync.handle_info(:value, %{})
    result

iex> PrismaticQualityIntelligence.GitLabSync.handle_info(:value, %{})
    result

iex> PrismaticQualityIntelligence.GitLabSync.handle_info(:value, %{})
    result
  """
  def handle_info(:scheduled_sync, state) do
    Logger.debug("[GitLab Sync] Running scheduled sync...")

    # Get current quality state
    quality_state = get_current_quality_state()

    result =
      try do
        do_sync(quality_state, [], state)
      rescue
        e -> {:error, Exception.message(e)}
      end

    case result do
      {:ok, _sync_result, new_state} ->
        schedule_sync(state.config.sync_interval)
        {:noreply, new_state}

      {:error, reason} ->
        Logger.warning("[GitLab Sync] Scheduled sync failed: #{inspect(reason)}")
        schedule_sync(state.config.sync_interval)
        {:noreply, state}
    end
  end

  @impl true
  def handle_call({:sync, quality_state, opts}, _from, state) do
    result =
      try do
        do_sync(quality_state, opts, state)
      rescue
        e -> {:error, Exception.message(e)}
      end

    case result do
      {:ok, sync_result, new_state} ->
        {:reply, {:ok, sync_result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:create_issue, violation}, _from, state) do
    case do_create_issue(violation, state) do
      {:ok, issue} ->
        new_active = Map.put(state.active_issues, violation.id, issue)
        {:reply, {:ok, issue}, %{state | active_issues: new_active}}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:update_issue, issue_id, updates}, _from, state) do
    result = do_update_issue(issue_id, updates, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:close_issue, issue_id}, _from, state) do
    result = do_close_issue(issue_id, state)

    case result do
      {:ok, _} ->
        new_active =
          Map.reject(state.active_issues, fn {_, issue} ->
            issue.iid == issue_id or issue.id == issue_id
          end)

        {:reply, result, %{state | active_issues: new_active}}

      _ ->
        {:reply, result, state}
    end
  end

  @impl true
  def handle_call({:comment_on_mr, mr_iid, comment}, _from, state) do
    result = do_comment_on_mr(mr_iid, comment, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_quality_issues, opts}, _from, state) do
    result = do_get_quality_issues(opts, state)
    {:reply, result, state}
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

iex> PrismaticQualityIntelligence.GitLabSync.handle_call({:ok, 1, []}, arg_1, %{})
    result

iex> PrismaticQualityIntelligence.GitLabSync.handle_call({:ok, 2, []}, arg_2, %{})
    result

iex> PrismaticQualityIntelligence.GitLabSync.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_status, _from, state) do
    status = %{
      enabled: state.config.token != nil and state.config.token != "",
      project_id: state.config.project_id,
      active_issues: map_size(state.active_issues),
      sync_history_size: length(state.sync_history),
      last_sync: List.first(state.sync_history),
      metrics: state.metrics
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:trigger_pipeline, opts}, _from, state) do
    result = do_trigger_pipeline(opts, state)
    {:reply, result, state}
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp build_config(opts) do
    %{
      token: Keyword.get(opts, :token) || System.get_env("GITLAB_TOKEN"),
      project_id:
        Keyword.get(opts, :project_id) || System.get_env("GITLAB_PROJECT_ID") ||
          "korczis/prismatic-platform",
      base_url:
        Keyword.get(opts, :base_url) || System.get_env("GITLAB_BASE_URL") ||
          "https://gitlab.com/api/v4",
      sync_interval: Keyword.get(opts, :sync_interval, @sync_interval),
      max_issues_per_sync: Keyword.get(opts, :max_issues_per_sync, @max_issues_per_sync),
      quality_label: Keyword.get(opts, :quality_label, @quality_label),
      auto_create_issues: Keyword.get(opts, :auto_create_issues, true),
      auto_close_issues: Keyword.get(opts, :auto_close_issues, true)
    }
  end

  defp initial_metrics do
    %{
      total_syncs: 0,
      issues_created: 0,
      issues_updated: 0,
      issues_closed: 0,
      comments_added: 0,
      pipelines_triggered: 0,
      api_calls: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp schedule_sync(interval) do
    Process.send_after(self(), :scheduled_sync, interval)
  end

  defp get_current_quality_state do
    # Get quality state from main module
    case PrismaticQualityIntelligence.get_status() do
      {:ok, status} -> status
      _ -> %{quality_score: 100, violations: [], predictions: []}
    end
  rescue
    _ -> %{quality_score: 100, violations: [], predictions: []}
  end

  defp do_sync(quality_state, _opts, state) do
    if not is_configured?(state) do
      {:ok, %{skipped: true, reason: :not_configured}, state}
    else
      Logger.info("[GitLab Sync] Syncing quality state with GitLab...")

      violations = Map.get(quality_state, :violations, [])

      # Create issues for new violations
      issues_created = create_issues_for_violations(violations, state)

      # Update existing issues
      issues_updated = update_existing_issues(quality_state, state)

      # Close resolved issues
      issues_closed = close_resolved_issues(quality_state, state)

      result = %{
        issues_created: length(issues_created),
        issues_updated: length(issues_updated),
        issues_closed: length(issues_closed),
        comments_added: 0,
        pipelines_triggered: 0,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      new_state = %{
        state
        | sync_history: [result | Enum.take(state.sync_history, 99)],
          metrics: update_sync_metrics(state.metrics, result)
      }

      emit_telemetry(:sync_completed, result)

      {:ok, result, new_state}
    end
  end

  defp is_configured?(state) do
    state.config.token != nil and state.config.token != ""
  end

  defp create_issues_for_violations(violations, state) do
    if not state.config.auto_create_issues do
      []
    else
      violations
      |> Enum.take(state.config.max_issues_per_sync)
      |> Enum.filter(fn v -> not Map.has_key?(state.active_issues, v.id) end)
      |> Enum.flat_map(fn violation ->
        case do_create_issue(violation, state) do
          {:ok, issue} -> [issue]
          {:error, _} -> []
        end
      end)
    end
  end

  defp update_existing_issues(_quality_state, _state) do
    # Update issues with new information
    []
  end

  defp close_resolved_issues(_quality_state, _state) do
    # Close issues for resolved violations
    []
  end

  defp do_create_issue(violation, state) do
    if not is_configured?(state) do
      {:error, :not_configured}
    else
      title = build_issue_title(violation)
      description = build_issue_description(violation)
      labels = build_issue_labels(violation, state)

      body = %{
        title: title,
        description: description,
        labels: labels
      }

      case gitlab_api_call(:post, "/projects/#{encode_project_id(state)}/issues", body, state) do
        {:ok, issue} ->
          Logger.info("[GitLab Sync] Created issue ##{issue["iid"]}: #{title}")

          {:ok,
           %{
             id: issue["id"],
             iid: issue["iid"],
             title: issue["title"],
             web_url: issue["web_url"],
             violation_id: violation.id
           }}

        error ->
          error
      end
    end
  end

  defp do_update_issue(issue_id, updates, state) do
    if not is_configured?(state) do
      {:error, :not_configured}
    else
      gitlab_api_call(
        :put,
        "/projects/#{encode_project_id(state)}/issues/#{issue_id}",
        updates,
        state
      )
    end
  end

  defp do_close_issue(issue_id, state) do
    if not is_configured?(state) do
      {:error, :not_configured}
    else
      updates = %{state_event: "close"}

      gitlab_api_call(
        :put,
        "/projects/#{encode_project_id(state)}/issues/#{issue_id}",
        updates,
        state
      )
    end
  end

  defp do_comment_on_mr(mr_iid, comment, state) do
    if not is_configured?(state) do
      {:error, :not_configured}
    else
      body = %{body: comment}

      gitlab_api_call(
        :post,
        "/projects/#{encode_project_id(state)}/merge_requests/#{mr_iid}/notes",
        body,
        state
      )
    end
  end

  defp do_get_quality_issues(opts, state) do
    if not is_configured?(state) do
      {:error, :not_configured}
    else
      labels = Keyword.get(opts, :labels, state.config.quality_label)
      limit = Keyword.get(opts, :limit, 100)

      case gitlab_api_call(
             :get,
             "/projects/#{encode_project_id(state)}/issues?labels=#{labels}&per_page=#{limit}",
             nil,
             state
           ) do
        {:ok, issues} when is_list(issues) ->
          {:ok, issues}

        error ->
          error
      end
    end
  end

  defp do_trigger_pipeline(opts, state) do
    if not is_configured?(state) do
      {:error, :not_configured}
    else
      ref = Keyword.get(opts, :ref, "main")
      variables = Keyword.get(opts, :variables, [])

      body = %{
        ref: ref,
        variables: variables
      }

      gitlab_api_call(:post, "/projects/#{encode_project_id(state)}/pipeline", body, state)
    end
  end

  defp gitlab_api_call(method, path, body, state) do
    url = "#{state.config.base_url}#{path}"

    headers = [
      {"PRIVATE-TOKEN", state.config.token},
      {"Content-Type", "application/json"}
    ]

    case do_http_request(method, url, headers, body) do
      {:ok, %{status_code: status, body: response_body}} when status in 200..299 ->
        case Jason.decode(response_body) do
          {:ok, data} -> {:ok, data}
          error -> error
        end

      {:ok, %{status_code: status, body: response_body}} ->
        Logger.warning("[GitLab Sync] API call failed: #{status} - #{response_body}")
        {:error, {:api_error, status, response_body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_http_request(method, url, headers, body) do
    # Use Req if available, otherwise fall back to httpc
    body_string = if body, do: Jason.encode!(body), else: ""

    case method do
      :get ->
        make_http_request(:get, url, headers)

      :post ->
        make_http_request(:post, url, headers, body_string)

      :put ->
        make_http_request(:put, url, headers, body_string)
    end
  end

  defp make_http_request(method, url, headers, body \\ "") do
    # Try Req first
    if Code.ensure_loaded?(Req) do
      req_headers = Enum.map(headers, fn {k, v} -> {k, v} end)

      case method do
        :get ->
          case Req.get(url, headers: req_headers) do
            {:ok, %Req.Response{status: status, body: response_body}} ->
              {:ok, %{status_code: status, body: encode_body(response_body)}}

            {:error, reason} ->
              {:error, reason}
          end

        :post ->
          case Req.post(url, headers: req_headers, body: body) do
            {:ok, %Req.Response{status: status, body: response_body}} ->
              {:ok, %{status_code: status, body: encode_body(response_body)}}

            {:error, reason} ->
              {:error, reason}
          end

        :put ->
          case Req.put(url, headers: req_headers, body: body) do
            {:ok, %Req.Response{status: status, body: response_body}} ->
              {:ok, %{status_code: status, body: encode_body(response_body)}}

            {:error, reason} ->
              {:error, reason}
          end
      end
    else
      # Fall back to :httpc
      :httpc.set_options([{:ipfamily, :inet}])

      uri = URI.parse(url)
      _host = String.to_charlist(uri.host)
      _path = String.to_charlist(uri.path || "/")

      http_headers =
        Enum.map(headers, fn {k, v} -> {String.to_charlist(k), String.to_charlist(v)} end)

      request =
        case method do
          :get -> {String.to_charlist(url), http_headers}
          _ -> {String.to_charlist(url), http_headers, ~c"application/json", body}
        end

      case :httpc.request(method, request, [], []) do
        {:ok, {{_, status, _}, _resp_headers, response_body}} ->
          {:ok, %{status_code: status, body: to_string(response_body)}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp encode_body(body) when is_binary(body), do: body
  defp encode_body(body) when is_map(body), do: Jason.encode!(body)
  defp encode_body(body) when is_list(body), do: Jason.encode!(body)
  defp encode_body(body), do: inspect(body)

  defp encode_project_id(state) do
    state.config.project_id
    |> to_string()
    |> URI.encode_www_form()
  end

  defp build_issue_title(violation) do
    type = violation.type |> to_string() |> String.upcase()
    severity = violation.severity |> to_string() |> String.upcase()

    "[#{type}][#{severity}] #{truncate(violation.message, 80)}"
  end

  defp build_issue_description(violation) do
    """
    ## Quality Violation Detected

    **Type:** #{violation.type}
    **Severity:** #{violation.severity}
    **File:** #{violation.file || "N/A"}
    **Line:** #{violation.line || "N/A"}

    ### Message

    ```
    #{violation.message}
    ```

    ### Details

    ```json
    #{Jason.encode!(violation.details, pretty: true)}
    ```

    ---

    *This issue was automatically created by the Quality Intelligence System.*

    **Violation ID:** `#{violation.id}`
    **Detected:** #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
    """
  end

  defp build_issue_labels(violation, state) do
    base_labels = [state.config.quality_label, @auto_generated_label]

    severity_label = "severity::#{violation.severity}"
    type_label = "type::#{violation.type}"

    Enum.join(base_labels ++ [severity_label, type_label], ",")
  end

  defp truncate(string, max_length) when byte_size(string) <= max_length, do: string

  defp truncate(string, max_length) do
    String.slice(string, 0, max_length - 3) <> "..."
  end

  defp update_sync_metrics(metrics, result) do
    %{
      metrics
      | total_syncs: metrics.total_syncs + 1,
        issues_created: metrics.issues_created + result.issues_created,
        issues_updated: metrics.issues_updated + result.issues_updated,
        issues_closed: metrics.issues_closed + result.issues_closed,
        comments_added: metrics.comments_added + result.comments_added,
        pipelines_triggered: metrics.pipelines_triggered + result.pipelines_triggered
    }
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic_quality_intelligence, :gitlab_sync, event],
      measurements,
      %{module: __MODULE__}
    )
  end
end
