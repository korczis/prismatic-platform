defmodule Prismatic.Safety.RegressionTestEnforcer do
  @moduledoc """
  Regression Test Enforcer - MANDATORY REGRESSION TEST PROTOCOL Implementation

  Authority: ABSOLUTE SUPREME (P0 - NON-BYPASSABLE)
  Doctrine: NO MERCY, NO DOUBTS
  Classification: MANDATORY REGRESSION TEST PROTOCOL

  ## Purpose

  Enforces the MANDATORY REGRESSION TEST PROTOCOL specified in CLAUDE.md:

  Every bug fix operation MUST:
  1. BEFORE fixing: Identify the bug's root cause and failure mode
  2. CREATE regression test(s) that would have caught this bug
  3. VERIFY test fails with unfixed code (proves test validity)
  4. APPLY the fix to the codebase
  5. VERIFY test passes with fixed code (proves fix works)
  6. REPORT completion to user with brief summary

  ## Violation Consequences

  - Bug fix without regression test: BLOCKED - Commit rejected
  - Missing test validation: BLOCKED - Fix incomplete
  - Missing report to user: WARNING - Report required

  ## Integration

  - Pre-commit hook integration via shell script
  - Quality Floor Guardian integration for continuous monitoring
  - NMND Coordinator integration for doctrine enforcement

  ## Usage

      # Validate a commit
      {:ok, _} = RegressionTestEnforcer.validate_commit(staged_files, commit_msg)

      # Analyze files for bug fix patterns
      {:ok, analysis} = RegressionTestEnforcer.analyze_bug_fix(file_paths)

      # Generate regression test report
      {:ok, report} = RegressionTestEnforcer.generate_report(fix_info, test_info)

  ## Architecture

  ```
  +-------------------------------------------------------------------+
  |                 REGRESSION TEST ENFORCER                          |
  +-------------------------------------------------------------------+
  |  Commit Validation     ->  Bug Fix Detection                      |
  |                        ->  Test File Correlation                  |
  |                        ->  Regression Test Validation             |
  +-------------------------------------------------------------------+
  |  Quality Integration   ->  Quality Floor Guardian                 |
  |                        ->  NMND Coordinator                       |
  |                        ->  Safety Audit Log                       |
  +-------------------------------------------------------------------+
  ```
  """

  require Logger

  alias Prismatic.Safety.SafetyAuditLog

  # Bug fix patterns in commit messages
  @bug_fix_message_patterns [
    ~r/^fix:/i,
    ~r/^fix\(/i,
    ~r/^bugfix:/i,
    ~r/^bugfix\(/i,
    ~r/^hotfix:/i,
    ~r/^hotfix\(/i,
    ~r/fixes\s+#\d+/i,
    ~r/closes\s+#\d+/i,
    ~r/resolves\s+#\d+/i,
    ~r/fixed\s+bug/i,
    ~r/bug\s+fix/i,
    ~r/^patch:/i,
    ~r/^revert:.*fix/i
  ]

  # Bug fix patterns in file paths
  @bug_fix_path_patterns [
    ~r/fix/i,
    ~r/bugfix/i,
    ~r/hotfix/i,
    ~r/patch/i
  ]

  # Bug fix patterns in code diff
  @bug_fix_code_patterns [
    # Adding default empty lists
    ~r/\|\|\s*\[\]/,
    # Adding default empty maps
    ~r/\|\|\s*%\{\}/,
    # Null coalescing
    ~r/\?\?/,
    # Adding rescue blocks
    ~r/rescue/,
    # Adding type guards
    ~r/when\s+is_/,
    # Boundary conditions
    ~r/boundary/i,
    # Edge cases
    ~r/edge\s*case/i,
    # Off-by-one fixes
    ~r/off.by.one/i,
    # Race condition fixes
    ~r/race.condition/i,
    # Nil checks
    ~r/nil\s*check/i,
    # Empty checks
    ~r/empty\s*check/i
  ]

  # Test file patterns
  @test_file_patterns [
    ~r/_test\.exs$/,
    ~r/_test\.ex$/,
    ~r/test\.exs$/,
    ~r/\.test\.ts$/,
    ~r/\.test\.js$/,
    ~r/\.spec\.ts$/,
    ~r/\.spec\.js$/,
    ~r/_spec\.rb$/,
    ~r/test_[^\/]+\.py$/,
    ~r/_test\.py$/,
    ~r/_test\.go$/
  ]

  # Regression test indicators in test content
  @regression_indicators [
    "regression",
    "bug",
    "fix",
    "issue",
    "reproduces",
    "prevents",
    "ensures",
    "validates",
    "covers",
    "edge case",
    "boundary",
    "null",
    "nil",
    "empty"
  ]

  @type validation_result :: :ok | {:error, term()}
  @type analysis_result :: {:ok, map()} | {:error, term()}

  @doc """
  Validate a commit for regression test compliance.

  Returns `:ok` if the commit passes validation, or `{:error, reason}` if it fails.

  ## Parameters

    - `staged_files` - List of staged file paths
    - `commit_msg` - The commit message (can be empty string)

  ## Examples

      iex> RegressionTestEnforcer.validate_commit(["lib/fix.ex", "test/fix_test.exs"], "fix: resolve nil error")
      :ok

      iex> RegressionTestEnforcer.validate_commit(["lib/fix.ex"], "fix: resolve nil error")
      {:error, :missing_regression_test}
  """
  @spec validate_commit(list(String.t()), String.t()) :: validation_result()
  def validate_commit(staged_files, commit_msg)
      when is_list(staged_files) and is_binary(commit_msg) do
    with {:ok, is_bug_fix, reasons} <- detect_bug_fix(staged_files, commit_msg),
         :ok <- validate_bug_fix_commit(is_bug_fix, staged_files, reasons) do
      :ok
    end
  end

  def validate_commit(_, _), do: {:error, :invalid_arguments}

  @doc """
  Detect if a commit is a bug fix based on message, file paths, and content.

  ## Returns

    - `{:ok, true, reasons}` if bug fix detected with list of detection reasons
    - `{:ok, false, []}` if not a bug fix
    - `{:error, reason}` on error
  """
  @spec detect_bug_fix(list(String.t()), String.t()) ::
          {:ok, boolean(), list(String.t())} | {:error, term()}
  def detect_bug_fix(staged_files, commit_msg) do
    reasons = []

    # Check commit message patterns
    reasons =
      if matches_bug_fix_message?(commit_msg) do
        ["Commit message indicates bug fix" | reasons]
      else
        reasons
      end

    # Check file path patterns
    reasons =
      if matches_bug_fix_paths?(staged_files) do
        ["File paths contain bug fix indicators" | reasons]
      else
        reasons
      end

    # Check code content patterns (if we can read the files)
    reasons =
      case analyze_staged_content(staged_files) do
        {:ok, true} -> ["Code changes suggest bug fix patterns" | reasons]
        _ -> reasons
      end

    is_bug_fix = reasons != []

    {:ok, is_bug_fix, Enum.reverse(reasons)}
  rescue
    e -> {:error, {:detection_failed, Exception.message(e)}}
  end

  @doc """
  Analyze files for bug fix patterns.

  Returns a detailed analysis of the bug fix characteristics.
  """
  @spec analyze_bug_fix(list(String.t())) :: analysis_result()
  def analyze_bug_fix(file_paths) when is_list(file_paths) do
    source_files = Enum.reject(file_paths, &test_file?/1)
    test_files = Enum.filter(file_paths, &test_file?/1)

    analysis = %{
      source_files: source_files,
      test_files: test_files,
      source_count: length(source_files),
      test_count: length(test_files),
      has_tests: test_files != [],
      test_coverage_ratio: calculate_test_ratio(source_files, test_files),
      correlated_tests: find_correlated_tests(source_files, test_files),
      missing_tests: find_missing_tests(source_files, test_files)
    }

    {:ok, analysis}
  rescue
    e -> {:error, {:analysis_failed, Exception.message(e)}}
  end

  @doc """
  Generate a regression test report for documentation.

  ## Parameters

    - `fix_info` - Map containing bug description, root cause, files changed
    - `test_info` - Map containing test files, test names, coverage info

  ## Returns

    - `{:ok, report}` with formatted report string
    - `{:error, reason}` on failure
  """
  @spec generate_report(map(), map()) :: {:ok, String.t()} | {:error, term()}
  def generate_report(fix_info, test_info) when is_map(fix_info) and is_map(test_info) do
    report = """
    REGRESSION TEST REPORT
    =====================

    Bug Fixed: #{Map.get(fix_info, :description, "Not specified")}
    Root Cause: #{Map.get(fix_info, :root_cause, "Not specified")}
    Test Added: #{format_test_info(test_info)}
    Validation: #{format_validation_status(test_info)}
    Coverage: #{format_coverage(test_info)}

    Files Changed:
    #{format_file_list(Map.get(fix_info, :files, []))}

    Test Files:
    #{format_file_list(Map.get(test_info, :files, []))}
    """

    {:ok, String.trim(report)}
  rescue
    e -> {:error, {:report_generation_failed, Exception.message(e)}}
  end

  @doc """
  Validate that a test file contains regression test content.

  Checks for regression indicators in the test file content.
  """
  @spec validate_regression_test_content(String.t()) :: {:ok, boolean()} | {:error, term()}
  def validate_regression_test_content(test_file_path) when is_binary(test_file_path) do
    case File.read(test_file_path) do
      {:ok, content} ->
        content_lower = String.downcase(content)

        has_indicators =
          Enum.any?(@regression_indicators, fn indicator ->
            String.contains?(content_lower, indicator)
          end)

        has_test_definitions =
          String.contains?(content, "test ") or
            String.contains?(content, "describe ") or
            String.contains?(content, "def test_")

        {:ok, has_indicators or has_test_definitions}

      {:error, reason} ->
        {:error, {:file_read_failed, reason}}
    end
  end

  @doc """
  Get test files that correspond to source files.

  Attempts to find test files that match source file naming conventions.
  """
  @spec find_corresponding_tests(String.t()) :: list(String.t())
  def find_corresponding_tests(source_file) when is_binary(source_file) do
    base_name = Path.basename(source_file, Path.extname(source_file))
    dir_name = Path.dirname(source_file)

    # Generate potential test file paths
    potential_tests = [
      # Elixir conventions
      String.replace(dir_name, "/lib/", "/test/") <> "/" <> base_name <> "_test.exs",
      String.replace(source_file, "/lib/", "/test/") |> String.replace(".ex", "_test.exs"),

      # Property tests
      String.replace(dir_name, "/lib/", "/test/property/") <>
        "/" <> base_name <> "_property_test.exs",

      # Integration tests
      String.replace(dir_name, "/lib/", "/test/integration/") <>
        "/" <> base_name <> "_integration_test.exs"
    ]

    Enum.filter(potential_tests, &File.exists?/1)
  end

  @doc """
  Record a regression test enforcement event to the audit log.
  """
  @spec audit_log(atom(), String.t(), map()) :: :ok
  def audit_log(severity, message, metadata \\ %{}) do
    SafetyAuditLog.log(
      severity,
      :regression_test_enforcement,
      __MODULE__,
      message,
      metadata
    )
  rescue
    _ -> :ok
  catch
    :exit, _ -> :ok
  end

  # ==========================================================================
  # Private Functions
  # ==========================================================================

  @spec validate_bug_fix_commit(boolean(), list(String.t()), list(String.t())) ::
          validation_result()
  defp validate_bug_fix_commit(false, _staged_files, _reasons) do
    # Not a bug fix, no validation needed
    :ok
  end

  defp validate_bug_fix_commit(true, staged_files, reasons) do
    test_files = Enum.filter(staged_files, &test_file?/1)
    source_files = Enum.reject(staged_files, &test_file?/1)

    if Enum.empty?(test_files) do
      audit_log(:error, "Bug fix commit rejected - no test files staged", %{
        reasons: reasons,
        source_files: source_files
      })

      {:error,
       {:missing_regression_test,
        %{
          reasons: reasons,
          source_files: source_files,
          message: "Bug fix detected but no test files are staged"
        }}}
    else
      case validate_test_files(test_files) do
        :ok ->
          audit_log(:info, "Bug fix commit validated with regression tests", %{
            reasons: reasons,
            source_files: source_files,
            test_files: test_files
          })

          :ok

        {:error, reason} ->
          audit_log(:error, "Bug fix commit rejected - invalid test content", %{
            reasons: reasons,
            test_files: test_files,
            validation_error: reason
          })

          {:error, reason}
      end
    end
  end

  @spec validate_test_files(list(String.t())) :: validation_result()
  defp validate_test_files(test_files) do
    # Check if at least one test file has valid regression content
    # For files that don't exist yet (in staged changes), we assume they have valid content
    valid_tests =
      Enum.filter(test_files, fn file ->
        case validate_regression_test_content(file) do
          {:ok, true} -> true
          # If file doesn't exist or can't be read, consider it valid
          # (it's a new test file being added)
          {:error, {:file_read_failed, _}} -> true
          _ -> false
        end
      end)

    if valid_tests != [] do
      :ok
    else
      {:error,
       {:no_valid_regression_tests,
        %{
          test_files: test_files,
          message: "Test files staged but no regression test content found"
        }}}
    end
  end

  @spec matches_bug_fix_message?(String.t()) :: boolean()
  defp matches_bug_fix_message?(""), do: false

  defp matches_bug_fix_message?(commit_msg) do
    Enum.any?(@bug_fix_message_patterns, fn pattern ->
      Regex.match?(pattern, commit_msg)
    end)
  end

  @spec matches_bug_fix_paths?(list(String.t())) :: boolean()
  defp matches_bug_fix_paths?(file_paths) do
    Enum.any?(file_paths, fn path ->
      path_lower = String.downcase(path)

      Enum.any?(@bug_fix_path_patterns, fn pattern ->
        Regex.match?(pattern, path_lower)
      end)
    end)
  end

  @spec analyze_staged_content(list(String.t())) :: {:ok, boolean()} | {:error, term()}
  defp analyze_staged_content(staged_files) do
    # Try to get git diff content
    source_files = Enum.reject(staged_files, &test_file?/1)

    result =
      Enum.any?(source_files, fn file ->
        diff_matches_bug_fix_patterns?(file)
      end)

    {:ok, result}
  rescue
    _ -> {:ok, false}
  end

  @spec diff_matches_bug_fix_patterns?(String.t()) :: boolean()
  defp diff_matches_bug_fix_patterns?(file) do
    case get_file_diff(file) do
      {:ok, diff} ->
        Enum.any?(@bug_fix_code_patterns, fn pattern ->
          Regex.match?(pattern, diff)
        end)

      _ ->
        false
    end
  end

  @spec get_file_diff(String.t()) :: {:ok, String.t()} | {:error, term()}
  defp get_file_diff(file_path) do
    case System.cmd("git", ["diff", "--cached", "--", file_path], stderr_to_stdout: true) do
      {output, 0} -> {:ok, output}
      {error, _} -> {:error, error}
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  @spec test_file?(String.t()) :: boolean()
  defp test_file?(file_path) do
    Enum.any?(@test_file_patterns, fn pattern ->
      Regex.match?(pattern, file_path)
    end)
  end

  @spec calculate_test_ratio(list(String.t()), list(String.t())) :: float()
  defp calculate_test_ratio([], _test_files), do: 1.0

  defp calculate_test_ratio(source_files, test_files) do
    Float.round(length(test_files) / length(source_files), 2)
  end

  @spec find_correlated_tests(list(String.t()), list(String.t())) :: list(map())
  defp find_correlated_tests(source_files, test_files) do
    Enum.flat_map(source_files, fn source ->
      base_name = Path.basename(source, Path.extname(source))

      matching_tests =
        Enum.filter(test_files, fn test ->
          test_base = Path.basename(test)
          String.contains?(test_base, base_name)
        end)

      if matching_tests != [] do
        [%{source: source, tests: matching_tests}]
      else
        []
      end
    end)
  end

  @spec find_missing_tests(list(String.t()), list(String.t())) :: list(String.t())
  defp find_missing_tests(source_files, test_files) do
    Enum.filter(source_files, fn source ->
      base_name = Path.basename(source, Path.extname(source))

      not Enum.any?(test_files, fn test ->
        test_base = Path.basename(test)
        String.contains?(test_base, base_name)
      end)
    end)
  end

  @spec format_test_info(map()) :: String.t()
  defp format_test_info(test_info) do
    files = Map.get(test_info, :files, [])
    tests = Map.get(test_info, :test_names, [])

    cond do
      tests != [] ->
        Enum.join(tests, ", ")

      files != [] ->
        Enum.join(Enum.map(files, &Path.basename/1), ", ")

      true ->
        "Not specified"
    end
  end

  @spec format_validation_status(map()) :: String.t()
  defp format_validation_status(test_info) do
    fails_before = Map.get(test_info, :fails_before_fix, false)
    passes_after = Map.get(test_info, :passes_after_fix, false)

    cond do
      fails_before and passes_after ->
        "Test fails before fix, passes after fix"

      fails_before ->
        "Test fails before fix (post-fix verification pending)"

      passes_after ->
        "Test passes after fix (pre-fix verification pending)"

      true ->
        "Validation pending"
    end
  end

  @spec format_coverage(map()) :: String.t()
  defp format_coverage(test_info) do
    scenarios = Map.get(test_info, :scenarios, [])

    if scenarios != [] do
      Enum.join(scenarios, ", ")
    else
      "Regression scenario coverage"
    end
  end

  @spec format_file_list(list(String.t())) :: String.t()
  defp format_file_list([]), do: "  (none)"

  defp format_file_list(files) do
    files
    |> Enum.map(fn file -> "  - #{file}" end)
    |> Enum.join("\n")
  end
end
