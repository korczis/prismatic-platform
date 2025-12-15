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
