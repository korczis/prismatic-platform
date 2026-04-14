# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintNetwork.Tools.Whatweb do
  @moduledoc """
  WhatWeb integration with 3NL architecture.

  WhatWeb identifies websites and recognizes web technologies including content
  management systems (CMS), blogging platforms, statistic packages, JavaScript
  libraries, web servers, and embedded devices.

  ## 3NL Architecture

  ### L1: Logic Layer
  - Aggression level configuration
  - Plugin selection
  - Output parsing

  ### L2: Neural Layer
  - Technology fingerprinting
  - Confidence scoring
  - Version detection

  ### L3: Linguistic Layer
  - Technology reports
  - Security implications
  - Stack analysis narratives

  ## Features

  1. **Technology Detection** - 1800+ plugins
  2. **Aggression Levels** - Stealthy to aggressive
  3. **Version Detection** - Identify specific versions
  4. **Plugin Categories** - CMS, frameworks, servers, etc.
  5. **JSON Output** - Structured results

  ## Usage

  ```elixir
  # Basic fingerprinting
  {:ok, results} = Whatweb.run("https://example.com")

  # With aggression level
  {:ok, results} = Whatweb.run("https://example.com", aggression: 3)

  # Multiple targets
  {:ok, results} = Whatweb.scan(["https://example.com", "https://test.com"])
  ```
  """

  use PrismaticOsintNetwork.Tools.Behaviour,
    binary: "whatweb",
    install_method: :brew,
    category: :fingerprint

  require Logger

  # Reserved for future aggression level documentation
  # @aggression_levels %{
  #   1 => "Stealthy",
  #   2 => "Aggressive",
  #   3 => "Heavy",
  #   4 => "Insane"
  # }

  @type technology :: %{
          name: String.t(),
          version: String.t() | nil,
          confidence: integer(),
          category: String.t() | nil
        }

  @type fingerprint_result :: %{
          url: String.t(),
          status: integer() | nil,
          title: String.t() | nil,
          technologies: [technology()],
          ip: String.t() | nil,
          country: String.t() | nil
        }

  @doc """
  Get whatweb version.
  """
  @impl true
  def version do
    case execute(["--version"]) do
      {:ok, output} ->
        version = extract_version(output)
        {:ok, %{version: version, tool: "whatweb"}}

      error ->
        error
    end
  end

  @doc """
  Fingerprint a target URL.

  ## Options

  - `:aggression` - Aggression level 1-4 (default: 1)
  - `:plugins` - Specific plugins to run
  - `:timeout` - Timeout in ms
  - `:user_agent` - Custom user agent
  """
  @impl true
  @spec run(String.t(), list()) :: term()
  def run(url, opts \\ []) do
    with :ok <- validate_url(url),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      args = build_args(url, opts)
      timeout = Keyword.get(opts, :timeout, 120_000)

      case execute(args, timeout: timeout) do
        {:ok, output} ->
          completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
          duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

          {:ok, results} = parse_output(output)

          {:ok,
           %{
             tool: :whatweb,
             target: url,
             started_at: started_at,
             completed_at: completed_at,
             duration_ms: duration_ms,
             results: results,
             metadata: %{options: opts}
           }}

        error ->
          error
      end
    end
  end

  def scan(urls, opts \\ []) when is_list(urls) do
    results =
      urls
      |> Task.async_stream(
        fn url ->
          case run(url, opts) do
            {:ok, result} -> {url, result}
            {:error, reason} -> {url, {:error, reason}}
          end
        end,
        max_concurrency: 5,
        timeout: Keyword.get(opts, :timeout, 120_000) * 2
      )
      |> Map.new(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, reason}
      end)

    {:ok, results}
  end

  @impl true
  @spec parse_output(term()) :: {:ok, term()} | {:error, term()}
  def parse_output(output) when is_binary(output) do
    # Try JSON parsing first
    case Jason.decode(output) do
      {:ok, data} when is_list(data) ->
        results = Enum.map(data, &parse_json_result/1)
        {:ok, %{fingerprints: results, count: length(results)}}

      {:ok, data} when is_map(data) ->
        {:ok, %{fingerprints: [parse_json_result(data)], count: 1}}

      _ ->
        # Fall back to text parsing
        results = parse_text_output(output)
        {:ok, %{fingerprints: results, count: length(results)}}
    end
  end

  @impl true
  @spec report(term()) :: term()
  def report(scan_result) do
    results = scan_result.results

    """
    # 🔍 WHATWEB FINGERPRINT REPORT

    **Target**: #{scan_result.target}
    **Duration**: #{scan_result.duration_ms}ms

    ---

    ## 🖥️ Technology Stack

    #{format_fingerprints(results.fingerprints)}

    ---

    ## 📊 Summary

    #{format_summary(results.fingerprints)}

    ---
    *Generated by Prismatic OSINT Network - WhatWeb Integration*
    """
  end

  # Private functions

  defp validate_url(url) when is_binary(url) do
    if String.starts_with?(url, "http"), do: :ok, else: {:error, :invalid_url}
  end

  defp validate_url(_), do: {:error, :invalid_url}

  defp check_availability do
    if available?(), do: :ok, else: {:error, :whatweb_not_installed}
  end

  defp build_args(url, opts) do
    aggression = Keyword.get(opts, :aggression, 1)

    args = [url, "-a", to_string(aggression), "--log-json=-", "-q"]

    args =
      case Keyword.get(opts, :plugins) do
        nil -> args
        plugins when is_list(plugins) -> args ++ ["-p", Enum.join(plugins, ",")]
        plugin -> args ++ ["-p", plugin]
      end

    args =
      case Keyword.get(opts, :user_agent) do
        nil -> args
        ua -> args ++ ["-U", ua]
      end

    args
  end

  defp extract_version(output) do
    case Regex.run(~r/WhatWeb\s+version\s+([\d\.]+)/i, output) do
      [_, version] ->
        version

      _ ->
        case Regex.run(~r/v?([\d\.]+)/, output) do
          [_, version] -> version
          _ -> "unknown"
        end
    end
  end

  defp parse_json_result(data) when is_map(data) do
    plugins = Map.get(data, "plugins") || %{}

    technologies =
      plugins
      |> Enum.map(fn {name, info} ->
        %{
          name: name,
          version: extract_plugin_version(info),
          confidence: extract_confidence(info),
          category: categorize_technology(name)
        }
      end)
      |> Enum.reject(fn t -> t.name in ["HTTPServer", "IP", "Country", "Title"] end)

    %{
      url: Map.get(data, "target", ""),
      status: get_in(data, ["plugins", "HTTPServer", "string"]) |> extract_status(),
      title: get_in(data, ["plugins", "Title", "string"]) |> List.wrap() |> List.first(),
      technologies: technologies,
      ip: get_in(data, ["plugins", "IP", "string"]) |> List.wrap() |> List.first(),
      country: get_in(data, ["plugins", "Country", "string"]) |> List.wrap() |> List.first()
    }
  end

  defp parse_text_output(output) do
    output
    |> String.split("\n", trim: true)
    |> Enum.map(&parse_text_line/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_text_line(line) do
    # Format: http://example.com [200] [Apache/2.4.41]
    case Regex.run(~r/^(https?:\/\/[^\s\[]+)\s*\[(\d+)\](.*)/, line) do
      [_, url, status, rest] ->
        technologies = parse_technologies(rest)

        %{
          url: url,
          status: String.to_integer(status),
          title: nil,
          technologies: technologies,
          ip: nil,
          country: nil
        }

      _ ->
        nil
    end
  end

  defp parse_technologies(str) do
    Regex.scan(~r/\[([^\]]+)\]/, str)
    |> Enum.map(fn [_, tech] ->
      {name, version} = extract_name_version(tech)

      %{
        name: name,
        version: version,
        confidence: 100,
        category: categorize_technology(name)
      }
    end)
  end

  defp extract_name_version(str) do
    case String.split(str, "/", parts: 2) do
      [name, version] -> {name, version}
      [name] -> {name, nil}
    end
  end

  defp extract_plugin_version(info) when is_map(info) do
    case Map.get(info, "version") do
      versions when is_list(versions) -> List.first(versions)
      version -> version
    end
  end

  defp extract_plugin_version(_), do: nil

  defp extract_confidence(info) when is_map(info) do
    Map.get(info, "confidence", 100)
  end

  defp extract_confidence(_), do: 100

  defp extract_status(nil), do: nil
  defp extract_status(str) when is_list(str), do: extract_status(List.first(str))

  defp extract_status(str) when is_binary(str) do
    case Regex.run(~r/(\d{3})/, str) do
      [_, status] -> String.to_integer(status)
      _ -> nil
    end
  end

  defp categorize_technology(name) do
    name_lower = String.downcase(name)

    cond do
      String.contains?(name_lower, ["apache", "nginx", "iis", "lighttpd"]) -> "Web Server"
      String.contains?(name_lower, ["php", "asp", "ruby", "python", "node"]) -> "Language"
      String.contains?(name_lower, ["wordpress", "drupal", "joomla", "magento"]) -> "CMS"
      String.contains?(name_lower, ["jquery", "react", "angular", "vue", "bootstrap"]) -> "JavaScript"
      String.contains?(name_lower, ["cloudflare", "akamai", "fastly"]) -> "CDN"
      String.contains?(name_lower, ["mysql", "postgres", "mongodb"]) -> "Database"
      true -> "Other"
    end
  end

  defp format_fingerprints([]), do: "_No technologies detected_"

  defp format_fingerprints(fingerprints) do
    fingerprints
    |> Enum.map_join("\n", fn fp ->
      status = if fp.status, do: " [#{fp.status}]", else: ""
      title = if fp.title, do: "\n  Title: #{fp.title}", else: ""

      tech_list =
        fp.technologies
        |> Enum.map_join("\n", fn t ->
          version = if t.version, do: " v#{t.version}", else: ""
          "  - #{t.name}#{version} (#{t.category})"
        end)

      """
      ### `#{fp.url}`#{status}#{title}

      #{if tech_list == "", do: "_No technologies detected_", else: tech_list}
      """
    end)
  end

  defp format_summary(fingerprints) do
    all_tech =
      fingerprints
      |> Enum.flat_map(& &1.technologies)
      |> Enum.group_by(& &1.category)

    all_tech
    |> Enum.map_join("\n", fn {category, techs} ->
      names = techs |> Enum.map(& &1.name) |> Enum.uniq() |> Enum.join(", ")
      "- **#{category}**: #{names}"
    end)
  end
end
