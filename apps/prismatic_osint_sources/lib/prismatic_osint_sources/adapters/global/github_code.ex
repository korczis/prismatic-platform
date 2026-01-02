defmodule PrismaticOsintSources.Adapters.Global.GitHubCode do
  @moduledoc """
  GitHub Code Search OSINT adapter for code intelligence.

  GitHub provides comprehensive code search capabilities for
  discovering exposed secrets, vulnerable patterns, and code reuse.

  ## Features

  - **Code Search**: Full-text code search across public repos
  - **Secret Detection**: Find exposed API keys, credentials
  - **Author Search**: Find repositories by author
  - **Vulnerability Patterns**: Search for vulnerable code patterns
  - **License Discovery**: Find code usage and licensing

  ## API Documentation

  - https://docs.github.com/en/rest/search
  - Rate Limits: 10 requests/min (unauthenticated), 30/min (authenticated)

  ## Usage

      {:ok, state} = GitHubCode.init(token: "***REMOVED***")
      {:ok, findings} = GitHubCode.run("api_key=", state)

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

  @default_base_url "https://api.github.com"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :github_code

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.init([])
    result
  """
  def init(opts) do
    token = Keyword.get(opts, :token) || System.get_env("GITHUB_TOKEN")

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

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("github"),
           {:ok, query} <- extract_query(subject),
           {:ok, data} <- search_code(query, [], state) do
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
  Search code across GitHub.
  """
  @spec search_code(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search code.

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_code(arg_1, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_code(arg_2, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_code(arg_3, [], %{})
    result
  """
  def search_code(query, opts, state) do
    page = Keyword.get(opts, :page, 1)
    per_page = Keyword.get(opts, :per_page, 30)
    sort = Keyword.get(opts, :sort, "indexed")

    params =
      URI.encode_query(%{
        "q" => query,
        "page" => page,
        "per_page" => per_page,
        "sort" => sort
      })

    get_request("search/code?#{params}", state)
  end

  @doc """
  Search repositories.
  """
  @spec search_repos(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search repos.

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_repos(arg_1, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_repos(arg_2, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_repos(arg_3, [], %{})
    result
  """
  def search_repos(query, opts, state) do
    page = Keyword.get(opts, :page, 1)
    per_page = Keyword.get(opts, :per_page, 30)

    params = URI.encode_query(%{"q" => query, "page" => page, "per_page" => per_page})
    get_request("search/repositories?#{params}", state)
  end

  @doc """
  Search users.
  """
  @spec search_users(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search users.

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_users(arg_1, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_users(arg_2, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_users(arg_3, [], %{})
    result
  """
  def search_users(query, opts, state) do
    page = Keyword.get(opts, :page, 1)
    per_page = Keyword.get(opts, :per_page, 30)

    params = URI.encode_query(%{"q" => query, "page" => page, "per_page" => per_page})
    get_request("search/users?#{params}", state)
  end

  @doc """
  Search commits.
  """
  @spec search_commits(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search commits.

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_commits(arg_1, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_commits(arg_2, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.search_commits(arg_3, [], %{})
    result
  """
  def search_commits(query, opts, state) do
    page = Keyword.get(opts, :page, 1)
    per_page = Keyword.get(opts, :per_page, 30)

    params = URI.encode_query(%{"q" => query, "page" => page, "per_page" => per_page})
    get_request("search/commits?#{params}", state)
  end

  @doc """
  Get user profile.
  """
  @spec get_user(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets user given username and given state.

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.get_user("name_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.get_user("name_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.get_user("name_3", %{})
    {:ok, result}
  """
  def get_user(username, state) do
    get_request("users/#{username}", state)
  end

  @doc """
  Get user repositories.
  """
  @spec get_user_repos(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets user repos given username and given state.

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.get_user_repos("name_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.get_user_repos("name_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.GitHubCode.get_user_repos("name_3", %{})
    {:ok, result}
  """
  def get_user_repos(username, state) do
    get_request("users/#{username}/repos?per_page=100&sort=updated", state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, term()} | {:error, term()}
  defp get_request(endpoint, state) do
    url = "#{state.base_url}/#{endpoint}"

    headers =
      [
        {"Accept", "application/vnd.github+json"},
        {"User-Agent", "PrismaticOSINT/1.0"},
        {"X-GitHub-Api-Version", "2022-11-28"}
      ] ++
        if state.token do
          [{"Authorization", "Bearer #{state.token}"}]
        else
          []
        end

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 403, _}, response_headers, _}} ->
        # Check for rate limiting
        rate_remaining =
          response_headers
          |> Enum.find(fn {k, _v} -> String.downcase(to_string(k)) == "x-ratelimit-remaining" end)

        case rate_remaining do
          {_, "0"} -> {:error, :rate_limited}
          _ -> {:error, :forbidden}
        end

      {:ok, {{_, 422, _}, _, _}} ->
        {:error, :unprocessable_entity}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("GitHub API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("GitHub HTTP error: #{inspect(reason)}")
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
  defp extract_query(%{user: user}), do: {:ok, "user:#{user}"}
  defp extract_query(%{org: org}), do: {:ok, "org:#{org}"}
  defp extract_query(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, data) do
    items = Map.get(data, "items", [])
    total = Map.get(data, "total_count", length(items))

    # Group by repository
    by_repo = Enum.group_by(items, fn i -> get_in(i, ["repository", "full_name"]) end)

    # Analyze for sensitive patterns
    sensitive_count = count_sensitive_patterns(items)

    main_finding = [
      Finding.new(
        title: "GitHub: \"#{truncate(query, 30)}\" - #{total} result(s)",
        snippet: build_main_snippet(total, by_repo, sensitive_count),
        category: :technical,
        risk_level: assess_risk(query, sensitive_count),
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://github.com/search?type=code&q=#{URI.encode(query)}",
        metadata: %{
          provider: "github_code",
          query: query,
          total_count: total,
          items_returned: length(items),
          repositories: Map.keys(by_repo),
          repo_count: map_size(by_repo),
          sensitive_matches: sensitive_count,
          items:
            items
            |> Enum.take(20)
            |> Enum.map(fn i ->
              %{
                name: Map.get(i, "name"),
                path: Map.get(i, "path"),
                repository: get_in(i, ["repository", "full_name"]),
                html_url: Map.get(i, "html_url"),
                score: Map.get(i, "score")
              }
            end)
        }
      )
    ]

    # Add per-repo findings for significant repos
    repo_findings =
      by_repo
      |> Enum.sort_by(fn {_repo, items} -> -length(items) end)
      |> Enum.take(3)
      |> Enum.map(fn {repo, repo_items} ->
        Finding.new(
          title: "GitHub: #{repo} - #{length(repo_items)} match(es)",
          snippet: build_repo_snippet(repo_items),
          category: :technical,
          risk_level: :low,
          confidence: 0.80,
          source_type: :tech_analysis,
          source_ref: "https://github.com/#{repo}",
          metadata: %{
            provider: "github_code",
            repository: repo,
            match_count: length(repo_items),
            files: Enum.map(repo_items, & &1["path"])
          }
        )
      end)

    main_finding ++ repo_findings
  end

  @spec count_sensitive_patterns([map()]) :: integer()
  defp count_sensitive_patterns(items) do
    sensitive_patterns = [
      ~r/api[_-]?key/i,
      ~r/secret[_-]?key/i,
      ~r/password/i,
      ~r/credentials/i,
      ~r/private[_-]?key/i,
      ~r/access[_-]?token/i,
      ~r/auth[_-]?token/i
    ]

    items
    |> Enum.count(fn item ->
      path = Map.get(item, "path", "")
      name = Map.get(item, "name", "")
      content = path <> name

      Enum.any?(sensitive_patterns, fn pattern ->
        Regex.match?(pattern, content)
      end)
    end)
  end

  @spec build_main_snippet(integer(), map(), integer()) :: String.t()
  defp build_main_snippet(total, by_repo, sensitive_count) do
    repo_list =
      by_repo
      |> Enum.sort_by(fn {_repo, items} -> -length(items) end)
      |> Enum.take(3)
      |> Enum.map(fn {repo, items} -> "#{repo} (#{length(items)})" end)
      |> Enum.join(", ")

    sensitive_str =
      if sensitive_count > 0 do
        "\n⚠️ Sensitive patterns: #{sensitive_count}"
      else
        ""
      end

    """
    Total Results: #{total}
    Repositories: #{map_size(by_repo)}
    Top Repos: #{repo_list}#{sensitive_str}
    """
    |> String.trim()
  end

  @spec build_repo_snippet([map()]) :: String.t()
  defp build_repo_snippet(items) do
    files =
      items
      |> Enum.take(5)
      |> Enum.map(& &1["path"])
      |> Enum.join(", ")

    "Files: #{files}"
  end

  @spec assess_risk(String.t(), integer()) :: atom()
  defp assess_risk(query, sensitive_count) do
    query_lower = String.downcase(query)

    sensitive_query =
      String.contains?(query_lower, ["api_key", "password", "secret", "credential", "token"])

    cond do
      sensitive_query and sensitive_count > 10 -> :critical
      sensitive_query and sensitive_count > 0 -> :high
      sensitive_count > 0 -> :medium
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
      %{provider: :github_code, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
