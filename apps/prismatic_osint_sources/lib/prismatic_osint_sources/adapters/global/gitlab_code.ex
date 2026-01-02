defmodule PrismaticOsintSources.Adapters.Global.GitLabCode do
  @moduledoc """
  GitLab Code Search OSINT adapter for code intelligence.

  GitLab provides code search capabilities for discovering
  exposed secrets and code patterns on public GitLab instances.

  ## Features

  - **Code Search**: Full-text code search across projects
  - **Project Search**: Find repositories by name/topic
  - **User Search**: Find users and their projects
  - **Snippet Search**: Search code snippets
  - **Merge Request Search**: Find MRs by content

  ## API Documentation

  - https://docs.gitlab.com/ee/api/search.html
  - Rate Limits: 300 requests/minute (authenticated)

  ## Usage

      {:ok, state} = GitLabCode.init(token: "***REMOVED***")
      {:ok, findings} = GitLabCode.run("password=", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          token: String.t() | nil,
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://gitlab.com/api/v4"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :gitlab_code

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.init([])
    result
  """
  def init(opts) do
    token = Keyword.get(opts, :token) || System.get_env("GITLAB_TOKEN")

    {:ok,
     %{
       token: token,
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("gitlab"),
           {:ok, query} <- extract_query(subject),
           {:ok, data} <- search(query, :blobs, state) do
        findings = build_findings(query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Search GitLab.
  Scope can be: :projects, :issues, :merge_requests, :milestones, :snippet_titles, :users, :blobs
  """
  @spec search(String.t(), atom(), state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.search(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.search(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.search(arg_3, arg_3, %{})
    result
  """
  def search(query, scope, state) do
    params = URI.encode_query(%{"search" => query, "scope" => to_string(scope)})
    get_request("search?#{params}", state)
  end

  @doc """
  Search projects.
  """
  @spec search_projects(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes search projects.

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.search_projects(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.search_projects(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.search_projects(arg_3, %{})
    result
  """
  def search_projects(query, state) do
    params = URI.encode_query(%{"search" => query})
    get_request("projects?#{params}", state)
  end

  @doc """
  Search users.
  """
  @spec search_users(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes search users.

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.search_users(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.search_users(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.search_users(arg_3, %{})
    result
  """
  def search_users(query, state) do
    params = URI.encode_query(%{"search" => query})
    get_request("users?#{params}", state)
  end

  @doc """
  Get user by username.
  """
  @spec get_user(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets user given username and given state.

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.get_user("name_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.get_user("name_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.get_user("name_3", %{})
    {:ok, result}
  """
  def get_user(username, state) do
    params = URI.encode_query(%{"username" => username})
    get_request("users?#{params}", state)
  end

  @doc """
  Get user projects.
  """
  @spec get_user_projects(integer(), state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets user projects given user id and given state.

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.get_user_projects("id_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.get_user_projects("id_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.get_user_projects("id_3", %{})
    {:ok, result}
  """
  def get_user_projects(user_id, state) do
    get_request("users/#{user_id}/projects", state)
  end

  @doc """
  Get project details.
  """
  @spec get_project(integer() | String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets project given project id and given state.

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.get_project("id_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.get_project("id_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.GitLabCode.get_project("id_3", %{})
    {:ok, result}
  """
  def get_project(project_id, state) do
    encoded_id =
      if is_binary(project_id),
        do: URI.encode(project_id, &URI.char_unreserved?/1),
        else: project_id

    get_request("projects/#{encoded_id}", state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, term()} | {:error, term()}
  defp get_request(endpoint, state) do
    url = "#{state.base_url}/#{endpoint}"

    headers =
      [
        {"Accept", "application/json"},
        {"User-Agent", "PrismaticOSINT/1.0"}
      ] ++
        if state.token do
          [{"PRIVATE-TOKEN", state.token}]
        else
          []
        end

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 403, _}, _, _}} ->
        {:error, :forbidden}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("GitLab API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("GitLab HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_query(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_query(subject) when is_binary(subject) and byte_size(subject) > 0 do
    {:ok, subject}
  end

  defp extract_query(%{query: query}), do: {:ok, query}
  defp extract_query(%{code: code}), do: {:ok, code}
  defp extract_query(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), [map()]) :: [Finding.t()]
  defp build_findings(query, results) do
    total = length(results)

    # Group by project
    by_project =
      Enum.group_by(results, fn r ->
        Map.get(r, "project_id") || get_in(r, ["project", "id"])
      end)

    # Extract project names
    project_names =
      results
      |> Enum.map(fn r ->
        project = Map.get(r, "project", %{})
        Map.get(project, "path_with_namespace") || Map.get(r, "project_id")
      end)
      |> Enum.uniq()
      |> Enum.filter(& &1)

    [
      Finding.new(
        title: "GitLab: \"#{truncate(query, 30)}\" - #{total} result(s)",
        snippet: build_snippet(total, project_names, results),
        category: :technical,
        risk_level: assess_risk(query, results),
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://gitlab.com/search?search=#{URI.encode(query)}&scope=blobs",
        metadata: %{
          provider: "gitlab_code",
          query: query,
          total_count: total,
          project_count: map_size(by_project),
          projects: project_names,
          results:
            results
            |> Enum.take(20)
            |> Enum.map(fn r ->
              %{
                basename: Map.get(r, "basename"),
                path: Map.get(r, "path"),
                filename: Map.get(r, "filename"),
                project_id: Map.get(r, "project_id"),
                ref: Map.get(r, "ref"),
                startline: Map.get(r, "startline"),
                data: Map.get(r, "data") |> truncate(500)
              }
            end)
        }
      )
    ]
  end

  @spec build_snippet(integer(), [String.t()], [map()]) :: String.t()
  defp build_snippet(total, project_names, results) do
    projects_str =
      project_names
      |> Enum.take(3)
      |> Enum.join(", ")

    files =
      results
      |> Enum.take(5)
      |> Enum.map(& &1["filename"])
      |> Enum.filter(& &1)
      |> Enum.join(", ")

    """
    Total Results: #{total}
    Projects: #{length(project_names)}
    Top Projects: #{projects_str}
    Files: #{files}
    """
    |> String.trim()
  end

  @spec assess_risk(String.t(), [map()]) :: atom()
  defp assess_risk(query, results) do
    query_lower = String.downcase(query)

    sensitive_query =
      String.contains?(query_lower, ["api_key", "password", "secret", "credential", "token"])

    cond do
      sensitive_query and match?([_, _, _, _, _, _, _, _, _, _, _ | _], results) -> :critical
      sensitive_query and match?([_ | _], results) -> :high
      match?([_ | _], results) -> :low
      true -> :low
    end
  end

  @spec truncate(String.t() | nil, integer()) :: String.t()
  defp truncate(nil, _length), do: ""

  defp truncate(string, length) do
    if String.length(string) > length do
      String.slice(string, 0, length) <> "..."
    else
      string
    end
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_telemetry(term(), integer()) :: :ok
  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      %{provider: :gitlab_code, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
