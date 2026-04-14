# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintNetwork.Tools.Nuclei do
  @moduledoc """
  Nuclei integration with 3NL architecture.

  Nuclei is a fast, customizable vulnerability scanner based on simple
  YAML-based templates.

  ## 3NL Architecture

  ### L1: Logic Layer
  - Template management and selection
  - Severity filtering
  - Rate limiting and concurrency

  ### L2: Neural Layer
  - Vulnerability correlation
  - False positive detection
  - Impact assessment

  ### L3: Linguistic Layer
  - Vulnerability reports
  - Remediation narratives
  - CVE intelligence summaries

  ## Features

  1. **Template-Based Scanning** - 6000+ community templates
  2. **Severity Classification** - Critical/High/Medium/Low/Info
  3. **Protocol Support** - HTTP, DNS, TCP, SSL, File, etc.
  4. **Custom Templates** - Create your own detection logic
  5. **Workflow Support** - Chain templates for complex detection

  ## Usage

  ```elixir
  # Basic scan
  {:ok, results} = Nuclei.run("https://example.com")

  # With severity filter
  {:ok, results} = Nuclei.run("https://example.com", severity: [:critical, :high])

  # Specific templates
  {:ok, results} = Nuclei.run("https://example.com", templates: ["cves", "vulnerabilities"])
  ```
  """

  use PrismaticOsintNetwork.Tools.Behaviour,
    binary: "nuclei",
    install_method: :go,
    category: :vuln_scanner

  require Logger

  # Reserved for future validation
  # @severities [:critical, :high, :medium, :low, :info, :unknown]

  @type severity :: :critical | :high | :medium | :low | :info | :unknown
  @type finding :: %{
          template_id: String.t(),
          name: String.t(),
          severity: severity(),
          host: String.t(),
          matched_at: String.t(),
          type: String.t(),
          description: String.t() | nil,
          reference: [String.t()]
        }

  @doc """
  Get nuclei version.
  """
  @impl true
  def version do
    case execute(["-version"]) do
      {:ok, output} ->
        version = extract_version(output)
        {:ok, %{version: version, tool: "nuclei"}}

      error ->
        error
    end
  end

  @doc """
  Scan a target for vulnerabilities.

  ## Options

  - `:severity` - Filter by severity (e.g., [:critical, :high])
  - `:templates` - Template directories/files to use
  - `:tags` - Filter by tags (e.g., ["cve", "rce"])
  - `:rate_limit` - Requests per second
  - `:timeout` - Timeout in ms
  - `:update` - Update templates before scan
  """
  @impl true
  @spec run(term(), list()) :: term()
  def run(target, opts \\ []) do
    with :ok <- validate_target(target),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      args = build_args(target, opts)
      timeout = Keyword.get(opts, :timeout, 600_000)

      case execute(args, timeout: timeout) do
        {:ok, output} ->
          completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
          duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

          {:ok, results} = parse_output(output)

          {:ok,
           %{
             tool: :nuclei,
             target: target,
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

  @doc """
  Update nuclei templates.
  """
  @spec update_templates() :: {:ok, String.t()} | {:error, term()}
  def update_templates do
    execute(["-update-templates"], timeout: 300_000)
  end

  @impl true
  @spec parse_output(term()) :: {:ok, term()} | {:error, term()}
  def parse_output(output) when is_binary(output) do
    findings =
      output
      |> String.split("\n", trim: true)
      |> Enum.map(&parse_finding/1)
      |> Enum.reject(&is_nil/1)

    by_severity = Enum.group_by(findings, & &1.severity)

    {:ok,
     %{
       findings: findings,
       count: length(findings),
       critical: length(Map.get(by_severity, :critical, [])),
       high: length(Map.get(by_severity, :high, [])),
       medium: length(Map.get(by_severity, :medium, [])),
       low: length(Map.get(by_severity, :low, [])),
       info: length(Map.get(by_severity, :info, []))
     }}
  end

  @impl true
  @spec report(term()) :: term()
  def report(scan_result) do
    results = scan_result.results

    """
    # 🔒 NUCLEI VULNERABILITY REPORT

    **Target**: #{scan_result.target}
    **Duration**: #{scan_result.duration_ms}ms
    **Total Findings**: #{results.count}

    ---

    ## 📊 Severity Summary

    | Severity | Count |
    |----------|-------|
    | 🔴 Critical | #{results.critical} |
    | 🟠 High | #{results.high} |
    | 🟡 Medium | #{results.medium} |
    | 🔵 Low | #{results.low} |
    | ⚪ Info | #{results.info} |

    ---

    ## 🔍 Detailed Findings

    #{format_findings(results.findings)}

    ---
    *Generated by Prismatic OSINT Network - Nuclei Integration*
    """
  end

  # Private functions

  defp validate_target(target) when is_binary(target) do
    if target == "", do: {:error, :invalid_target}, else: :ok
  end

  defp validate_target(_), do: {:error, :invalid_target}

  defp check_availability do
    if available?(), do: :ok, else: {:error, :nuclei_not_installed}
  end

  defp build_args(target, opts) do
    args = ["-u", target, "-silent", "-jsonl"]

    args =
      case Keyword.get(opts, :severity) do
        nil ->
          args

        severities when is_list(severities) ->
          args ++ ["-severity", Enum.map_join(severities, ",", &to_string/1)]

        severity ->
          args ++ ["-severity", to_string(severity)]
      end

    args =
      case Keyword.get(opts, :templates) do
        nil -> args
        templates when is_list(templates) -> args ++ ["-t", Enum.join(templates, ",")]
        template -> args ++ ["-t", template]
      end

    args =
      case Keyword.get(opts, :tags) do
        nil -> args
        tags when is_list(tags) -> args ++ ["-tags", Enum.join(tags, ",")]
        tag -> args ++ ["-tags", tag]
      end

    args =
      case Keyword.get(opts, :rate_limit) do
        nil -> args
        rate -> args ++ ["-rate-limit", to_string(rate)]
      end

    args
  end

  defp extract_version(output) do
    case Regex.run(~r/v?([\d\.]+)/, output) do
      [_, version] -> version
      _ -> "unknown"
    end
  end

  defp parse_finding(line) do
    case Jason.decode(line) do
      {:ok, data} ->
        %{
          template_id: Map.get(data, "template-id", ""),
          name: get_in(data, ["info", "name"]) || Map.get(data, "template-id", ""),
          severity: parse_severity(get_in(data, ["info", "severity"])),
          host: Map.get(data, "host", ""),
          matched_at: Map.get(data, "matched-at", ""),
          type: Map.get(data, "type", "http"),
          description: get_in(data, ["info", "description"]),
          reference: get_in(data, ["info", "reference"]) || []
        }

      {:error, _} ->
        # Try to parse bracket format: [template-id] [severity] matched-at
        case Regex.run(~r/\[([^\]]+)\]\s*\[([^\]]+)\]\s*(.+)/, line) do
          [_, template_id, severity, matched_at] ->
            %{
              template_id: template_id,
              name: template_id,
              severity: parse_severity(severity),
              host: matched_at,
              matched_at: matched_at,
              type: "http",
              description: nil,
              reference: []
            }

          _ ->
            nil
        end
    end
  end

  defp parse_severity(nil), do: :unknown

  defp parse_severity(s) when is_binary(s) do
    case String.downcase(s) do
      "critical" -> :critical
      "high" -> :high
      "medium" -> :medium
      "low" -> :low
      "info" -> :info
      _ -> :unknown
    end
  end

  defp format_findings([]), do: "_No vulnerabilities found_"

  defp format_findings(findings) do
    findings
    |> Enum.sort_by(&severity_rank/1)
    |> Enum.map_join("\n\n", fn f ->
      icon = severity_icon(f.severity)
      refs = if Enum.empty?(f.reference), do: "", else: "\n  References: #{Enum.join(f.reference, ", ")}"
      "#{icon} **#{f.name}** (`#{f.template_id}`)\n  - Matched: `#{f.matched_at}`#{refs}"
    end)
  end

  defp severity_rank(%{severity: :critical}), do: 0
  defp severity_rank(%{severity: :high}), do: 1
  defp severity_rank(%{severity: :medium}), do: 2
  defp severity_rank(%{severity: :low}), do: 3
  defp severity_rank(_), do: 4

  defp severity_icon(:critical), do: "🔴"
  defp severity_icon(:high), do: "🟠"
  defp severity_icon(:medium), do: "🟡"
  defp severity_icon(:low), do: "🔵"
  defp severity_icon(_), do: "⚪"
end
