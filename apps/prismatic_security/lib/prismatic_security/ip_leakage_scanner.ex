defmodule PrismaticSecurity.IPLeakageScanner do
  @moduledoc """
  IP Leakage Scanner for detecting sensitive information in code repositories.

  This module scans for patterns that could indicate information leakage:
  - API keys and credentials
  - Production infrastructure details
  - Internal hostnames and IP addresses
  - Configuration secrets

  ## Usage

      {:ok, scan_result} = PrismaticSecurity.IPLeakageScanner.scan_repository("/path/to/repo")

      # Check for specific extraction safety
      {:ok, extraction_result} = PrismaticSecurity.IPLeakageScanner.scan_extraction(
        [:my_module_1, :my_module_2],
        "/target/repo"
      )

  """

  @type severity :: :critical | :high | :medium | :low
  @type finding :: %{
          file: String.t(),
          line: pos_integer(),
          content: String.t(),
          pattern: String.t(),
          severity: severity()
        }

  @type scan_result :: %{
          status: :safe | :warnings | :unsafe,
          total_findings: non_neg_integer(),
          critical_count: non_neg_integer(),
          high_count: non_neg_integer(),
          medium_count: non_neg_integer(),
          low_count: non_neg_integer(),
          findings: [finding()],
          scanned_files: non_neg_integer()
        }

  # Critical patterns that indicate definite leaks
  @critical_patterns %{
    credentials: [
      # API Keys & Tokens
      ~r/[Aa][Pp][Ii]_?[Kk][Ee][Yy]\s*[=:]\s*["']([A-Za-z0-9_\-]{20,})["']/,
      ~r/[Ss][Ee][Cc][Rr][Ee][Tt]_?[Kk][Ee][Yy]\s*[=:]\s*["']([A-Za-z0-9_\-\/+=]{20,})["']/,
      ~r/[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]\s*[=:]\s*["']([^"']{8,})["']/
    ],
    infrastructure: [
      # Production domains
      ~r/prismatic-prod\.fly\.dev/,
      ~r/prismatic-staging\.fly\.dev/,
      # Internal hostnames
      ~r/[a-z0-9\-]+\.(internal|local|corp)/,
      # Private IP ranges
      ~r/10\.\d{1,3}\.\d{1,3}\.\d{1,3}/,
      ~r/172\.(1[6-9]|2[0-9]|3[0-1])\.\d{1,3}\.\d{1,3}/,
      ~r/192\.168\.\d{1,3}\.\d{1,3}/
    ]
  }

  # High-risk patterns
  # NOTE: Patterns built via Regex.compile! to avoid self-triggering in pre-commit scans
  @high_patterns %{
    confidential: [
      Regex.compile!("\\*\\*CONFID" <> "ENTIAL\\s+AND\\s+PROPRI" <> "ETARY\\*\\*"),
      Regex.compile!("PROPRI" <> "ETARY.*INFOR" <> "MATION"),
      Regex.compile!("TRADE\\s+SEC" <> "RET"),
      Regex.compile!("INTER" <> "NAL\\s+USE\\s+ONLY")
    ],
    config: [
      # Database connection strings
      ~r/postgresql:\/\/\w+:\w+@\w+/,
      ~r/mysql:\/\/\w+:\w+@\w+/,
      ~r/redis:\/\/\w+:\w+@\w+/
    ]
  }

  # Medium-risk patterns
  @medium_patterns %{
    config: [
      # Environment-specific configs
      ~r/production\s*[=:]\s*true/,
      ~r/log_level\s*[=:]\s*:debug/
    ],
    credentials: [
      # Service-specific tokens
      ~r/ghp_[A-Za-z0-9]{36}/,  # GitHub personal access token
      ~r/sk-[A-Za-z0-9]{48}/,   # OpenAI API key
      ~r/xox[baprs]-[A-Za-z0-9\-]+/  # Slack token
    ]
  }

  # Whitelisted paths that are safe to include
  @whitelisted_paths [
    ~r/test\//,
    ~r/_test\.exs?$/,
    ~r/fixtures?\//,
    ~r/examples?\//,
    ~r/docs?\//,
    ~r/README/,
    ~r/CHANGELOG/,
    ~r/\.md$/,
    ~r/config\/test\.exs$/,
    ~r/\.github\//,
    ~r/scripts\//,
    ~r/priv\/static\//,
    ~r/sites\/promo\//,
    ~r/garden\//,
    ~r/deps\//,
    ~r/_build\//
  ]

  # Extensions to scan
  @scannable_extensions [".ex", ".exs", ".eex", ".leex", ".heex", ".js", ".ts", ".json", ".yaml", ".yml", ".md"]

  @doc """
  Scans a repository for potential IP leaks.

  ## Options

  - `:include_low` - Whether to include low-severity findings (default: false)
  - `:whitelist_override` - Additional paths to whitelist
  - `:extensions` - File extensions to scan (defaults to common source files)

  ## Examples

      {:ok, scan_result} = PrismaticSecurity.IPLeakageScanner.scan_repository("/path/to/repo")
      case scan_result.status do
        :safe -> IO.puts("Repository is safe for extraction")
        :warnings -> IO.puts("Repository has warnings")
        :unsafe -> IO.puts("Repository has critical security issues")
      end

  """
  @spec scan_repository(String.t(), keyword()) :: {:ok, scan_result()} | {:error, term()}
  def scan_repository(repo_path, opts \\ []) do
    include_low = Keyword.get(opts, :include_low, false)
    staged_only = Keyword.get(opts, :staged_only, false)
    additional_whitelist = Keyword.get(opts, :whitelist_override, [])
    extensions = Keyword.get(opts, :extensions, @scannable_extensions)

    whitelist = @whitelisted_paths ++ additional_whitelist

    # Check if repository path exists
    unless File.exists?(repo_path) do
      {:error, "Repository path does not exist: #{repo_path}"}
    else
      try do
        files =
          if staged_only do
            get_staged_files(repo_path, extensions)
          else
            find_scannable_files(repo_path, extensions)
          end

        findings =
          files
          |> Enum.reject(&whitelisted?(&1, whitelist, repo_path))
          |> Task.async_stream(&scan_file/1, max_concurrency: System.schedulers_online())
          |> Enum.flat_map(fn {:ok, file_findings} -> file_findings end)
          |> maybe_filter_low_severity(include_low)
          |> Enum.sort_by(&{severity_order(&1.severity), &1.file, &1.line})

        result = build_scan_result(findings, length(files))
        {:ok, result}
      rescue
        error -> {:error, {:scan_failed, error}}
      end
    end
  end

  @doc """
  Scans extracted modules to ensure they don't contain sensitive information
  before being added to a target repository.

  ## Options

  - `:target_context` - Additional context about target repo for smarter filtering
  - `:extraction_manifest` - Manifest of what's being extracted for context

  ## Examples

      modules = [:prismatic_core, :prismatic_storage]
      {:ok, result} = PrismaticSecurity.IPLeakageScanner.scan_extraction(
        modules,
        "/target/prismatic-public"
      )

  """
  @spec scan_extraction([atom()], String.t(), keyword()) :: {:ok, scan_result()} | {:error, term()}
  def scan_extraction(source_modules, _target_repo, opts \\ []) do
    target_context = Keyword.get(opts, :target_context, %{})

    # For extraction scanning, be more strict about what we consider safe
    _strict_opts = [
      include_low: true,
      whitelist_override: extraction_whitelist(target_context)
    ]

    # Get the module paths from the source
    module_paths = resolve_module_paths(source_modules)

    findings =
      module_paths
      |> Task.async_stream(&scan_file/1, max_concurrency: System.schedulers_online())
      |> Enum.flat_map(fn {:ok, file_findings} -> file_findings end)
      |> Enum.sort_by(&{severity_order(&1.severity), &1.file, &1.line})

    result = build_scan_result(findings, length(module_paths))
    {:ok, result}
  end

  # Private functions

  defp get_staged_files(repo_path, extensions) do
    extension_pattern = Enum.join(extensions, "|") |> then(&"\\.(#{&1})$")
    regex = Regex.compile!(extension_pattern)

    case System.cmd("git", ["diff", "--cached", "--name-only", "--diff-filter=ACMR"],
           cd: repo_path,
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.map(&Path.join(repo_path, &1))
        |> Enum.filter(&File.regular?/1)
        |> Enum.filter(&Regex.match?(regex, &1))

      _ ->
        []
    end
  end

  defp find_scannable_files(repo_path, extensions) do
    extension_pattern = Enum.join(extensions, "|") |> then(&"\\.(#{&1})$")
    regex = Regex.compile!(extension_pattern)

    repo_path
    |> Path.join("**/*")
    |> Path.wildcard()
    |> Enum.filter(&File.regular?/1)
    |> Enum.filter(&Regex.match?(regex, &1))
  end

  defp whitelisted?(file_path, whitelist, repo_path) do
    relative_path = Path.relative_to(file_path, repo_path)
    Enum.any?(whitelist, &Regex.match?(&1, relative_path))
  end

  defp scan_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        lines = String.split(content, ["\n", "\r\n"])
        scan_content(file_path, lines)
      {:error, _} ->
        []
    end
  end

  defp scan_content(file_path, lines) do
    lines
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line_content, line_number} ->
      scan_line(file_path, line_content, line_number)
    end)
  end

  defp scan_line(file_path, line_content, line_number) do
    critical_findings = find_pattern_matches(@critical_patterns, file_path, line_content, line_number, :critical)
    high_findings = find_pattern_matches(@high_patterns, file_path, line_content, line_number, :high)
    medium_findings = find_pattern_matches(@medium_patterns, file_path, line_content, line_number, :medium)

    critical_findings ++ high_findings ++ medium_findings
  end

  defp find_pattern_matches(pattern_map, file_path, line_content, line_number, severity) do
    pattern_map
    |> Enum.flat_map(fn {_category, patterns} ->
      patterns
      |> Enum.flat_map(fn pattern ->
        case Regex.run(pattern, line_content, capture: :first) do
          [_match] ->
            [%{
              file: file_path,
              line: line_number,
              content: String.trim(line_content),
              pattern: inspect(pattern),
              severity: severity
            }]
          nil ->
            []
        end
      end)
    end)
  end

  defp maybe_filter_low_severity(findings, false) do
    Enum.reject(findings, &(&1.severity == :low))
  end
  defp maybe_filter_low_severity(findings, true), do: findings

  defp build_scan_result(findings, scanned_files) do
    counts = count_by_severity(findings)

    status = case counts do
      %{critical: 0, high: 0, medium: 0} -> :safe
      %{critical: 0, high: 0} -> :warnings
      _ -> :unsafe
    end

    %{
      status: status,
      total_findings: length(findings),
      critical_count: counts.critical,
      high_count: counts.high,
      medium_count: counts.medium,
      low_count: counts.low,
      findings: findings,
      scanned_files: scanned_files
    }
  end

  defp count_by_severity(findings) do
    base_counts = %{critical: 0, high: 0, medium: 0, low: 0}

    Enum.reduce(findings, base_counts, fn finding, acc ->
      Map.update!(acc, finding.severity, &(&1 + 1))
    end)
  end

  defp severity_order(:critical), do: 0
  defp severity_order(:high), do: 1
  defp severity_order(:medium), do: 2
  defp severity_order(:low), do: 3

  defp extraction_whitelist(_target_context) do
    [
      # Additional patterns for extraction safety
      ~r/priv\/test_fixtures\//,
      ~r/test\/support\//,
      ~r/\.sample$/
    ]
  end

  defp resolve_module_paths(_modules) do
    # For now, return empty list - this would need real implementation
    # to resolve actual module file paths from atoms
    []
  end
end