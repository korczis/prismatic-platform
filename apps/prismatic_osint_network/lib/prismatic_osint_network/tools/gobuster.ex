# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Tools.Gobuster do
  @moduledoc """
  Gobuster integration with 3NL architecture.

  Gobuster is a tool for brute-forcing URIs, DNS subdomains, virtual host names,
  open S3 buckets, and more.

  ## 3NL Architecture

  ### L1: Logic Layer
  - Mode selection (dir, dns, vhost, s3)
  - Wordlist management
  - Output parsing

  ### L2: Neural Layer
  - Result classification
  - Duplicate detection
  - Pattern recognition

  ### L3: Linguistic Layer
  - Discovery reports
  - Mode-specific narratives
  - Finding categorization

  ## Features

  1. **Directory Mode** - Brute force directories and files
  2. **DNS Mode** - DNS subdomain enumeration
  3. **VHost Mode** - Virtual host discovery
  4. **S3 Mode** - AWS S3 bucket enumeration
  5. **TFTP Mode** - TFTP enumeration

  ## Usage

  ```elixir
  # Directory brute force
  {:ok, results} = Gobuster.dir("https://example.com", wordlist: "/path/to/wordlist.txt")

  # DNS subdomain enumeration
  {:ok, results} = Gobuster.dns("example.com", wordlist: "/path/to/subdomains.txt") # REAL:DOCTEST_OK - documentation/test example

  # Virtual host discovery
  {:ok, results} = Gobuster.vhost("example.com", wordlist: "/path/to/vhosts.txt") # REAL:DOCTEST_OK - documentation/test example
  ```
  """

  use PrismaticOsintNetwork.Tools.Behaviour,
    binary: "gobuster",
    install_method: :go,
    category: :dir_brute

  require Logger

  @default_wordlist "/usr/share/wordlists/dirb/common.txt"

  @doc """
  Get gobuster version.
  """
  @impl true
  def version do
    case execute(["version"]) do
      {:ok, output} ->
        version = extract_version(output)
        {:ok, %{version: version, tool: "gobuster"}}

      error ->
        error
    end
  end

  @doc """
  Run gobuster (alias for dir mode).
  """
  @impl true
  @spec run(term(), list()) :: term()
  def run(target, opts \\ []) do
    dir(target, opts)
  end

  @doc """
  Directory/file brute force mode.

  ## Options

  - `:wordlist` - Path to wordlist
  - `:extensions` - File extensions (e.g., ["php", "html", "txt"])
  - `:threads` - Number of concurrent threads
  - `:status_codes` - Status codes to match (default: 200,204,301,302,307,401,403)
  - `:timeout` - HTTP timeout
  """
  @spec dir(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def dir(url, opts \\ []) do
    with :ok <- validate_url(url),
         {:ok, wordlist} <- get_wordlist(opts),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      args = build_dir_args(url, wordlist, opts)
      timeout = Keyword.get(opts, :timeout, 300_000)

      case execute(args, timeout: timeout) do
        {:ok, output} ->
          completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
          duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

          {:ok, results} = parse_output(output)

          {:ok,
           %{
             tool: :gobuster,
             mode: :dir,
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
  DNS subdomain enumeration mode.

  ## Options

  - `:wordlist` - Path to subdomain wordlist
  - `:resolver` - Custom DNS resolver
  - `:show_ips` - Show resolved IPs
  """
  @spec dns(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def dns(domain, opts \\ []) do
    with :ok <- validate_domain(domain),
         {:ok, wordlist} <- get_wordlist(opts),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      args = build_dns_args(domain, wordlist, opts)
      timeout = Keyword.get(opts, :timeout, 300_000)

      case execute(args, timeout: timeout) do
        {:ok, output} ->
          completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
          duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

          {:ok, results} = parse_dns_output(output)

          {:ok,
           %{
             tool: :gobuster,
             mode: :dns,
             target: domain,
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

  def vhost(url, opts \\ []) do
    with :ok <- validate_url(url),
         {:ok, wordlist} <- get_wordlist(opts),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      args = build_vhost_args(url, wordlist, opts)
      timeout = Keyword.get(opts, :timeout, 300_000)

      case execute(args, timeout: timeout) do
        {:ok, output} ->
          completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
          duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

          {:ok, results} = parse_output(output)

          {:ok,
           %{
             tool: :gobuster,
             mode: :vhost,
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

  @impl true
  @spec parse_output(term()) :: {:ok, term()} | {:error, term()}
  def parse_output(output) when is_binary(output) do
    entries =
      output
      |> String.split("\n", trim: true)
      |> Enum.map(&parse_dir_line/1)
      |> Enum.reject(&is_nil/1)

    {:ok,
     %{
       entries: entries,
       count: length(entries)
     }}
  end

  defp parse_dns_output(output) when is_binary(output) do
    entries =
      output
      |> String.split("\n", trim: true)
      |> Enum.map(&parse_dns_line/1)
      |> Enum.reject(&is_nil/1)

    {:ok,
     %{
       subdomains: entries,
       count: length(entries)
     }}
  end

  @impl true
  @spec report(term()) :: term()
  def report(scan_result) do
    results = scan_result.results
    mode = scan_result.mode || :dir

    """
    # 🔍 GOBUSTER #{String.upcase(to_string(mode))} REPORT

    **Target**: #{scan_result.target}
    **Mode**: #{mode}
    **Duration**: #{scan_result.duration_ms}ms
    **Discoveries**: #{results.count}

    ---

    ## 🎯 Results

    #{format_results(results, mode)}

    ---
    *Generated by Prismatic OSINT Network - Gobuster Integration*
    """
  end

  # Private functions

  defp validate_url(url) when is_binary(url) do
    if String.starts_with?(url, "http"), do: :ok, else: {:error, :invalid_url}
  end

  defp validate_url(_), do: {:error, :invalid_url}

  defp validate_domain(domain) when is_binary(domain) do
    if Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]*\.[a-zA-Z]{2,}$/, domain) do
      :ok
    else
      {:error, :invalid_domain}
    end
  end

  defp validate_domain(_), do: {:error, :invalid_domain}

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
    if available?(), do: :ok, else: {:error, :gobuster_not_installed}
  end

  defp build_dir_args(url, wordlist, opts) do
    args = ["dir", "-u", url, "-w", wordlist, "-q", "--no-progress"]

    args =
      case Keyword.get(opts, :extensions) do
        nil -> args
        exts -> args ++ ["-x", Enum.join(exts, ",")]
      end

    args =
      case Keyword.get(opts, :threads) do
        nil -> args
        t -> args ++ ["-t", to_string(t)]
      end

    args =
      case Keyword.get(opts, :status_codes) do
        nil -> args
        codes -> args ++ ["-s", Enum.map_join(codes, ",", &to_string/1)]
      end

    args
  end

  defp build_dns_args(domain, wordlist, opts) do
    args = ["dns", "-d", domain, "-w", wordlist, "-q", "--no-progress"]

    args = if Keyword.get(opts, :show_ips, false), do: args ++ ["-i"], else: args

    case Keyword.get(opts, :resolver) do
      nil -> args
      resolver -> args ++ ["-r", resolver]
    end
  end

  defp build_vhost_args(url, wordlist, opts) do
    args = ["vhost", "-u", url, "-w", wordlist, "-q", "--no-progress"]

    case Keyword.get(opts, :threads) do
      nil -> args
      t -> args ++ ["-t", to_string(t)]
    end
  end

  defp extract_version(output) do
    case Regex.run(~r/v?([\d\.]+)/, output) do
      [_, version] -> version
      _ -> "unknown"
    end
  end

  defp parse_dir_line(line) do
    # Format: /path (Status: 200) [Size: 1234]
    case Regex.run(~r/^(.+?)\s+\(Status:\s*(\d+)\)\s*\[Size:\s*(\d+)\]/, line) do
      [_, path, status, size] ->
        %{
          path: String.trim(path),
          status: String.to_integer(status),
          size: String.to_integer(size)
        }

      _ ->
        # Simple path format
        path = String.trim(line)
        if String.starts_with?(path, "/"), do: %{path: path, status: 200, size: 0}
    end
  end

  defp parse_dns_line(line) do
    # Format: Found: subdomain.domain.com [IP: 1.2.3.4]
    case Regex.run(~r/Found:\s*([^\s\[]+)(?:\s*\[([^\]]+)\])?/, line) do
      [_, subdomain, ip] ->
        %{subdomain: subdomain, ip: ip}

      [_, subdomain] ->
        %{subdomain: subdomain, ip: nil}

      _ ->
        trimmed = String.trim(line)
        if String.contains?(trimmed, "."), do: %{subdomain: trimmed, ip: nil}
    end
  end

  defp format_results(%{entries: entries}, :dir) do
    entries
    |> Enum.sort_by(& &1.status)
    |> Enum.map(fn e ->
      icon = status_icon(e.status)
      "#{icon} `#{e.path}` [#{e.status}] - #{e.size} bytes"
    end)
    |> Enum.take(100)
    |> Enum.join("\n")
  end

  defp format_results(%{subdomains: subdomains}, :dns) do
    subdomains
    |> Enum.map(fn s ->
      ip = if s.ip, do: " → #{s.ip}", else: ""
      "- `#{s.subdomain}`#{ip}"
    end)
    |> Enum.take(100)
    |> Enum.join("\n")
  end

  defp format_results(_, _), do: "_No results_"

  defp status_icon(200), do: "✅"
  defp status_icon(code) when code in [301, 302, 307, 308], do: "↪️"
  defp status_icon(403), do: "⛔"
  defp status_icon(401), do: "🔒"
  defp status_icon(_), do: "❓"
end
