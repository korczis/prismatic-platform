defmodule Prismatic.AIAD.Quality.EvidenceGenerator do
  @moduledoc """
  Tamper-evident Evidence Bundle Generator for Mycelial Quality Organism

  Generates cryptographically secured evidence bundles with hash chains
  and immutable audit trails for quality gate execution.

  ## Evidence Bundle Structure

      .aiad/quality/evidence/
      ├── latest/                    # Symlink to most recent
      └── history/
          └── <timestamp>-<sha>/
              ├── report.json        # Structured results
              ├── report.md          # Human-readable summary
              ├── env.json           # Environment attestation
              ├── contract.sha256    # Contract digest (embedded)
              ├── digests.sha256     # Bundle digest manifest
              ├── chain.json         # Hash chain to previous baseline
              ├── taint.flag         # Taint indicator (if present)
              └── incidents/         # Individual incident records
                  ├── <incident-id>.json
                  └── ...

  ## Digest Algorithm

  Uses SHA-256 for all cryptographic operations:
  - File digests: SHA-256 of file content
  - Bundle digest: SHA-256 of concatenated file digests
  - Chain digest: SHA-256 of (previous_chain + current_bundle)

  ## Tamper Evidence

  - All files are read-only after generation
  - Digests are computed and verified
  - Hash chain links to previous evidence
  - Contract integrity is embedded
  """

  alias Prismatic.AIAD.Quality.DigestCalculator

  @evidence_base_dir ".aiad/quality/evidence"
  @digest_algorithm :sha256

  def create_evidence_bundle(evidence_data) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
    git_sha = get_git_sha() |> String.slice(0, 8)
    bundle_id = "#{timestamp}-#{git_sha}"
    bundle_dir = Path.join([@evidence_base_dir, "history", bundle_id])

    # Ensure directory exists
    File.mkdir_p!(bundle_dir)
    File.mkdir_p!(Path.join(bundle_dir, "incidents"))

    # Generate all evidence files
    create_report_json(bundle_dir, evidence_data)
    create_report_md(bundle_dir, evidence_data)
    create_env_json(bundle_dir, evidence_data.execution_context.environment)
    create_contract_digest(bundle_dir, evidence_data.contract)
    create_incident_files(bundle_dir, evidence_data.incidents)

    # Create taint flag if tainted
    if evidence_data.execution_context.taint_status != :clean do
      create_taint_flag(bundle_dir, evidence_data.execution_context.taint_status)
    end

    # Create hash chain
    create_hash_chain(bundle_dir, evidence_data)

    # Generate bundle digests
    create_bundle_digests(bundle_dir)

    # Update latest symlink
    update_latest_symlink(bundle_dir)

    # Make bundle immutable
    make_bundle_immutable(bundle_dir)

    bundle_dir
  end

  defp create_report_json(bundle_dir, evidence_data) do
    report_path = Path.join(bundle_dir, "report.json")

    report = %{
      run_id: evidence_data.run_id,
      timestamp: DateTime.utc_now(),
      execution_context: evidence_data.execution_context,
      contract_version: evidence_data.contract.version,
      gates: format_gates_for_json(evidence_data.gate_results),
      summary: evidence_data.summary,
      weak_signals: evidence_data.weak_signals,
      stress_analysis: evidence_data.stress_analysis,
      incidents: format_incidents_for_json(evidence_data.incidents),
      explainability: evidence_data.explainability,
      metadata: %{
        generator_version: "1.0.0",
        digest_algorithm: @digest_algorithm,
        evidence_schema_version: "1.0.0"
      }
    }

    json_content = Jason.encode!(report, pretty: true)
    File.write!(report_path, json_content)

    report_path
  end

  defp create_report_md(bundle_dir, evidence_data) do
    report_path = Path.join(bundle_dir, "report.md")

    content = """
    # 🧬 Mycelial Quality Organism - Evidence Report

    **Run ID**: #{evidence_data.run_id}
    **Timestamp**: #{DateTime.utc_now()}
    **Mode**: #{evidence_data.execution_context.mode}
    **Git SHA**: #{evidence_data.execution_context.git_sha}
    **Branch**: #{evidence_data.execution_context.git_branch}

    ## 📊 Summary

    - **Total Gates**: #{evidence_data.summary.total_gates}
    - **Passed**: #{evidence_data.summary.passed}
    - **Failed**: #{evidence_data.summary.failed}
    - **Success Rate**: #{Float.round(evidence_data.summary.success_rate * 100, 1)}%
    - **Duration**: #{evidence_data.summary.total_duration_ms}ms

    ## 🎯 Gate Results

    #{format_gates_for_markdown(evidence_data.gate_results)}

    ## 🚨 Incidents

    #{format_incidents_for_markdown(evidence_data.incidents)}

    ## 📈 Weak Signals

    #{format_weak_signals_for_markdown(evidence_data.weak_signals)}

    ## 🔍 Environment

    - **Elixir**: #{evidence_data.execution_context.environment.elixir_version}
    - **OTP**: #{evidence_data.execution_context.environment.otp_release}
    - **MIX_ENV**: #{evidence_data.execution_context.environment.mix_env}
    - **Host**: #{evidence_data.execution_context.environment.hostname}
    - **User**: #{evidence_data.execution_context.environment.user}

    #{if evidence_data.execution_context.taint_status != :clean do
      "## ⚠️ TAINT DETECTED\n\nThis run was tainted due to: #{evidence_data.execution_context.taint_status}"
    else
      "## ✅ Clean Execution\n\nNo taint detected."
    end}

    ---
    *Generated by Mycelial Quality Organism v1.0.0*
    """

    File.write!(report_path, content)
    report_path
  end

  defp create_env_json(bundle_dir, environment) do
    env_path = Path.join(bundle_dir, "env.json")
    json_content = Jason.encode!(environment, pretty: true)
    File.write!(env_path, json_content)
    env_path
  end

  defp create_contract_digest(bundle_dir, contract) do
    digest_path = Path.join(bundle_dir, "contract.sha256")

    # Read the actual contract file to embed its digest
    contract_content = File.read!(".aiad/quality/contract.yml")
    contract_digest = DigestCalculator.calculate_digest(contract_content, @digest_algorithm)

    File.write!(digest_path, "#{contract_digest}  contract.yml\n")
    digest_path
  end

  defp create_incident_files(bundle_dir, incidents) do
    incidents_dir = Path.join(bundle_dir, "incidents")

    Enum.each(incidents, fn incident ->
      incident_id = generate_incident_id(incident)
      incident_path = Path.join(incidents_dir, "#{incident_id}.json")

      incident_content = Jason.encode!(incident, pretty: true)
      File.write!(incident_path, incident_content)
    end)
  end

  defp create_taint_flag(bundle_dir, taint_reason) do
    taint_path = Path.join(bundle_dir, "taint.flag")

    taint_data = %{
      tainted: true,
      reason: taint_reason,
      timestamp: DateTime.utc_now(),
      warning: "This evidence bundle is TAINTED and may not be trusted for CI/Release decisions"
    }

    File.write!(taint_path, Jason.encode!(taint_data, pretty: true))
    taint_path
  end

  defp create_hash_chain(bundle_dir, evidence_data) do
    chain_path = Path.join(bundle_dir, "chain.json")

    # Get previous chain hash
    previous_chain_hash = get_previous_chain_hash()

    # Calculate current bundle pre-hash (before digests.sha256 is created)
    current_bundle_hash = calculate_bundle_pre_hash(bundle_dir)

    # Create chain link
    chain_link = %{
      previous_hash: previous_chain_hash,
      current_hash: current_bundle_hash,
      run_id: evidence_data.run_id,
      timestamp: DateTime.utc_now(),
      git_sha: evidence_data.execution_context.git_sha
    }

    # Calculate chain hash
    chain_content = Jason.encode!(chain_link)
    chain_hash = DigestCalculator.calculate_digest(chain_content, @digest_algorithm)

    chain_data = Map.put(chain_link, :chain_hash, chain_hash)

    File.write!(chain_path, Jason.encode!(chain_data, pretty: true))
    chain_path
  end

  defp create_bundle_digests(bundle_dir) do
    digests_path = Path.join(bundle_dir, "digests.sha256")

    # Calculate digest for each file in bundle
    files = [
      "report.json",
      "report.md",
      "env.json",
      "contract.sha256",
      "chain.json"
    ]

    # Include taint.flag if it exists
    files =
      if File.exists?(Path.join(bundle_dir, "taint.flag")) do
        ["taint.flag" | files]
      else
        files
      end

    # Include all incident files
    incidents_dir = Path.join(bundle_dir, "incidents")

    incident_files =
      if File.exists?(incidents_dir) do
        File.ls!(incidents_dir)
        |> Enum.map(&Path.join("incidents", &1))
      else
        []
      end

    all_files = files ++ incident_files

    # Calculate digests
    digest_lines =
      Enum.map(all_files, fn file ->
        file_path = Path.join(bundle_dir, file)
        content = File.read!(file_path)
        digest = DigestCalculator.calculate_digest(content, @digest_algorithm)
        "#{digest}  #{file}"
      end)

    # Add bundle manifest digest (digest of all digests)
    manifest_content = Enum.join(digest_lines, "\n")
    manifest_digest = DigestCalculator.calculate_digest(manifest_content, @digest_algorithm)
    digest_lines = ["#{manifest_digest}  MANIFEST" | digest_lines]

    File.write!(digests_path, Enum.join(digest_lines, "\n") <> "\n")
    digests_path
  end

  defp update_latest_symlink(bundle_dir) do
    latest_link = Path.join(@evidence_base_dir, "latest")

    # Remove existing symlink if it exists
    if File.exists?(latest_link) do
      File.rm!(latest_link)
    end

    # Create new symlink
    bundle_name = Path.basename(bundle_dir)
    relative_target = Path.join("history", bundle_name)
    File.ln_s!(relative_target, latest_link)

    latest_link
  end

  defp make_bundle_immutable(bundle_dir) do
    # Make all files read-only
    bundle_dir
    |> Path.join("**")
    |> Path.wildcard()
    |> Enum.filter(&File.regular?/1)
    |> Enum.each(fn file ->
      File.chmod!(file, 0o444)  # Read-only for owner, group, others
    end)

    :ok
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp get_git_sha do
    {sha, 0} = System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true)
    String.trim(sha)
  end

  defp get_previous_chain_hash do
    latest_link = Path.join(@evidence_base_dir, "latest")

    if File.exists?(latest_link) do
      chain_path = Path.join([latest_link, "chain.json"])

      if File.exists?(chain_path) do
        chain_content = File.read!(chain_path)
        chain_data = Jason.decode!(chain_content)
        chain_data["chain_hash"]
      else
        nil
      end
    else
      nil
    end
  end

  defp calculate_bundle_pre_hash(bundle_dir) do
    # Calculate hash of all files except digests.sha256
    files = [
      "report.json",
      "report.md",
      "env.json",
      "contract.sha256",
      "chain.json"
    ]

    content_concatenated =
      Enum.map(files, fn file ->
        file_path = Path.join(bundle_dir, file)

        if File.exists?(file_path) do
          File.read!(file_path)
        else
          ""
        end
      end)
      |> Enum.join("")

    DigestCalculator.calculate_digest(content_concatenated, @digest_algorithm)
  end

  defp generate_incident_id(incident) do
    incident_content = Jason.encode!(incident)
    DigestCalculator.calculate_digest(incident_content, @digest_algorithm)
    |> String.slice(0, 16)
  end

  defp format_gates_for_json(gate_results) do
    Enum.map(gate_results, fn result ->
      %{
        name: result.gate_name,
        passed: result.passed?,
        duration_ms: result.duration_ms,
        violations: result[:violations] || [],
        error: result[:error]
      }
    end)
  end

  defp format_incidents_for_json(incidents) do
    Enum.map(incidents, fn incident ->
      %{
        id: generate_incident_id(incident),
        type: incident.type,
        timestamp: incident.timestamp,
        details: incident.details,
        suggested_actions: incident[:suggested_actions] || []
      }
    end)
  end

  defp format_gates_for_markdown(gate_results) do
    if Enum.empty?(gate_results) do
      "*No gates executed*"
    else
      gate_results
      |> Enum.map(fn result ->
        status = if result.passed?, do: "✅ PASS", else: "❌ FAIL"
        "- **#{result.gate_name}**: #{status} (#{result.duration_ms}ms)"
      end)
      |> Enum.join("\n")
    end
  end

  defp format_incidents_for_markdown(incidents) do
    if Enum.empty?(incidents) do
      "*No incidents*"
    else
      incidents
      |> Enum.map(fn incident ->
        "- **#{incident.type}** at #{incident.timestamp}: #{inspect(incident.details)}"
      end)
      |> Enum.join("\n")
    end
  end

  defp format_weak_signals_for_markdown(weak_signals) do
    if Enum.empty?(weak_signals) do
      "*No weak signals detected*"
    else
      weak_signals
      |> Enum.map(fn signal ->
        "- **#{signal.name}**: #{signal.severity} (confidence: #{signal.confidence})"
      end)
      |> Enum.join("\n")
    end
  end
end