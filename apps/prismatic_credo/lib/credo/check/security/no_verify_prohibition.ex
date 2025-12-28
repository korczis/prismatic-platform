defmodule Credo.Check.Security.NoVerifyProhibition do
  @moduledoc """
  AIAD SIX SIGMA PSYCHO MODE - --no-verify Prohibition Check

  Detects any usage of --no-verify flag or related bypass patterns in source code.

  ## Detected Patterns

  - `--no-verify` flag in strings
  - `-n` flag in git commit context
  - GIT_SKIP_HOOKS environment variable
  - HUSKY_SKIP_HOOKS environment variable
  - Any System.cmd with --no-verify

  ## Authority

  Doctrine: NO MERCY, NO DOUBTS
  Classification: PSYCHO MODE SECURITY ENFORCEMENT
  """

  use Credo.Check,
    id: "EX9003",
    base_priority: :critical,
    category: :security,
    exit_status: 1,
    explanations: [
      check: """
      Detects --no-verify and related bypass patterns.

      The --no-verify flag bypasses git hooks and is ABSOLUTELY PROHIBITED
      on the Prismatic Platform. Quality gates exist to maintain platform
      integrity and must never be circumvented.

      NO MERCY, NO DOUBTS.
      """
    ]

  @banned_patterns [
    "--no-verify",
    "GIT_SKIP_HOOKS",
    "HUSKY_SKIP_HOOKS",
    "PRE_COMMIT_ALLOW_NO_CONFIG",
    # -n flag for commit
    "commit.*-n\\s",
    # Various forms
    "no.verify",
    "skip.hooks"
  ]

  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    source_file
    |> SourceFile.source()
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, line_no} ->
      find_violations(line, line_no, issue_meta)
    end)
  end

  defp find_violations(line, line_no, issue_meta) do
    # Skip comments and documentation
    if is_comment_or_doc?(line) do
      []
    else
      @banned_patterns
      |> Enum.filter(fn pattern ->
        case Regex.compile(pattern, [:caseless]) do
          {:ok, regex} -> Regex.match?(regex, line)
          _ -> String.contains?(String.downcase(line), String.downcase(pattern))
        end
      end)
      |> Enum.map(fn pattern ->
        issue_for(issue_meta, pattern, line_no, String.trim(line))
      end)
    end
  end

  defp is_comment_or_doc?(line) do
    trimmed = String.trim(line)

    # Skip if it's a comment, @moduledoc, @doc, or detection code
    String.starts_with?(trimmed, "#") or
      String.starts_with?(trimmed, "@moduledoc") or
      String.starts_with?(trimmed, "@doc") or
      String.starts_with?(trimmed, "\"\"\"") or
      String.contains?(trimmed, "@banned_patterns") or
      String.contains?(trimmed, "# AIAD") or
      String.contains?(trimmed, "# Doctrine") or
      String.contains?(trimmed, "# Authority") or
      String.contains?(trimmed, "Prohibition") or
      String.contains?(trimmed, "Enforcer")
  end

  defp issue_for(issue_meta, trigger, line_no, line_content) do
    format_issue(
      issue_meta,
      message: "🚨 SECURITY: --no-verify bypass pattern detected: '#{trigger}'",
      trigger: trigger,
      line_no: line_no,
      severity: :critical,
      priority: :critical,
      column: find_column(line_content, trigger)
    )
  end

  defp find_column(line, pattern) do
    case :binary.match(String.downcase(line), String.downcase(pattern)) do
      {pos, _len} -> pos + 1
      :nomatch -> 1
    end
  rescue
    _ -> 1
  end
end
