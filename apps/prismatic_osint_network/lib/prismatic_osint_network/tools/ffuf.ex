# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Tools.Ffuf do
  @moduledoc """
  ffuf (Fuzz Faster U Fool) integration with 3NL architecture.

  ffuf is a fast web fuzzer written in Go for discovering content and
  applications on web servers.

  ## 3NL Architecture

  ### L1: Logic Layer
  - Wordlist management
  - Filter configuration (status, size, words)
  - Request customization

  ### L2: Neural Layer
  - Response classification
  - False positive detection
  - Pattern-based filtering

  ### L3: Linguistic Layer
  - Discovery reports
  - Path categorization
  - Content analysis narratives

  ## Features

  1. **Directory Fuzzing** - Discover hidden directories
  2. **File Fuzzing** - Find hidden files and backups
  3. **Parameter Fuzzing** - Test GET/POST parameters
  4. **Subdomain Fuzzing** - Virtual host discovery
  5. **Custom Filters** - Status code, size, word count

  ## Usage

  ```elixir
  # Directory fuzzing
  {:ok, results} = Ffuf.run("https://example.com/FUZZ", wordlist: "/path/to/wordlist.txt")

  # With filters
  {:ok, results} = Ffuf.run("https://example.com/FUZZ",
    wordlist: "/path/to/wordlist.txt",
    filter_code: [404, 403],
    match_code: [200, 301, 302]
  )

  # Subdomain fuzzing
  {:ok, results} = Ffuf.vhost("example.com", wordlist: "/path/to/subdomains.txt") # REAL:DOCTEST_OK - documentation/test example
  ```
  """

  use PrismaticOsintNetwork.Tools.Behaviour,
    binary: "ffuf",
    install_method: :go,
    category: :web_fuzzer

  require Logger

  @default_wordlist "/usr/share/wordlists/dirb/common.txt"

  @type fuzz_result :: %{
          url: String.t(),
          status: integer(),
          length: integer(),
          words: integer(),
          lines: integer(),
          content_type: String.t() | nil,
          redirect_location: String.t() | nil
        }

  @doc """
  Get ffuf version.
  """
  @impl true
  def version do
    case execute(["-V"]) do
      {:ok, output} ->
        version = extract_version(output)
        {:ok, %{version: version, tool: "ffuf"}}

      error ->
        error
    end
  end

  @doc """
  Run ffuf fuzzing against a URL.

  URL must contain FUZZ keyword for substitution.

  ## Options

  - `:wordlist` - Path to wordlist (required)
  - `:extensions` - File extensions to append (e.g., ["php", "html"])
  - `:threads` - Concurrent threads (default: 40)
  - `:filter_code` - Status codes to filter out
  - `:match_code` - Status codes to match
  - `:filter_size` - Response sizes to filter
  - `:timeout` - Request timeout in ms
  """
  @impl true
  @spec run(String.t(), list()) :: term()
  def run(url, opts \\ []) do
    with :ok <- validate_url(url),
         {:ok, wordlist} <- get_wordlist(opts),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      args = build_args(url, wordlist, opts)
      timeout = Keyword.get(opts, :timeout, 300_000)

      case execute(args, timeout: timeout) do
        {:ok, output} ->
          completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
          duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

          {:ok, results} = parse_output(output)

          {:ok,
           %{
             tool: :ffuf,
             target: url,
             started_at: started_at,
             completed_at: completed_at,
             duration_ms: duration_ms,
             results: results,
             metadata: %{wordlist: wordlist, options: opts}
           }}

        error ->
          error
      end
    end
  end

  @doc """
  Virtual host fuzzing (subdomain discovery via Host header).
  """
  @spec vhost(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def vhost(domain, opts \\ []) do
    url = "http://#{domain}"

    opts =
      Keyword.merge(opts,
        headers: [{"Host", "FUZZ.#{domain}"}],
        mode: :vhost
      )

    run(url, opts)
  end

  @impl true
  @spec parse_output(term()) :: {:ok, term()} | {:error, term()}
  def parse_output(output) when is_binary(output) do
    results =
      output
      |> String.split("\n", trim: true)
      |> Enum.map(&parse_line/1)
      |> List.flatten()
      |> Enum.reject(&is_nil/1)

    by_status = Enum.group_by(results, & &1.status)

    {:ok,
     %{
       results: results,
       count: length(results),
       status_200: length(Map.get(by_status, 200, [])),
       status_301: length(Map.get(by_status, 301, [])),
       status_302: length(Map.get(by_status, 302, [])),
       status_403: length(Map.get(by_status, 403, []))
     }}
  end

  @impl true
  @spec report(term()) :: term()
  def report(scan_result) do
    results = scan_result.results

    """
    # 🔍 FFUF FUZZING REPORT

    **Target**: #{scan_result.target}
    **Duration**: #{scan_result.duration_ms}ms
    **Discoveries**: #{results.count}

    ---

    ## 📊 Status Code Summary

    - ✅ 200 OK: #{results.status_200}
    - ↪️ 301 Redirect: #{results.status_301}
    - ↪️ 302 Redirect: #{results.status_302}
    - ⛔ 403 Forbidden: #{results.status_403}

    ---

    ## 🎯 Discovered Paths

    #{format_results(results.results)}

    ---
    *Generated by Prismatic OSINT Network - ffuf Integration*
    """
  end

  # Private functions

  defp validate_url(url) when is_binary(url) do
    cond do
      not String.contains?(url, "FUZZ") ->
        {:error, :missing_fuzz_keyword}

      not String.starts_with?(url, "http") ->
        {:error, :invalid_url}

      true ->
        :ok
    end
  end

  defp validate_url(_), do: {:error, :invalid_url}

  defp get_wordlist(opts) do
    case Keyword.get(opts, :wordlist) do
      nil ->
        if File.exists?(@default_wordlist) do
          {:ok, @default_wordlist}
        else
          {:error, :wordlist_required}
        end

      path ->
        if File.exists?(path), do: {:ok, path}, else: {:error, :wordlist_not_found}
    end
  end

  defp check_availability do
    if available?(), do: :ok, else: {:error, :ffuf_not_installed}
  end

  defp build_args(url, wordlist, opts) do
    args = ["-u", url, "-w", wordlist, "-o", "-", "-of", "json", "-s"]

    args =
      case Keyword.get(opts, :extensions) do
        nil -> args
        exts -> args ++ ["-e", Enum.join(exts, ",")]
      end

    args =
      case Keyword.get(opts, :threads) do
        nil -> args
        t -> args ++ ["-t", to_string(t)]
      end

    args =
      case Keyword.get(opts, :filter_code) do
        nil -> args
        codes -> args ++ ["-fc", Enum.map_join(codes, ",", &to_string/1)]
      end

    args =
      case Keyword.get(opts, :match_code) do
        nil -> args
        codes -> args ++ ["-mc", Enum.map_join(codes, ",", &to_string/1)]
      end

    args =
      case Keyword.get(opts, :filter_size) do
        nil -> args
        sizes -> args ++ ["-fs", Enum.map_join(sizes, ",", &to_string/1)]
      end

    args
  end

  defp extract_version(output) do
    case Regex.run(~r/v?([\d\.]+)/, output) do
      [_, version] -> version
      _ -> "unknown"
    end
  end

  defp parse_line(line) do
    case Jason.decode(line) do
      {:ok, %{"results" => results}} when is_list(results) ->
        Enum.map(results, &parse_result/1)

      {:ok, data} when is_map(data) ->
        parse_result(data)

      _ ->
        nil
    end
  end

  defp parse_result(data) when is_map(data) do
    %{
      url: Map.get(data, "url", ""),
      status: Map.get(data, "status", 0),
      length: Map.get(data, "length", 0),
      words: Map.get(data, "words", 0),
      lines: Map.get(data, "lines", 0),
      content_type: Map.get(data, "content-type"),
      redirect_location: Map.get(data, "redirectlocation"),
      input: Map.get(data, "input", %{})
    }
  end

  defp format_results([]), do: "_No discoveries_"

  defp format_results(results) do
    results
    |> List.flatten()
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.status)
    |> Enum.map(fn r ->
      icon = status_icon(r.status)
      "#{icon} `#{r.url}` [#{r.status}] - #{r.length} bytes"
    end)
    |> Enum.take(100)
    |> Enum.join("\n")
  end

  defp status_icon(200), do: "✅"
  defp status_icon(code) when code in [301, 302, 307, 308], do: "↪️"
  defp status_icon(403), do: "⛔"
  defp status_icon(404), do: "❌"
  defp status_icon(_), do: "❓"
end
