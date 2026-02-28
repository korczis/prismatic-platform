defmodule Prismatic.AIAD.TamperGuard do
  @moduledoc """
  AIAD SIX SIGMA PSYCHO MODE - Tamper Guard Protection System.

  Provides comprehensive tamper detection and protection for critical AIAD infrastructure:

  - Contract digest verification for protected files
  - Evidence integrity checksums
  - Automatic audit logging
  - Self-verification capabilities
  - CI/CD integration for blocking unauthorized changes

  ## Protected Paths (PSYCHO MODE)

  1. `.aiad/` - AIAD standard, agents, policies
  2. `.gitlab-ci.yml` - CI/CD pipeline configuration
  3. `scripts/hooks/` - Git hook enforcement scripts
  4. `lib/mix/tasks/aiad.*` - Quality enforcement mix tasks
  5. `apps/prismatic/lib/prismatic/aiad/` - Quality guards implementation
  6. `.github/CODEOWNERS` - Code ownership definitions
  7. `apps/prismatic_safety/` - Safety and guardrail modules

  ## Usage

      # Verify all protected files
      {:ok, report} = Prismatic.AIAD.TamperGuard.verify_all()

      # Verify specific file
      {:ok, result} = Prismatic.AIAD.TamperGuard.verify_file(".github/CODEOWNERS")

      # Generate contract digest
      {:ok, digest} = Prismatic.AIAD.TamperGuard.generate_digest()

      # Check for tampering
      case Prismatic.AIAD.TamperGuard.detect_tampering() do
        {:ok, :clean} -> IO.puts("No tampering detected")
        {:error, {:tampered, files}} -> IO.puts("ALERT: Tampering detected!")
      end

  ## Exit Codes

  - 0: All protected files verified
  - 1: Tampering detected in non-critical files
  - 2: Tampering detected in critical files
  - 3: Contract digest mismatch
  - 4: Evidence integrity violation
  """

  require Logger

  alias PrismaticCore.GitTrees

  @type verification_result :: %{
          file: String.t(),
          status: :verified | :tampered | :missing | :new,
          expected_hash: String.t() | nil,
          actual_hash: String.t() | nil,
          message: String.t()
        }

  @type tamper_report :: %{
          timestamp: DateTime.t(),
          status: :clean | :tampered | :error,
          verified_files: non_neg_integer(),
          tampered_files: non_neg_integer(),
          missing_files: non_neg_integer(),
          new_files: non_neg_integer(),
          results: [verification_result()],
          contract_digest: String.t() | nil,
          evidence_integrity: boolean()
        }

  # Protected paths under PSYCHO MODE
  @protected_paths [
    ".aiad/",
    ".gitlab-ci.yml",
    ".gitlab-ci/",
    "scripts/hooks/",
    "lib/mix/tasks/aiad.",
    "apps/prismatic/lib/mix/tasks/aiad.",
    "apps/prismatic/lib/prismatic/aiad/",
    ".github/CODEOWNERS",
    "apps/prismatic_safety/"
  ]

  # Critical files that trigger L3 enforcement
  @critical_files [
    ".github/CODEOWNERS",
    ".gitlab-ci.yml",
    ".aiad/policies/",
    ".aiad/doctrine/",
    "apps/prismatic/lib/prismatic/aiad/quality_guards.ex",
    "apps/prismatic/lib/prismatic/aiad/skip_quality_gates_enforcer.ex",
    "apps/prismatic_safety/lib/prismatic_safety/",
    ".githooks/pre-commit-unified",
    ".githooks/pre-commit-no-bypass",
    ".gitlab-ci/skip-quality-gates-enforcer.yml"
  ]

  # Contract digest file location
  @contract_digest_file ".aiad/tamper_guard/contract_digest.json"

  # Evidence integrity file location
  @evidence_file ".aiad/tamper_guard/evidence.json"

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Verify all protected files against stored contract digest.

  Returns a comprehensive report of verification status for all protected files.
  """
  @spec verify_all(keyword()) :: {:ok, tamper_report()} | {:error, term()}
  def verify_all(opts \\ []) do
    verbose = Keyword.get(opts, :verbose, false)

    start_time = System.monotonic_time(:millisecond)

    try do
      # Load contract digest
      contract_digest = load_contract_digest()

      # Get all protected files
      protected_files = list_protected_files()

      # Verify each file
      results =
        Enum.map(protected_files, fn file ->
          verify_file_against_digest(file, contract_digest, verbose)
        end)

      # Check evidence integrity
      evidence_integrity = verify_evidence_integrity()

      # Calculate counts
      verified = Enum.count(results, &(&1.status == :verified))
      tampered = Enum.count(results, &(&1.status == :tampered))
      missing = Enum.count(results, &(&1.status == :missing))
      new_files = Enum.count(results, &(&1.status == :new))

      # Determine overall status
      status =
        cond do
          tampered > 0 -> :tampered
          missing > 0 -> :tampered
          !evidence_integrity -> :tampered
          true -> :clean
        end

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      report = %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        status: status,
        verified_files: verified,
        tampered_files: tampered,
        missing_files: missing,
        new_files: new_files,
        results: results,
        contract_digest: contract_digest && contract_digest.digest,
        evidence_integrity: evidence_integrity,
        duration_ms: duration
      }

      # Log tampering if detected
      if status == :tampered do
        log_tampering_alert(report)
      end

      {:ok, report}
    rescue
      e ->
        {:error, {:verification_failed, Exception.message(e)}}
    end
  end

  @doc """
  Verify a specific file against the contract digest.
  """
  @spec verify_file(String.t(), keyword()) :: {:ok, verification_result()} | {:error, term()}
  def verify_file(file_path, opts \\ []) do
    verbose = Keyword.get(opts, :verbose, false)
    contract_digest = load_contract_digest()

    try do
      result = verify_file_against_digest(file_path, contract_digest, verbose)
      {:ok, result}
    rescue
      e ->
        {:error, {:verification_failed, Exception.message(e)}}
    end
  end

  @doc """
  Generate a new contract digest from current protected files.

  This should be run after authorized changes to update the baseline.
  """
  @spec generate_digest(keyword()) :: {:ok, map()} | {:error, term()}
  def generate_digest(opts \\ []) do
    force = Keyword.get(opts, :force, false)

    # Check if digest exists and force not specified
    if File.exists?(@contract_digest_file) && !force do
      {:error, :digest_exists}
    else
      try do
        protected_files = list_protected_files()

        # Generate hashes for all files
        file_hashes =
          protected_files
          |> Enum.map(fn file ->
            hash = compute_file_hash(file)
            {file, hash}
          end)
          |> Map.new()

        # Compute master digest
        master_digest = compute_master_digest(file_hashes)

        digest = %{
          version: "1.0.0",
          generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
          digest: master_digest,
          file_count: length(protected_files),
          files: file_hashes,
          metadata: %{
            generator: "Prismatic.AIAD.TamperGuard",
            protected_paths: @protected_paths,
            critical_files: @critical_files
          }
        }

        # Ensure directory exists
        File.mkdir_p!(Path.dirname(@contract_digest_file))

        # Write digest file
        File.write!(@contract_digest_file, Jason.encode!(digest, pretty: true))

        Logger.info("Contract digest generated: #{master_digest}")

        {:ok, digest}
      rescue
        e ->
          {:error, {:generation_failed, Exception.message(e)}}
      end
    end
  end

  @doc """
  Detect tampering in protected files.

  Returns :clean if no tampering detected, or list of tampered files.
  """
  @spec detect_tampering(keyword()) :: {:ok, :clean} | {:error, {:tampered, [String.t()]}}
  def detect_tampering(opts \\ []) do
    case verify_all(opts) do
      {:ok, %{status: :clean}} ->
        {:ok, :clean}

      {:ok, %{status: :tampered, results: results}} ->
        tampered_files =
          results
          |> Enum.filter(&(&1.status in [:tampered, :missing]))
          |> Enum.map(& &1.file)

        {:error, {:tampered, tampered_files}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get list of all protected paths.
  """
  @spec protected_paths() :: [String.t()]
  def protected_paths, do: @protected_paths

  @doc """
  Get list of critical files (L3 protection).
  """
  @spec critical_files() :: [String.t()]
  def critical_files, do: @critical_files

  @doc """
  Check if a file is protected.
  """
  @spec protected?(String.t()) :: boolean()
  def protected?(file_path) do
    Enum.any?(@protected_paths, fn pattern ->
      String.starts_with?(file_path, pattern)
    end)
  end

  @doc """
  Check if a file is critical (L3 protection).
  """
  @spec critical?(String.t()) :: boolean()
  def critical?(file_path) do
    Enum.any?(@critical_files, fn pattern ->
      String.starts_with?(file_path, pattern)
    end)
  end

  @doc """
  Record evidence for audit trail.
  """
  @spec record_evidence(map()) :: :ok | {:error, term()}
  def record_evidence(event) do
    try do
      evidence = load_evidence()

      new_entry = %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        event: event,
        user: System.get_env("USER", "unknown"),
        git_branch: get_git_branch(),
        ci_job: System.get_env("CI_JOB_ID")
      }

      updated_evidence = %{
        evidence
        | entries: [new_entry | evidence.entries] |> Enum.take(1000),
          last_updated: new_entry.timestamp
      }

      # Recompute integrity hash
      integrity_hash = compute_evidence_integrity(updated_evidence.entries)
      updated_evidence = Map.put(updated_evidence, :integrity_hash, integrity_hash)

      File.mkdir_p!(Path.dirname(@evidence_file))
      File.write!(@evidence_file, Jason.encode!(updated_evidence, pretty: true))

      :ok
    rescue
      e ->
        Logger.error("Failed to record evidence: #{Exception.message(e)}")
        {:error, {:evidence_failed, Exception.message(e)}}
    end
  end

  @doc """
  Verify evidence integrity.
  """
  @spec verify_evidence_integrity() :: boolean()
  def verify_evidence_integrity do
    case load_evidence() do
      %{entries: entries, integrity_hash: stored_hash} ->
        computed_hash = compute_evidence_integrity(entries)
        computed_hash == stored_hash

      _ ->
        true
    end
  end

  @doc """
  Run pre-commit check for protected files.
  """
  @spec pre_commit_check() :: {:ok, :allowed} | {:error, {:blocked, [String.t()]}}
  def pre_commit_check do
    # Get staged files
    {output, 0} = System.cmd("git", ["diff", "--cached", "--name-only"])

    staged_files =
      output
      |> String.split("\n", trim: true)
      |> Enum.filter(&protected?/1)

    if Enum.empty?(staged_files) do
      {:ok, :allowed}
    else
      # Check if any are critical
      critical_changes = Enum.filter(staged_files, &critical?/1)

      if !Enum.empty?(critical_changes) do
        # Record evidence of critical change attempt
        record_evidence(%{
          type: :critical_change_attempt,
          files: critical_changes,
          action: :staged
        })

        {:error, {:blocked, critical_changes}}
      else
        # Non-critical protected files - allow with audit
        record_evidence(%{
          type: :protected_change,
          files: staged_files,
          action: :staged
        })

        {:ok, :allowed}
      end
    end
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  # Files to exclude from verification (meta files that would cause infinite recursion)
  @excluded_files [
    ".aiad/tamper_guard/contract_digest.json",
    ".aiad/tamper_guard/evidence.json",
    ".aiad/tamper_guard/evidence.jsonl"
  ]

  defp list_protected_files do
    # Use GitTrees O(1) indexed lookup instead of Path.wildcard O(n) traversal
    # Note: GitTrees.list_files always returns {:ok, _} due to internal fallback
    @protected_paths
    |> Enum.flat_map(fn pattern ->
      cond do
        String.ends_with?(pattern, "/") ->
          # Directory pattern - use GitTrees for O(1) performance
          {:ok, files} = GitTrees.list_files(pattern)
          Enum.filter(files, &File.regular?/1)

        String.contains?(pattern, ".") && !String.ends_with?(pattern, "/") ->
          # Glob pattern for files - use GitTrees for O(1) performance
          {:ok, files} = GitTrees.list_files(Path.dirname(pattern))
          ext = Path.extname(pattern)
          files |> Enum.filter(&(String.ends_with?(&1, ext) and File.regular?(&1)))

        true ->
          # Exact file
          if File.exists?(pattern), do: [pattern], else: []
      end
    end)
    |> Enum.reject(fn file -> file in @excluded_files end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp verify_file_against_digest(file_path, contract_digest, _verbose) do
    cond do
      !File.exists?(file_path) ->
        %{
          file: file_path,
          status: :missing,
          expected_hash: get_in(contract_digest, [:files, Access.key(file_path)]),
          actual_hash: nil,
          message: "File is missing"
        }

      is_nil(contract_digest) || is_nil(contract_digest.files[file_path]) ->
        %{
          file: file_path,
          status: :new,
          expected_hash: nil,
          actual_hash: compute_file_hash(file_path),
          message: "New file not in contract digest"
        }

      true ->
        expected = contract_digest.files[file_path]
        actual = compute_file_hash(file_path)

        if expected == actual do
          %{
            file: file_path,
            status: :verified,
            expected_hash: expected,
            actual_hash: actual,
            message: "File integrity verified"
          }
        else
          %{
            file: file_path,
            status: :tampered,
            expected_hash: expected,
            actual_hash: actual,
            message: "FILE TAMPERED - Hash mismatch detected"
          }
        end
    end
  end

  defp compute_file_hash(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        :crypto.hash(:sha256, content)
        |> Base.encode16(case: :lower)

      {:error, _} ->
        nil
    end
  end

  defp compute_master_digest(file_hashes) do
    file_hashes
    |> Enum.sort_by(fn {file, _hash} -> file end)
    |> Enum.map(fn {file, hash} -> "#{file}:#{hash}" end)
    |> Enum.join("\n")
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp compute_evidence_integrity(entries) do
    entries
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp load_contract_digest do
    case File.read(@contract_digest_file) do
      {:ok, content} ->
        # Decode with atoms for main keys, but keep file paths as strings
        decoded = Jason.decode!(content)

        %{
          version: decoded["version"],
          generated_at: decoded["generated_at"],
          digest: decoded["digest"],
          file_count: decoded["file_count"],
          files: decoded["files"] || %{},
          metadata: decoded["metadata"]
        }

      {:error, _} ->
        nil
    end
  end

  defp load_evidence do
    case File.read(@evidence_file) do
      {:ok, content} ->
        Jason.decode!(content, keys: :atoms)

      {:error, _} ->
        %{
          version: "1.0.0",
          entries: [],
          integrity_hash: nil,
          last_updated: nil
        }
    end
  end

  defp log_tampering_alert(report) do
    tampered_files =
      report.results
      |> Enum.filter(&(&1.status == :tampered))
      |> Enum.map(& &1.file)

    critical_tampered = Enum.filter(tampered_files, &critical?/1)

    if !Enum.empty?(critical_tampered) do
      Logger.error("""
      ========================================
      AIAD SIX SIGMA PSYCHO MODE ALERT
      CRITICAL TAMPERING DETECTED
      ========================================

      Critical files tampered:
      #{Enum.map(critical_tampered, &("  - " <> &1)) |> Enum.join("\n")}

      This is a SECURITY INCIDENT.
      Audit trail has been recorded.
      ========================================
      """)
    else
      Logger.warning("""
      AIAD TAMPER GUARD: Protected file modification detected

      Files: #{length(tampered_files)}
      #{Enum.map(tampered_files, &("  - " <> &1)) |> Enum.join("\n")}
      """)
    end

    # Record evidence
    record_evidence(%{
      type: :tampering_detected,
      files: tampered_files,
      critical: critical_tampered,
      report_digest: report.contract_digest
    })
  end

  defp get_git_branch do
    case System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"], stderr_to_stdout: true) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end
end
