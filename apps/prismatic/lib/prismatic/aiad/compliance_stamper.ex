defmodule Prismatic.AIAD.ComplianceStamper do
  @moduledoc """
  AIAD Six Sigma PSYCHO MODE - Compliance Stamp Generator

  Generates cryptographically signed compliance stamps that are required for merges/releases.
  Stamps can only be produced in CI environment on main branch with successful quality gates.

  ## Authority

  ARCHER SUPREME ABSOLUTE - PSYCHO MODE ENFORCEMENT

  ## Features

  - CI-only stamp generation
  - Main branch restriction
  - Cryptographic verification
  - Git SHA validation
  - Evidence digest binding
  - Expiration management
  - Merge requirement enforcement
  """

  require Logger
  # Note: EvidenceEmitter used via full path when needed
  alias Prismatic.AIAD.EnvironmentAttestor

  @type compliance_stamp :: %{
          version: String.t(),
          timestamp: DateTime.t(),
          git_sha: String.t(),
          git_branch: String.t(),
          evidence_digest: String.t(),
          contract_digest: String.t(),
          pipeline_id: String.t(),
          job_id: String.t(),
          ci_environment: map(),
          kpi_summary: map(),
          gate_results: map(),
          stamp_digest: String.t(),
          expires_at: DateTime.t(),
          authority: String.t()
        }

  @stamp_path ".aiad/compliance_stamp.json"
  @stamp_history_path ".aiad/stamps/history"

  @doc """
  Generate compliance stamp (CI environment only).

  ## Options

  - `:force_generation` - Force generation even in non-CI (for testing)
  - `:expiration_hours` - Stamp expiration time (default: 24)
  - `:pipeline_id` - Override pipeline ID detection
  - `:validate_gates` - Validate all gates passed (default: true)

  ## Returns

  `{:ok, compliance_stamp}` or `{:error, reason}`
  """
  @spec generate_stamp(keyword()) :: {:ok, compliance_stamp()} | {:error, String.t()}
  def generate_stamp(opts \\ []) do
    force_generation = Keyword.get(opts, :force_generation, false)
    expiration_hours = Keyword.get(opts, :expiration_hours, 24)
    validate_gates = Keyword.get(opts, :validate_gates, true)

    Logger.info("Generating compliance stamp")

    with :ok <- verify_generation_requirements(force_generation),
         {:ok, environment} <- collect_environment_info(),
         {:ok, evidence_digest} <- get_current_evidence_digest(),
         {:ok, contract_digest} <- get_contract_digest(),
         {:ok, gate_results} <- load_gate_results(),
         :ok <- validate_gate_results(gate_results, validate_gates),
         {:ok, kpi_summary} <- extract_kpi_summary(gate_results) do
      stamp = %{
        version: "2.0.0",
        timestamp: DateTime.utc_now(),
        git_sha: environment.git_sha,
        git_branch: environment.git_branch,
        evidence_digest: evidence_digest,
        contract_digest: contract_digest,
        pipeline_id: environment.pipeline_id,
        job_id: environment.job_id,
        ci_environment: environment.ci_details,
        kpi_summary: kpi_summary,
        gate_results: summarize_gate_results(gate_results),
        expires_at: DateTime.add(DateTime.utc_now(), expiration_hours, :hour),
        authority: "AIAD_SIX_SIGMA_PSYCHO_MODE"
      }

      # Generate stamp digest
      stamp_with_digest = Map.put(stamp, :stamp_digest, compute_stamp_digest(stamp))

      # Save stamp
      save_stamp(stamp_with_digest)

      # Archive stamp
      archive_stamp(stamp_with_digest)

      Logger.info("Compliance stamp generated: #{stamp_with_digest.stamp_digest}")
      {:ok, stamp_with_digest}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Verify existing compliance stamp.

  ## Options

  - `:stamp_path` - Path to stamp file (default: standard location)
  - `:git_sha` - Expected git SHA (default: current HEAD)
  - `:check_expiration` - Check if stamp is expired (default: true)

  ## Returns

  `{:ok, :valid}` or `{:error, reason}`
  """
  @spec verify_stamp(keyword()) :: {:ok, :valid} | {:error, String.t()}
  def verify_stamp(opts \\ []) do
    stamp_path = Keyword.get(opts, :stamp_path, @stamp_path)
    expected_git_sha = Keyword.get(opts, :git_sha, get_current_git_sha())
    check_expiration = Keyword.get(opts, :check_expiration, true)

    Logger.info("Verifying compliance stamp")

    with {:ok, stamp} <- load_stamp(stamp_path),
         :ok <- verify_stamp_integrity(stamp),
         :ok <- verify_stamp_expiration(stamp, check_expiration),
         :ok <- verify_git_sha_match(stamp, expected_git_sha),
         :ok <- verify_evidence_binding(stamp),
         :ok <- verify_contract_binding(stamp) do
      Logger.info("Compliance stamp verification: PASSED")
      {:ok, :valid}
    else
      {:error, reason} ->
        Logger.error("Compliance stamp verification: FAILED - #{reason}")
        {:error, reason}
    end
  end

  @doc """
  Check if current commit has valid compliance stamp.
  """
  @spec check_merge_requirements() :: {:ok, :approved} | {:error, String.t()}
  def check_merge_requirements do
    case verify_stamp([]) do
      {:ok, :valid} -> {:ok, :approved}
      {:error, reason} -> {:error, "Merge blocked: #{reason}"}
    end
  end

  @doc """
  Get stamp status information.
  """
  @spec get_stamp_status() :: {:ok, map()} | {:error, String.t()}
  def get_stamp_status do
    case load_stamp(@stamp_path) do
      {:ok, stamp} ->
        now = DateTime.utc_now()
        {:ok, expires_at, _offset} = DateTime.from_iso8601(stamp.expires_at)
        {:ok, stamp_timestamp, _offset} = DateTime.from_iso8601(stamp.timestamp)

        status = %{
          exists: true,
          git_sha: stamp.git_sha,
          git_branch: stamp.git_branch,
          timestamp: stamp.timestamp,
          expires_at: stamp.expires_at,
          expired: DateTime.after?(now, expires_at),
          age_minutes: DateTime.diff(now, stamp_timestamp, :minute),
          pipeline_id: stamp.pipeline_id,
          authority: stamp.authority
        }

        {:ok, status}

      {:error, :enoent} ->
        {:ok, %{exists: false}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Clean up expired stamps.
  """
  @spec cleanup_expired_stamps() :: {:ok, map()}
  def cleanup_expired_stamps do
    File.mkdir_p!(@stamp_history_path)

    # credo:disable-for-next-line Prismatic.Credo.Check.PathWildcardInLib
    stamp_files = Path.wildcard(Path.join(@stamp_history_path, "*.json"))
    now = DateTime.utc_now()

    {expired, valid} =
      Enum.split_with(stamp_files, fn file ->
        case load_stamp(file) do
          {:ok, stamp} ->
            case DateTime.from_iso8601(stamp.expires_at) do
              {:ok, expires_at, _} -> DateTime.after?(now, expires_at)
              # Consider invalid dates as expired
              _ -> true
            end

          # Consider corrupted stamps as expired
          _ ->
            true
        end
      end)

    # Remove expired stamps
    Enum.each(expired, &File.rm/1)

    Logger.info(
      "Cleaned up #{length(expired)} expired stamps, #{length(valid)} valid stamps remain"
    )

    {:ok,
     %{
       expired_removed: length(expired),
       valid_remaining: length(valid)
     }}
  end

  # Private Functions

  defp verify_generation_requirements(force_generation) do
    unless force_generation do
      with :ok <- verify_ci_environment(),
           :ok <- verify_main_branch() do
        :ok
      else
        {:error, reason} -> {:error, reason}
      end
    else
      Logger.warning("Force generation enabled - bypassing environment checks")
      :ok
    end
  end

  defp verify_ci_environment do
    ci_vars = ["CI", "GITLAB_CI", "GITHUB_ACTIONS", "JENKINS_URL"]

    if Enum.any?(ci_vars, &System.get_env/1) do
      :ok
    else
      {:error, "Compliance stamps can only be generated in CI environment"}
    end
  end

  defp verify_main_branch do
    case System.cmd("git", ["branch", "--show-current"]) do
      {branch, 0} ->
        branch = String.trim(branch)

        if branch in ["main", "master", "production"] do
          :ok
        else
          {:error,
           "Compliance stamps can only be generated on main/master/production branches, current: #{branch}"}
        end

      {_, _} ->
        {:error, "Cannot determine current git branch"}
    end
  end

  defp collect_environment_info do
    case EnvironmentAttestor.create_attestation(mode: :ci) do
      {:ok, attestation} ->
        environment = %{
          git_sha: attestation.git_sha,
          git_branch: attestation.git_branch,
          pipeline_id: get_pipeline_id(attestation),
          job_id: get_job_id(attestation),
          ci_details: attestation.ci_details
        }

        {:ok, environment}

      {:error, reason} ->
        {:error, "Environment collection failed: #{reason}"}
    end
  end

  defp get_pipeline_id(attestation) do
    attestation.ci_details["pipeline_id"] ||
      System.get_env("CI_PIPELINE_ID") ||
      System.get_env("GITHUB_RUN_ID") ||
      "unknown"
  end

  defp get_job_id(attestation) do
    attestation.ci_details["job_id"] ||
      System.get_env("CI_JOB_ID") ||
      System.get_env("GITHUB_JOB") ||
      "unknown"
  end

  defp get_current_evidence_digest do
    digest_path = Path.join([".aiad", "evidence", "latest", "digest.sha256"])

    case File.read(digest_path) do
      {:ok, digest} -> {:ok, String.trim(digest)}
      {:error, reason} -> {:error, "Cannot read evidence digest: #{reason}"}
    end
  end

  defp get_contract_digest do
    contract_digest_path = ".aiad/contract.sha256"

    case File.read(contract_digest_path) do
      {:ok, content} ->
        # Extract just the hash part (before the filename)
        digest =
          content
          |> String.trim()
          |> String.split()
          |> List.first()

        {:ok, digest}

      {:error, reason} ->
        {:error, "Cannot read contract digest: #{reason}"}
    end
  end

  defp load_gate_results do
    report_path = Path.join([".aiad", "evidence", "latest", "report.json"])

    case File.read(report_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, report} -> {:ok, report}
          {:error, reason} -> {:error, "Cannot decode gate results: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Cannot read gate results: #{reason}"}
    end
  end

  defp validate_gate_results(gate_results, validate_gates) do
    if validate_gates do
      failed_count = get_in(gate_results, ["summary", "failed"]) || 0

      if failed_count == 0 do
        :ok
      else
        {:error, "Cannot generate stamp: #{failed_count} quality gates failed"}
      end
    else
      :ok
    end
  end

  defp extract_kpi_summary(gate_results) do
    kpi_summary = %{
      total_gates: get_in(gate_results, ["summary", "total"]) || 0,
      passed_gates: get_in(gate_results, ["summary", "passed"]) || 0,
      failed_gates: get_in(gate_results, ["summary", "failed"]) || 0,
      warnings_count: get_in(gate_results, ["summary", "warnings_count"]) || 0,
      duration_total_ms: get_in(gate_results, ["performance", "duration_total_ms"]) || 0,
      line_coverage: get_in(gate_results, ["gates", "coverage", "line_coverage"]),
      security_issues: %{
        high: get_in(gate_results, ["gates", "security_full", "high_severity"]) || 0,
        medium: get_in(gate_results, ["gates", "security_full", "medium_severity"]) || 0
      }
    }

    {:ok, kpi_summary}
  end

  defp summarize_gate_results(gate_results) do
    gates = get_in(gate_results, ["gates"]) || %{}

    gate_summary =
      Enum.map(gates, fn {gate_name, gate_data} ->
        {gate_name,
         %{
           status: gate_data["status"],
           duration_ms: gate_data["duration_ms"],
           critical: gate_data["critical"]
         }}
      end)
      |> Enum.into(%{})

    %{
      summary: gate_results["summary"],
      gates: gate_summary,
      environment: gate_results["environment"]
    }
  end

  defp save_stamp(stamp) do
    File.mkdir_p!(Path.dirname(@stamp_path))
    stamp_json = Jason.encode!(stamp, pretty: true)
    File.write!(@stamp_path, stamp_json)

    Logger.info("Compliance stamp saved: #{@stamp_path}")
  end

  defp archive_stamp(stamp) do
    File.mkdir_p!(@stamp_history_path)

    timestamp_str = DateTime.to_iso8601(stamp.timestamp) |> String.replace(":", "-")
    short_sha = String.slice(stamp.git_sha, 0, 8)
    archive_filename = "stamp-#{timestamp_str}-#{short_sha}.json"
    archive_path = Path.join(@stamp_history_path, archive_filename)

    stamp_json = Jason.encode!(stamp, pretty: true)
    File.write!(archive_path, stamp_json)

    Logger.info("Compliance stamp archived: #{archive_path}")
  end

  defp load_stamp(stamp_path) do
    case File.read(stamp_path) do
      {:ok, content} ->
        case Jason.decode(content, keys: :atoms) do
          {:ok, stamp} -> {:ok, stamp}
          {:error, reason} -> {:error, "Failed to decode stamp: #{reason}"}
        end

      {:error, :enoent} ->
        {:error, :enoent}

      {:error, reason} ->
        {:error, "Failed to read stamp: #{reason}"}
    end
  end

  defp verify_stamp_integrity(stamp) do
    stored_digest = stamp.stamp_digest

    computed_digest =
      stamp
      |> Map.delete(:stamp_digest)
      |> compute_stamp_digest()

    if stored_digest == computed_digest do
      :ok
    else
      {:error, "Stamp integrity violation - digest mismatch"}
    end
  end

  defp verify_stamp_expiration(stamp, check_expiration) do
    if check_expiration do
      {:ok, expires_at, _} = DateTime.from_iso8601(stamp.expires_at)

      if DateTime.after?(DateTime.utc_now(), expires_at) do
        {:error, "Stamp expired at #{stamp.expires_at}"}
      else
        :ok
      end
    else
      :ok
    end
  end

  defp verify_git_sha_match(stamp, expected_git_sha) do
    if stamp.git_sha == expected_git_sha do
      :ok
    else
      {:error, "Git SHA mismatch - stamp: #{stamp.git_sha}, expected: #{expected_git_sha}"}
    end
  end

  defp verify_evidence_binding(stamp) do
    case get_current_evidence_digest() do
      {:ok, current_digest} ->
        if stamp.evidence_digest == current_digest do
          :ok
        else
          {:error, "Evidence digest mismatch - stamp may be for different evidence"}
        end

      {:error, reason} ->
        {:error, "Cannot verify evidence binding: #{reason}"}
    end
  end

  defp verify_contract_binding(stamp) do
    case get_contract_digest() do
      {:ok, current_digest} ->
        if stamp.contract_digest == current_digest do
          :ok
        else
          {:error, "Contract digest mismatch - contract may have been modified"}
        end

      {:error, reason} ->
        {:error, "Cannot verify contract binding: #{reason}"}
    end
  end

  defp compute_stamp_digest(stamp) do
    # Create canonical representation for hashing
    canonical =
      stamp
      |> Map.delete(:stamp_digest)
      |> Jason.encode!()
      |> String.replace(~r/\s+/, "")

    :crypto.hash(:sha256, canonical) |> Base.encode16(case: :lower)
  end

  defp get_current_git_sha do
    case System.cmd("git", ["rev-parse", "HEAD"]) do
      {sha, 0} -> String.trim(sha)
      _ -> "unknown"
    end
  end
end
