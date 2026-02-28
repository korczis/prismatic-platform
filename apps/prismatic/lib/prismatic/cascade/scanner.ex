defmodule Prismatic.CASCADE.Scanner do
  @moduledoc """
  CASCADE Scanner v2.0 - Intelligent violation detection

  Scans Elixir source files for quality violations using the
  CASCADE Pattern Database. Supports parallel scanning and
  incremental analysis for performance.

  ## Features

  - Parallel file scanning with configurable concurrency
  - Pattern-based detection using regex and AST analysis
  - Confidence scoring for each match
  - Fix suggestions where available
  - Domain filtering for targeted analysis

  ## Usage

      # Scan all files for all domains
      {:ok, results} = Scanner.scan_all()

      # Scan specific domain
      {:ok, results} = Scanner.scan_all(domains: [:dialyzer])

      # Scan specific files
      {:ok, results} = Scanner.scan_all(files: ["lib/my_module.ex"])

      # Get summary
      Scanner.summary(results)
  """

  alias Prismatic.CASCADE.PatternDB

  require Logger

  @type scan_result :: %{
          file: String.t(),
          line: pos_integer(),
          column: pos_integer(),
          pattern: PatternDB.pattern(),
          match: String.t(),
          confidence: float(),
          suggested_fix: String.t() | nil
        }

  @type scan_options :: [
          domains: [atom()],
          files: [String.t()],
          parallel: pos_integer(),
          exclude: [String.t()],
          min_confidence: float()
        ]

  @type summary :: %{
          total_files: non_neg_integer(),
          total_violations: non_neg_integer(),
          by_domain: %{atom() => non_neg_integer()},
          by_severity: %{atom() => non_neg_integer()},
          fixable: non_neg_integer()
        }

  @default_excludes [
    "_build",
    "deps",
    "node_modules",
    ".git",
    "test",
    "priv/static"
  ]

  # Public API

  @doc """
  Scan all Elixir files for CASCADE patterns.

  ## Options

  - `:domains` - List of domains to scan (default: all)
  - `:files` - Specific files to scan (default: all .ex files)
  - `:parallel` - Number of parallel scanners (default: schedulers)
  - `:exclude` - Patterns to exclude (default: _build, deps, etc.)
  - `:min_confidence` - Minimum confidence threshold (default: 0.0)

  ## Examples

      iex> {:ok, results} = Scanner.scan_all()
      iex> length(results)
      42

      iex> {:ok, results} = Scanner.scan_all(domains: [:memory_safety])
      iex> Enum.all?(results, & &1.pattern.domain == :memory_safety)
      true
  """
  @spec scan_all(scan_options()) :: {:ok, [scan_result()]} | {:error, term()}
  def scan_all(opts \\ []) do
    domains = Keyword.get(opts, :domains, PatternDB.domains())
    files = Keyword.get(opts, :files, get_elixir_files(opts))
    parallel = Keyword.get(opts, :parallel, System.schedulers_online())
    min_confidence = Keyword.get(opts, :min_confidence, 0.0)

    patterns =
      domains
      |> Enum.flat_map(&PatternDB.get_patterns/1)
      |> Enum.filter(&(&1.regex != nil))

    Logger.info("[CASCADE] Scanning #{length(files)} files with #{length(patterns)} patterns")

    results =
      files
      |> Task.async_stream(
        fn file -> scan_file(file, patterns) end,
        max_concurrency: parallel,
        timeout: 30_000
      )
      |> Enum.flat_map(fn
        {:ok, file_results} ->
          file_results

        {:exit, reason} ->
          Logger.warning("[CASCADE] Scan task failed: #{inspect(reason)}")
          []
      end)
      |> Enum.filter(&(&1.confidence >= min_confidence))
      |> Enum.sort_by(&{&1.pattern.severity, -&1.confidence})

    Logger.info("[CASCADE] Found #{length(results)} violations")

    {:ok, results}
  end

  @doc """
  Scan a single file for CASCADE patterns.
  """
  @spec scan_file(String.t(), [PatternDB.pattern()]) :: [scan_result()]
  def scan_file(file_path, patterns) do
    case File.read(file_path) do
      {:ok, content} ->
        patterns
        |> Enum.flat_map(&scan_content(content, file_path, &1))

      {:error, reason} ->
        Logger.warning("[CASCADE] Failed to read #{file_path}: #{reason}")
        []
    end
  end

  @doc """
  Generate summary from scan results.

  ## Example

      iex> {:ok, results} = Scanner.scan_all()
      iex> summary = Scanner.summary(results)
      iex> summary.total_violations
      42
  """
  @spec summary([scan_result()]) :: summary()
  def summary(results) do
    %{
      total_files: results |> Enum.map(& &1.file) |> Enum.uniq() |> length(),
      total_violations: length(results),
      by_domain:
        results
        |> Enum.group_by(& &1.pattern.domain)
        |> Enum.map(fn {domain, items} -> {domain, length(items)} end)
        |> Map.new(),
      by_severity:
        results
        |> Enum.group_by(& &1.pattern.severity)
        |> Enum.map(fn {severity, items} -> {severity, length(items)} end)
        |> Map.new(),
      fixable: Enum.count(results, &(&1.suggested_fix != nil))
    }
  end

  @doc """
  Format results as human-readable report.
  """
  @spec format_report([scan_result()]) :: String.t()
  def format_report(results) do
    summary = summary(results)

    header = """
    ╔══════════════════════════════════════════════════════════════╗
    ║              CASCADE SCAN REPORT v2.0                        ║
    ╠══════════════════════════════════════════════════════════════╣
    ║ Files Scanned: #{String.pad_leading(to_string(summary.total_files), 6)}                                     ║
    ║ Violations:    #{String.pad_leading(to_string(summary.total_violations), 6)}                                     ║
    ║ Fixable:       #{String.pad_leading(to_string(summary.fixable), 6)}                                     ║
    ╚══════════════════════════════════════════════════════════════╝
    """

    by_domain =
      summary.by_domain
      |> Enum.sort_by(fn {_, count} -> -count end)
      |> Enum.map(fn {domain, count} ->
        "  #{String.pad_trailing(to_string(domain), 20)} #{count}"
      end)
      |> Enum.join("\n")

    by_severity =
      summary.by_severity
      |> Enum.sort_by(fn {severity, _} ->
        case severity do
          :critical -> 0
          :high -> 1
          :medium -> 2
          :low -> 3
        end
      end)
      |> Enum.map(fn {severity, count} ->
        "  #{String.pad_trailing(to_string(severity), 10)} #{count}"
      end)
      |> Enum.join("\n")

    violations =
      results
      |> Enum.take(20)
      |> Enum.map(&format_violation/1)
      |> Enum.join("\n")

    """
    #{header}

    BY DOMAIN:
    #{by_domain}

    BY SEVERITY:
    #{by_severity}

    TOP VIOLATIONS:
    #{violations}
    #{if length(results) > 20, do: "\n  ... and #{length(results) - 20} more", else: ""}
    """
  end

  # Private functions

  defp get_elixir_files(opts) do
    excludes = Keyword.get(opts, :exclude, @default_excludes)

    "apps/**/lib/**/*.ex"
    |> Path.wildcard()
    |> Enum.reject(fn path ->
      Enum.any?(excludes, &String.contains?(path, &1))
    end)
  end

  defp scan_content(content, file_path, pattern) do
    case Regex.scan(pattern.regex, content, return: :index) do
      [] ->
        []

      matches ->
        matches
        |> Enum.map(fn [{start, length} | _] ->
          {line, column} = index_to_line_col(content, start)
          match_text = String.slice(content, start, length)

          %{
            file: file_path,
            line: line,
            column: column,
            pattern: pattern,
            match: match_text,
            confidence: pattern.confidence,
            suggested_fix: generate_fix(pattern, match_text)
          }
        end)
    end
  end

  defp index_to_line_col(content, index) do
    lines = String.slice(content, 0, index) |> String.split("\n")
    line = length(lines)
    column = (List.last(lines) || "") |> String.length() |> Kernel.+(1)
    {line, column}
  end

  defp generate_fix(%{fix_template: nil}, _match), do: nil

  defp generate_fix(%{fix_template: template}, match) do
    String.replace(template, "{match}", match)
  end

  defp format_violation(result) do
    severity_emoji =
      case result.pattern.severity do
        :critical -> "🔴"
        :high -> "🟠"
        :medium -> "🟡"
        :low -> "🟢"
      end

    fix_indicator = if result.suggested_fix, do: " [FIXABLE]", else: ""

    """
      #{severity_emoji} #{result.file}:#{result.line}:#{result.column}
         Pattern: #{result.pattern.id} (#{result.pattern.name})
         Match: #{String.slice(result.match, 0, 50)}
         Confidence: #{Float.round(result.confidence * 100, 1)}%#{fix_indicator}
    """
  end
end
