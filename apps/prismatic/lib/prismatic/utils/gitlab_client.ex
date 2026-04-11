defmodule Prismatic.Utils.GitLabClient do
  @moduledoc """
  GitLab API Client
  =================

  HTTP client for GitLab API operations used by Autoevolve system.
  Handles authentication, rate limiting, and error handling for GitLab interactions.

  ## Configuration

      config = %{
        token: "glpat-xxx",
        project_id: "korczis/prismatic-platform",
        base_url: "https://gitlab.com/api/v4"
      }

  ## Usage

      {:ok, issues} = GitLabClient.list_issues(config, %{state: "opened"})
      {:ok, issue} = GitLabClient.get_issue(config, 123)
      {:ok, comment} = GitLabClient.add_issue_comment(config, 123, "Comment text")
  """

  require Logger

  @default_base_url "https://gitlab.com/api/v4"
  @default_timeout 30_000
  # 1 second between requests
  @rate_limit_delay 1000

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Lists issues for a GitLab project.

  ## Options

  - `:state` - "opened", "closed", or "all"
  - `:labels` - Comma-separated list of labels
  - `:per_page` - Number of results per page (max 100)
  - `:page` - Page number
  - `:order_by` - "created_at", "updated_at", "priority", "due_date", "relative_position"
  - `:sort` - "asc" or "desc"
  """
  @spec list_issues(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def list_issues(config, params \\ %{}) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/issues")

    query_params =
      %{
        state: Map.get(params, :state, "opened"),
        per_page: Map.get(params, :per_page, 50)
      }
      |> maybe_add_param(params, :labels)
      |> maybe_add_param(params, :page)
      |> maybe_add_param(params, :order_by)
      |> maybe_add_param(params, :sort)

    make_request(config, :get, url, query: query_params)
  end

  @doc """
  Gets a specific issue by ID.
  """
  @spec get_issue(map(), integer()) :: {:ok, map()} | {:error, term()}
  def get_issue(config, issue_id) when is_integer(issue_id) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/issues/#{issue_id}")

    make_request(config, :get, url)
  end

  @doc """
  Adds a comment to an issue.
  """
  @spec add_issue_comment(map(), integer(), String.t()) :: {:ok, map()} | {:error, term()}
  def add_issue_comment(config, issue_id, comment_text) when is_integer(issue_id) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/issues/#{issue_id}/notes")

    body = %{body: comment_text}

    make_request(config, :post, url, json: body)
  end

  @doc """
  Adds labels to an issue.
  """
  @spec add_issue_labels(map(), integer(), [String.t()]) :: {:ok, map()} | {:error, term()}
  def add_issue_labels(config, issue_id, labels) when is_integer(issue_id) and is_list(labels) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/issues/#{issue_id}")

    # Get current issue to preserve existing labels
    case get_issue(config, issue_id) do
      {:ok, issue} ->
        current_labels = extract_label_names(issue["labels"] || [])
        all_labels = (current_labels ++ labels) |> Enum.uniq()

        body = %{labels: Enum.join(all_labels, ",")}
        make_request(config, :put, url, json: body)

      {:error, reason} = error ->
        Logger.error("Failed to get issue for label update: #{reason}")
        error
    end
  end

  @doc """
  Gets notes (comments) for an issue.
  """
  @spec get_issue_notes(map(), integer()) :: {:ok, [map()]} | {:error, term()}
  def get_issue_notes(config, issue_id) when is_integer(issue_id) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/issues/#{issue_id}/notes")

    make_request(config, :get, url)
  end

  @doc """
  Gets merge requests related to an issue.
  """
  @spec get_issue_related_merge_requests(map(), integer()) :: {:ok, [map()]} | {:error, term()}
  def get_issue_related_merge_requests(config, issue_id) when is_integer(issue_id) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/issues/#{issue_id}/related_merge_requests")

    make_request(config, :get, url)
  end

  @doc """
  Searches for issues.
  """
  @spec search_issues(map(), map()) :: {:ok, [map()]} | {:error, term()}
  def search_issues(config, params) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/search")

    query_params =
      %{
        scope: "issues",
        search: Map.get(params, :search, "")
      }
      |> maybe_add_param(params, :state)
      |> maybe_add_param(params, :per_page)

    make_request(config, :get, url, query: query_params)
  end

  @doc """
  Updates an issue.
  """
  @spec update_issue(map(), integer(), map()) :: {:ok, map()} | {:error, term()}
  def update_issue(config, issue_id, update_params) when is_integer(issue_id) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/issues/#{issue_id}")

    make_request(config, :put, url, json: update_params)
  end

  @doc """
  Closes an issue.
  """
  @spec close_issue(map(), integer()) :: {:ok, map()} | {:error, term()}
  def close_issue(config, issue_id) when is_integer(issue_id) do
    update_issue(config, issue_id, %{state_event: "close"})
  end

  @doc """
  Gets project information.
  """
  @spec get_project(map()) :: {:ok, map()} | {:error, term()}
  def get_project(config) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}")

    make_request(config, :get, url)
  end

  # ============================================================================
  # PIPELINE API
  # ============================================================================

  @doc """
  Gets the latest pipeline for a branch.

  ## Parameters

  - `config` - GitLab configuration map
  - `branch` - Branch name (default: "main")

  ## Examples

      {:ok, pipeline} = GitLabClient.get_latest_pipeline(config, "main")
  """
  @spec get_latest_pipeline(map(), String.t()) :: {:ok, map()} | {:error, term()}
  def get_latest_pipeline(config, branch \\ "main") do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/pipelines")

    query_params = %{
      ref: branch,
      per_page: 1,
      order_by: "id",
      sort: "desc"
    }

    case make_request(config, :get, url, query: query_params) do
      {:ok, [pipeline | _]} -> {:ok, pipeline}
      {:ok, []} -> {:error, :not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Triggers a new pipeline on a branch.

  ## Parameters

  - `config` - GitLab configuration map
  - `branch` - Branch name to trigger pipeline on
  - `variables` - Optional map of CI/CD variables

  ## Examples

      {:ok, pipeline} = GitLabClient.trigger_pipeline(config, "main")
      {:ok, pipeline} = GitLabClient.trigger_pipeline(config, "main", %{DEPLOY_ENV: "staging"})
  """
  @spec trigger_pipeline(map(), String.t(), map()) :: {:ok, map()} | {:error, term()}
  def trigger_pipeline(config, branch, variables \\ %{}) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/pipeline")

    body =
      %{ref: branch}
      |> maybe_add_variables(variables)

    make_request(config, :post, url, json: body)
  end

  @doc """
  Gets a specific pipeline by ID.

  ## Parameters

  - `config` - GitLab configuration map
  - `pipeline_id` - Pipeline ID

  ## Examples

      {:ok, pipeline} = GitLabClient.get_pipeline(config, 12_345)
  """
  @spec get_pipeline(map(), pos_integer()) :: {:ok, map()} | {:error, term()}
  def get_pipeline(config, pipeline_id) when is_integer(pipeline_id) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/pipelines/#{pipeline_id}")

    make_request(config, :get, url)
  end

  @doc """
  Waits for a pipeline to complete, polling at the specified interval.

  ## Parameters

  - `config` - GitLab configuration map
  - `pipeline_id` - Pipeline ID to monitor
  - `opts` - Options:
    - `:poll_interval` - Milliseconds between polls (default: 5000)
    - `:timeout` - Maximum wait time in milliseconds (default: 1_800_000 = 30 minutes)

  ## Examples

      {:ok, pipeline} = GitLabClient.wait_for_pipeline(config, 12_345)
      {:ok, pipeline} = GitLabClient.wait_for_pipeline(config, 12_345, poll_interval: 10_000)
  """
  @spec wait_for_pipeline(map(), pos_integer(), keyword()) :: {:ok, map()} | {:error, term()}
  def wait_for_pipeline(config, pipeline_id, opts \\ []) when is_integer(pipeline_id) do
    poll_interval = Keyword.get(opts, :poll_interval, 5_000)
    timeout = Keyword.get(opts, :timeout, 1_800_000)
    deadline = System.monotonic_time(:millisecond) + timeout

    do_wait_for_pipeline(config, pipeline_id, poll_interval, deadline)
  end

  defp do_wait_for_pipeline(config, pipeline_id, poll_interval, deadline) do
    now = System.monotonic_time(:millisecond)

    if now >= deadline do
      {:error, :timeout}
    else
      case get_pipeline(config, pipeline_id) do
        {:ok, %{"status" => status} = pipeline}
        when status in ["success", "failed", "canceled", "skipped"] ->
          {:ok, pipeline}

        {:ok, _pipeline} ->
          # Pipeline still running, wait and poll again
          receive do
          after
            poll_interval -> do_wait_for_pipeline(config, pipeline_id, poll_interval, deadline)
          end

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Retries a failed pipeline.

  ## Parameters

  - `config` - GitLab configuration map
  - `pipeline_id` - Pipeline ID to retry

  ## Examples

      {:ok, pipeline} = GitLabClient.retry_pipeline(config, 12_345)
  """
  @spec retry_pipeline(map(), pos_integer()) :: {:ok, map()} | {:error, term()}
  def retry_pipeline(config, pipeline_id) when is_integer(pipeline_id) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/pipelines/#{pipeline_id}/retry")

    make_request(config, :post, url, json: %{})
  end

  @doc """
  Cancels a running pipeline.

  ## Parameters

  - `config` - GitLab configuration map
  - `pipeline_id` - Pipeline ID to cancel

  ## Examples

      {:ok, pipeline} = GitLabClient.cancel_pipeline(config, 12_345)
  """
  @spec cancel_pipeline(map(), pos_integer()) :: {:ok, map()} | {:error, term()}
  def cancel_pipeline(config, pipeline_id) when is_integer(pipeline_id) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/pipelines/#{pipeline_id}/cancel")

    make_request(config, :post, url, json: %{})
  end

  @doc """
  Gets jobs for a specific pipeline.

  ## Parameters

  - `config` - GitLab configuration map
  - `pipeline_id` - Pipeline ID

  ## Examples

      {:ok, jobs} = GitLabClient.get_pipeline_jobs(config, 12_345)
  """
  @spec get_pipeline_jobs(map(), pos_integer()) :: {:ok, [map()]} | {:error, term()}
  def get_pipeline_jobs(config, pipeline_id) when is_integer(pipeline_id) do
    project_id = encode_project_id(config.project_id)
    url = build_url(config, "/projects/#{project_id}/pipelines/#{pipeline_id}/jobs")

    make_request(config, :get, url)
  end

  @doc """
  Alias for get_project/1 for compatibility with Mix.Tasks.Gitlab.
  """
  @spec get_project_info(map()) :: {:ok, map()} | {:error, term()}
  def get_project_info(config), do: get_project(config)

  # ============================================================================
  # HTTP REQUEST HANDLING
  # ============================================================================

  defp make_request(config, method, url, opts \\ []) do
    # Rate limiting - use receive/after instead of blocking Process.sleep
    receive do
    after
      @rate_limit_delay -> :ok
    end

    headers = build_headers(config)
    timeout = Map.get(config, :timeout, @default_timeout)

    finch_opts = [
      receive_timeout: timeout,
      pool_timeout: timeout
    ]

    _request_opts =
      [
        method: method,
        url: url,
        headers: headers
      ] ++ opts ++ finch_opts

    Logger.debug("GitLab API request: #{method} #{url}")

    try do
      case apply(Finch, :build, build_finch_args(method, url, headers, opts)) do
        request ->
          case Finch.request(request, Prismatic.Finch) do
            {:ok, %Finch.Response{status: status, body: body}} when status in 200..299 ->
              case Jason.decode(body) do
                {:ok, json} ->
                  {:ok, json}

                {:error, reason} ->
                  Logger.error("GitLab API JSON decode error: #{inspect(reason)}")
                  {:error, "JSON decode error: #{inspect(reason)}"}
              end

            {:ok, %Finch.Response{status: status, body: body}} ->
              error_msg = parse_error_response(body, status)
              Logger.error("GitLab API error #{status}: #{error_msg}")
              {:error, "GitLab API error #{status}: #{error_msg}"}

            {:error, reason} ->
              Logger.error("GitLab API request failed: #{inspect(reason)}")
              {:error, "Request failed: #{inspect(reason)}"}
          end
      end
    rescue
      error ->
        Logger.error("GitLab API request exception: #{inspect(error)}")
        {:error, "Request exception: #{Exception.message(error)}"}
    end
  end

  defp build_finch_args(:get, url, headers, opts) do
    query = Keyword.get(opts, :query, %{})
    query_string = URI.encode_query(query)
    full_url = if query_string != "", do: "#{url}?#{query_string}", else: url

    [:get, full_url, headers]
  end

  defp build_finch_args(method, url, headers, opts) when method in [:post, :put, :patch] do
    case Keyword.get(opts, :json) do
      nil ->
        [method, url, headers]

      json_data ->
        body = Jason.encode!(json_data)
        [method, url, headers, body]
    end
  end

  defp build_finch_args(method, url, headers, _opts) do
    [method, url, headers]
  end

  defp build_headers(config) do
    [
      {"authorization", "Bearer #{config.token}"},
      {"content-type", "application/json"},
      {"user-agent", "Prismatic-Autoevolve/1.0"}
    ]
  end

  defp build_url(config, path) do
    base_url = Map.get(config, :base_url, @default_base_url)
    "#{base_url}#{path}"
  end

  defp parse_error_response(body, status) do
    case Jason.decode(body) do
      {:ok, %{"message" => message}} -> message
      {:ok, %{"error" => error}} -> error
      _ -> "HTTP #{status}"
    end
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  defp encode_project_id(project_id) when is_binary(project_id) do
    # URL encode project ID (e.g., "korczis/prismatic-platform" -> "korczis%2Fprismatic-platform")
    URI.encode(project_id)
  end

  defp encode_project_id(project_id) when is_integer(project_id) do
    to_string(project_id)
  end

  defp maybe_add_param(query_params, params, key) do
    case Map.get(params, key) do
      nil -> query_params
      value -> Map.put(query_params, key, value)
    end
  end

  defp extract_label_names(labels) do
    Enum.map(labels, fn
      %{"name" => name} -> name
      label when is_binary(label) -> label
      _ -> nil
    end)
    |> Enum.filter(&(&1 != nil))
  end

  defp maybe_add_variables(body, variables) when variables == %{}, do: body

  defp maybe_add_variables(body, variables) do
    # Convert variables map to GitLab format: [%{key: "KEY", value: "value"}, ...]
    variables_list =
      Enum.map(variables, fn {key, value} ->
        %{key: to_string(key), value: to_string(value)}
      end)

    Map.put(body, :variables, variables_list)
  end

  # ============================================================================
  # CONFIGURATION VALIDATION
  # ============================================================================

  @doc """
  Validates GitLab configuration.
  """
  @spec validate_config(map()) :: :ok | {:error, String.t()}
  def validate_config(config) do
    required_fields = [:token, :project_id]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(config, field) or is_nil(Map.get(config, field)) or
          Map.get(config, field) == ""
      end)

    if missing_fields != [] do
      {:error, "Missing required GitLab config fields: #{inspect(missing_fields)}"}
    else
      :ok
    end
  end

  @doc """
  Tests GitLab API connectivity and authentication.
  """
  @spec test_connection(map()) :: :ok | {:error, String.t()}
  def test_connection(config) do
    case validate_config(config) do
      :ok ->
        case get_project(config) do
          {:ok, _project} ->
            Logger.info("GitLab API connection test successful")
            :ok

          {:error, reason} ->
            Logger.error("GitLab API connection test failed: #{reason}")
            {:error, "Connection test failed: #{reason}"}
        end

      {:error, reason} = error ->
        Logger.error("GitLab config validation failed: #{reason}")
        error
    end
  end
end
