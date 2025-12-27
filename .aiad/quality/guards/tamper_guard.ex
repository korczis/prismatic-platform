defmodule Prismatic.AIAD.Quality.Guards.TamperGuard do
  @moduledoc """
  Comprehensive tamper protection guard for the Mycelial Quality Organism.

  Provides real-time protection against all forms of quality system tampering:
  - File modification detection
  - Hash chain validation
  - Environment manipulation detection
  - Git hook integrity verification
  - CI configuration protection

  ## Authority Levels

  - L1: Regular developers      - Cannot modify quality infrastructure
  - L2: Quality engineers       - Can modify gates but not enforcement
  - L3: Platform architects     - Can modify contracts and enforcement
  - L4: Supreme authority       - Can modify core tamper detection

  ## Usage

      # Full tamper check
      case TamperGuard.check() do
        :secure -> "System integrity verified"
        {:compromised, findings} -> "Tampering detected: #{inspect(findings)}"
      end
  """

  alias Prismatic.AIAD.Quality.Guards.AuthorityValidator
  alias Prismatic.AIAD.Quality.Guards.BypassDetector
  alias Prismatic.AIAD.Quality.Guards.PermissionEnforcer
  alias Prismatic.AIAD.Quality.TamperDetector
  alias Prismatic.AIAD.Quality.DigestCalculator

  @protected_files [
    # L4: Supreme Authority
    ".aiad/quality/contract.yml",
    ".aiad/quality/contract.sha256",
    ".aiad/quality/lib/prismatic/aiad/quality/tamper_detector.ex",
    ".aiad/quality/lib/prismatic/aiad/quality/digest_calculator.ex",
    ".github/CODEOWNERS",

    # L3: Platform Architects
    ".aiad/quality/guards/",
    ".githooks/pre-commit",
    ".githooks/pre-push",
    ".gitlab-ci.yml",
    ".gitlab-ci/quality.yml",
    ".gitlab-ci/six-sigma.yml",
    ".aiad/quality/lib/prismatic/aiad/quality/lockdown_coordinator.ex",
    ".aiad/quality/lib/prismatic/aiad/quality/evidence_generator.ex",
    ".aiad/quality/lib/prismatic/aiad/quality/incident_engine.ex"
  ]

  @type tamper_finding :: %{
    category: :file_modified | :hash_mismatch | :bypass_detected | :authority_violation | :hook_tampered,
    file: String.t(),
    details: String.t(),
    severity: :warning | :error | :critical,
    authority_required: AuthorityValidator.authority_level(),
    timestamp: DateTime.t()
  }

  @type check_result :: :secure | {:compromised, list(tamper_finding())}

  @spec check() :: check_result()
  def check do
    findings = []
      |> check_contract_integrity()
      |> check_protected_files()
      |> check_bypass_attempts()
      |> check_hook_integrity()
      |> check_environment_tampering()

    if Enum.empty?(findings) do
      :secure
    else
      {:compromised, Enum.sort_by(findings, & &1.severity, :desc)}
    end
  end

  @spec quick_check() :: check_result()
  def quick_check do
    # Quick check for pre-commit - only critical items
    findings = []
      |> check_contract_integrity()
      |> check_environment_tampering()

    if Enum.empty?(findings) do
      :secure
    else
      {:compromised, findings}
    end
  end

  @spec check_staged_changes() :: check_result()
  def check_staged_changes do
    case PermissionEnforcer.validate_staged_changes() do
      :ok -> :secure
      {:blocked, violations} ->
        findings = Enum.map(violations, fn v ->
          %{
            category: :authority_violation,
            file: v.file,
            details: v.reason,
            severity: v.severity,
            authority_required: AuthorityValidator.get_required_authority(v.file),
            timestamp: DateTime.utc_now()
          }
        end)
        {:compromised, findings}
    end
  end

  @spec verify_baseline() :: :ok | {:drift_detected, list(String.t())}
  def verify_baseline do
    baseline_path = ".aiad/quality/baseline.sha256"

    if File.exists?(baseline_path) do
      case TamperDetector.verify_against_baseline(".aiad/quality") do
        :ok -> :ok
        {:modified, modifications} -> {:drift_detected, modifications}
        {:error, reason} -> {:drift_detected, [reason]}
      end
    else
      {:drift_detected, ["Baseline not established"]}
    end
  end

  @spec create_baseline() :: {:ok, String.t()} | {:error, String.t()}
  def create_baseline do
    try do
      baseline_path = TamperDetector.create_baseline_digests(".aiad/quality")
      {:ok, baseline_path}
    rescue
      error -> {:error, Exception.message(error)}
    end
  end

  @spec get_protection_status() :: map()
  def get_protection_status do
    %{
      check_result: check(),
      baseline_status: verify_baseline(),
      protected_files: AuthorityValidator.list_protected_files(),
      bypass_scan: BypassDetector.quick_scan(),
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @spec block_and_report(list(tamper_finding())) :: :blocked
  def block_and_report(findings) do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("TAMPER GUARD - QUALITY INFRASTRUCTURE PROTECTION")
    IO.puts(String.duplicate("=", 80))
    IO.puts("\n[CRITICAL] Quality system tampering detected!\n")

    Enum.each(findings, fn finding ->
      severity_indicator = case finding.severity do
        :critical -> "[!!!]"
        :error -> "[!!]"
        :warning -> "[!]"
      end

      IO.puts("#{severity_indicator} #{finding.category}")
      IO.puts("    File: #{finding.file}")
      IO.puts("    Details: #{finding.details}")
      IO.puts("    Required Authority: #{AuthorityValidator.authority_name(finding.authority_required)}")
      IO.puts("")
    end)

    IO.puts(String.duplicate("=", 80))
    IO.puts("ACTION: Commit/push BLOCKED pending authority review")
    IO.puts("ESCALATION: Contact platform architects or supreme authority")
    IO.puts(String.duplicate("=", 80) <> "\n")

    :blocked
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  defp check_contract_integrity(findings) do
    case TamperDetector.detect_contract_tamper(".aiad/quality/contract.yml") do
      :ok ->
        findings

      {:tampered, reason} ->
        [%{
          category: :hash_mismatch,
          file: ".aiad/quality/contract.yml",
          details: reason,
          severity: :critical,
          authority_required: :l4,
          timestamp: DateTime.utc_now()
        } | findings]
    end
  end

  defp check_protected_files(findings) do
    # Check if any protected files have been staged for commit
    case System.cmd("git", ["diff", "--cached", "--name-only"]) do
      {output, 0} ->
        staged_files = output |> String.trim() |> String.split("\n", trim: true)

        protected_staged = Enum.filter(staged_files, fn file ->
          Enum.any?(@protected_files, fn protected ->
            String.starts_with?(file, protected) or file == protected
          end)
        end)

        {:ok, user} = AuthorityValidator.get_user_from_git()

        new_findings = Enum.flat_map(protected_staged, fn file ->
          required = AuthorityValidator.get_required_authority(file)

          case AuthorityValidator.validate_modification(file, user) do
            :ok ->
              []

            {:unauthorized, reason} ->
              [%{
                category: :authority_violation,
                file: file,
                details: reason,
                severity: :critical,
                authority_required: required,
                timestamp: DateTime.utc_now()
              }]
          end
        end)

        new_findings ++ findings

      _ ->
        findings
    end
  end

  defp check_bypass_attempts(findings) do
    case BypassDetector.full_scan() do
      :clean ->
        findings

      {:bypasses_detected, bypass_findings} ->
        new_findings = Enum.map(bypass_findings, fn bf ->
          %{
            category: :bypass_detected,
            file: bf.location,
            details: "Bypass pattern: #{bf.pattern}",
            severity: bf.severity,
            authority_required: :l4,  # Any bypass attempt requires supreme authority
            timestamp: bf.timestamp
          }
        end)

        new_findings ++ findings
    end
  end

  defp check_hook_integrity(findings) do
    case TamperDetector.detect_git_hook_tampering() do
      :ok ->
        findings

      {:tampered, reason} ->
        [%{
          category: :hook_tampered,
          file: ".githooks/",
          details: reason,
          severity: :critical,
          authority_required: :l3,
          timestamp: DateTime.utc_now()
        } | findings]
    end
  end

  defp check_environment_tampering(findings) do
    bypass_vars = BypassDetector.get_set_bypass_variables()

    if Enum.empty?(bypass_vars) do
      findings
    else
      new_findings = Enum.map(bypass_vars, fn {var, value} ->
        %{
          category: :bypass_detected,
          file: "ENV:#{var}",
          details: "Environment variable set: #{var}=#{value}",
          severity: :critical,
          authority_required: :l4,
          timestamp: DateTime.utc_now()
        }
      end)

      new_findings ++ findings
    end
  end
end
