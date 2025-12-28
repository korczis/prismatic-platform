defmodule Credo.Check.Security.SkipQualityGatesProhibition do
  @moduledoc """
  AIAD SIX SIGMA PSYCHO MODE - Custom Credo Check

  **ABSOLUTE PROHIBITION**: Detects any usage of SKIP_QUALITY_GATES or similar
  bypass environment variables in source code.

  ## Banned Variables (14 total)

  - SKIP_QUALITY_GATES
  - SKIP_PRE_COMMIT
  - SKIP_QUALITY
  - SKIP_SIX_SIGMA
  - NO_VERIFY
  - ALLOW_QUALITY_BYPASS
  - BYPASS_QUALITY
  - SKIP_HOOKS
  - SKIP_ALL_CHECKS
  - NO_QUALITY_CHECK
  - DISABLE_QUALITY_GATES
  - SKIP_CREDO
  - SKIP_DIALYZER
  - SKIP_TESTS

  ## Enforcement

  This check runs at `:critical` priority and will cause Credo to fail
  if any bypass attempt is detected in source code.

  ## Examples

  These patterns will trigger a CRITICAL violation:

      # VIOLATION: Direct env access
      System.get_env("SKIP_QUALITY_GATES")

      # VIOLATION: Pattern matching on bypass
      case System.get_env("SKIP_QUALITY") do

      # VIOLATION: Conditional bypass
      if System.get_env("NO_VERIFY") == "1" do

      # VIOLATION: String containing bypass
      @bypass_var "SKIP_QUALITY_GATES"

  ## Authority

  Doctrine: NO MERCY, NO DOUBTS
  Classification: PSYCHO MODE SECURITY ENFORCEMENT
  Bypass Tolerance: ZERO
  """

  use Credo.Check,
    id: "EX9001",
    base_priority: :critical,
    category: :security,
    exit_status: 1,
    explanations: [
      check: """
      ABSOLUTE PROHIBITION: Quality gate bypass attempts are FORBIDDEN.

      The use of SKIP_QUALITY_GATES or similar environment variables in source
      code is a critical security violation. Quality gates exist to ensure
      platform integrity and cannot be bypassed under ANY circumstances.

      If you encounter this violation:
      1. REMOVE the bypass code immediately
      2. Fix the underlying quality issue
      3. Never attempt to bypass quality gates

      Doctrine: NO MERCY, NO DOUBTS
      Authority: ARCHER SUPREME ABSOLUTE
      """
    ]

  @banned_variables [
    "SKIP_QUALITY_GATES",
    "SKIP_PRE_COMMIT",
    "SKIP_QUALITY",
    "SKIP_SIX_SIGMA",
    "NO_VERIFY",
    "ALLOW_QUALITY_BYPASS",
    "BYPASS_QUALITY",
    "SKIP_HOOKS",
    "SKIP_ALL_CHECKS",
    "NO_QUALITY_CHECK",
    "DISABLE_QUALITY_GATES",
    "SKIP_CREDO",
    "SKIP_DIALYZER",
    "SKIP_TESTS"
  ]

  @banned_patterns Enum.map(@banned_variables, &String.downcase/1)

  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    source_file
    |> Credo.Code.to_tokens()
    |> find_bypass_attempts(issue_meta)
  end

  defp find_bypass_attempts(tokens, issue_meta) do
    tokens
    |> Enum.reduce([], fn token, acc ->
      case check_token(token) do
        {:violation, variable, line, column} ->
          issue = issue_for(issue_meta, variable, line, column)
          [issue | acc]

        :ok ->
          acc
      end
    end)
  end

  defp check_token({:bin_string, {line, column, _}, [string]}) when is_binary(string) do
    check_string(string, line, column)
  end

  defp check_token({:atom, {line, column, _}, atom}) do
    check_string(Atom.to_string(atom), line, column)
  end

  defp check_token({:identifier, {line, column, _}, identifier}) do
    check_string(Atom.to_string(identifier), line, column)
  end

  defp check_token(_), do: :ok

  defp check_string(string, line, column) do
    string_lower = String.downcase(string)

    case Enum.find(@banned_patterns, &String.contains?(string_lower, &1)) do
      nil ->
        :ok

      pattern ->
        # Find the original variable name
        variable = find_original_variable(pattern)
        {:violation, variable, line, column}
    end
  end

  defp find_original_variable(pattern) do
    Enum.find(@banned_variables, fn var ->
      String.downcase(var) == pattern
    end) || String.upcase(pattern)
  end

  defp issue_for(issue_meta, variable, line, column) do
    format_issue(
      issue_meta,
      message:
        "🚨 CRITICAL SECURITY VIOLATION: Quality gate bypass '#{variable}' is ABSOLUTELY PROHIBITED",
      trigger: variable,
      line_no: line,
      column: column,
      severity: :critical,
      priority: :critical
    )
  end
end
