defmodule Prismatic.AIAD.SkipQualityGatesEnforcer do
  @moduledoc """
  SUPREME COMMAND SECURITY ENFORCEMENT - SKIP_QUALITY_GATES=1 ABSOLUTE PROHIBITION

  This module implements tamper-proof enforcement against the SKIP_QUALITY_GATES=1
  environment variable and all related bypass attempts.

  ## Classification
  - **Security Level**: CRITICAL
  - **Doctrine**: NO MERCY, NO DOUBTS
  - **Authority**: SUPREME COMMAND

  ## Protected Environment Variables (ALL BANNED)

  | Variable | Status | Enforcement |
  |----------|--------|-------------|
  | SKIP_QUALITY_GATES | BANNED | Hard Block |
  | SKIP_PRE_COMMIT | BANNED | Hard Block |
  | SKIP_QUALITY | BANNED | Hard Block |
  | SKIP_SIX_SIGMA | BANNED | Hard Block |
  | NO_VERIFY | BANNED | Hard Block |
  | ALLOW_QUALITY_BYPASS | BANNED | Hard Block |
  | BYPASS_QUALITY | BANNED | Hard Block |

  ## Enforcement Mechanisms

  1. **Runtime Detection** - Check environment on module load and function calls
  2. **Audit Trail** - Log all bypass attempts with timestamps and context
  3. **Hard Block** - Prevent execution when bypass detected
  4. **Tamper Guard Integration** - Register with PSYCHO MODE protection
  5. **CI/CD Integration** - Fail pipelines on bypass attempts

  ## Usage

      # Check for bypass attempts (returns :ok or raises)
      Prismatic.AIAD.SkipQualityGatesEnforcer.enforce!()

      # Check and return result
      case Prismatic.AIAD.SkipQualityGatesEnforcer.check() do
        {:ok, :clean} -> proceed()
        {:error, {:bypass_detected, vars}} -> handle_violation(vars)
      end

      # Get audit log of bypass attempts
      Prismatic.AIAD.SkipQualityGatesEnforcer.get_audit_log()
  """

  require Logger

  @banned_env_vars [
    "SKIP_QUALITY_GATES",
    "SKIP_PRE_COMMIT",
    "SKIP_QUALITY",
    "SKIP_SIX_SIGMA",
    "NO_VERIFY",
    "ALLOW_QUALITY_BYPASS",
    "BYPASS_QUALITY",
    "SKIP_HOOKS",
    "NO_QUALITY_CHECK",
    "DISABLE_QUALITY_GATES",
    "SKIP_CREDO",
    "SKIP_DIALYZER",
    "SKIP_TESTS",
    "SKIP_ALL_CHECKS"
  ]

  @banned_values ["1", "true", "yes", "on", "enabled"]

  @audit_file ".aiad/audit/skip_quality_gates_violations.jsonl"

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Enforce bypass prohibition. Raises on violation.

  ## Returns
  - `:ok` if no bypass detected
  - Raises `Prismatic.AIAD.BypassViolationError` if bypass detected
  """
  @spec enforce!() :: :ok | no_return()
  def enforce! do
    case check() do
      {:ok, :clean} ->
        :ok

      {:error, {:bypass_detected, violations}} ->
        log_violation(violations)
        raise_bypass_error(violations)
    end
  end

  @doc """
  Check for bypass attempts without raising.

  ## Returns
  - `{:ok, :clean}` if no bypass detected
  - `{:error, {:bypass_detected, violations}}` if bypass detected
  """
  @spec check() :: {:ok, :clean} | {:error, {:bypass_detected, map()}}
  def check do
    violations = detect_violations()

    case violations do
      empty when empty == %{} -> {:ok, :clean}
      _ -> {:error, {:bypass_detected, violations}}
    end
  end

  @doc """
  Get the list of banned environment variables.
  """
  @spec banned_env_vars() :: [String.t()]
  def banned_env_vars, do: @banned_env_vars

  @doc """
  Get the audit log of all bypass attempts.
  """
  @spec get_audit_log() :: {:ok, [map()]} | {:error, term()}
  def get_audit_log do
    audit_path = Path.join(File.cwd!(), @audit_file)

    case File.read(audit_path) do
      {:ok, content} ->
        entries =
          content
          |> String.split("\n", trim: true)
          |> Enum.map(&Jason.decode!/1)

        {:ok, entries}

      {:error, :enoent} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Check if a specific environment variable is banned.
  """
  @spec banned?(String.t()) :: boolean()
  def banned?(var_name) do
    var_name in @banned_env_vars
  end

  @doc """
  Generate enforcement report for CI/CD integration.
  """
  @spec enforcement_report() :: map()
  def enforcement_report do
    violations = detect_violations()

    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      status: if(violations == %{}, do: :clean, else: :violation),
      violations: violations,
      banned_vars_checked: length(@banned_env_vars),
      enforcement_level: :supreme_command,
      doctrine: "NO MERCY, NO DOUBTS"
    }
  end

  # ============================================================================
  # Detection Logic
  # ============================================================================

  defp detect_violations do
    @banned_env_vars
    |> Enum.map(fn var ->
      value = System.get_env(var)
      {var, value}
    end)
    |> Enum.filter(fn {_var, value} ->
      value != nil && String.downcase(to_string(value)) in @banned_values
    end)
    |> Map.new()
  end

  # ============================================================================
  # Audit Logging
  # ============================================================================

  defp log_violation(violations) do
    entry = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      event_type: "bypass_attempt",
      violations: violations,
      user: System.get_env("USER", "unknown"),
      hostname: get_hostname(),
      cwd: File.cwd!(),
      git_branch: get_git_branch(),
      ci_job_id: System.get_env("CI_JOB_ID"),
      ci_pipeline_id: System.get_env("CI_PIPELINE_ID"),
      github_actions: System.get_env("GITHUB_ACTIONS"),
      enforcement_action: :blocked
    }

    # Log to stderr
    Logger.error("""
    ============================================================
    SUPREME COMMAND SECURITY VIOLATION DETECTED
    ============================================================

    SKIP_QUALITY_GATES BYPASS ATTEMPT BLOCKED

    Detected violations:
    #{format_violations(violations)}

    User: #{entry.user}
    Host: #{entry.hostname}
    Branch: #{entry.git_branch}

    This attempt has been logged to audit trail.
    NO MERCY, NO DOUBTS - bypasses are ABSOLUTELY PROHIBITED.

    ============================================================
    """)

    # Append to audit file
    write_audit_entry(entry)

    # Record in TamperGuard if available
    try do
      Prismatic.AIAD.TamperGuard.record_evidence(%{
        type: :skip_quality_gates_bypass_attempt,
        violations: violations,
        action: :blocked
      })
    rescue
      _ -> :ok
    end
  end

  defp write_audit_entry(entry) do
    audit_path = Path.join(File.cwd!(), @audit_file)

    # Ensure directory exists
    audit_path |> Path.dirname() |> File.mkdir_p!()

    # Append entry
    File.write!(audit_path, Jason.encode!(entry) <> "\n", [:append])
  end

  defp format_violations(violations) do
    violations
    |> Enum.map(fn {var, value} -> "  #{var}=#{value}" end)
    |> Enum.join("\n")
  end

  defp get_hostname do
    case :inet.gethostname() do
      {:ok, hostname} -> to_string(hostname)
      _ -> "unknown"
    end
  end

  defp get_git_branch do
    case System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"], stderr_to_stdout: true) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end

  # ============================================================================
  # Error Handling
  # ============================================================================

  defp raise_bypass_error(violations) do
    vars = Map.keys(violations) |> Enum.join(", ")

    raise Prismatic.AIAD.BypassViolationError,
      message: """
      SUPREME COMMAND SECURITY VIOLATION: Quality gate bypass attempted

      Detected banned environment variables: #{vars}

      SKIP_QUALITY_GATES and related bypass flags are ABSOLUTELY PROHIBITED
      under the NO MERCY, NO DOUBTS doctrine.

      Resolution:
      1. Unset all banned environment variables
      2. Run quality gates properly
      3. Fix any quality issues before proceeding

      This violation has been logged to the audit trail.
      """
  end
end

defmodule Prismatic.AIAD.BypassViolationError do
  @moduledoc """
  Error raised when a quality gate bypass attempt is detected.
  """
  defexception [:message]
end
