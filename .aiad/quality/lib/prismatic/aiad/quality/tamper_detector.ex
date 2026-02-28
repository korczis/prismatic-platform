defmodule Prismatic.AIAD.Quality.TamperDetector do
  @moduledoc """
  Tamper detection engine for the Mycelial Quality Organism.

  Detects tampering attempts against:
  - Quality contracts
  - Evidence bundles
  - Hash chains
  - Git hooks
  - CI configuration

  Uses cryptographic hashing and integrity validation to ensure
  tamper-evident operation of the quality system.

  ## Usage

      # Detect contract tampering
      case TamperDetector.detect_contract_tamper(".aiad/quality/contract.yml") do
        :ok -> "Contract is clean"
        {:tampered, reason} -> "Contract tampered: #{reason}"
      end

      # Verify evidence chain
      :ok = TamperDetector.verify_evidence_chain(".aiad/quality/evidence/latest")
  """

  alias Prismatic.AIAD.Quality.DigestCalculator

  @forbidden_modifications [
    ".aiad/quality/contract.yml",
    ".aiad/quality/evidence/",
    ".githooks/pre-commit",
    ".githooks/pre-push",
    ".gitlab-ci/quality.yml"
  ]

  @bypass_environment_variables [
    "SKIP_QUALITY_GATES",
    "NO_VERIFY",
    "BYPASS_QUALITY",
    "SKIP_PRE_COMMIT",
    "SKIP_QUALITY",
    "ALLOW_QUALITY_BYPASS",
    "SKIP_HOOKS",
    "SKIP_ALL_CHECKS",
    "DISABLE_QUALITY",
    "QUALITY_BYPASS",
    "NO_QUALITY_GATES",
    "BYPASS_GATES",
    "SKIP_GATES",
    "DISABLE_GATES",
    "NO_GATES",
    "QUALITY_SKIP",
    "GATES_SKIP"
  ]

  def detect_contract_tamper(contract_path) do
    with :ok <- validate_contract_exists(contract_path),
         :ok <- validate_contract_not_modified_recently(contract_path),
         :ok <- validate_contract_digest(contract_path),
         :ok <- detect_bypass_environment_variables(),
         :ok <- validate_no_forbidden_modifications() do
      :ok
    else
      {:tampered, reason} -> {:tampered, reason}
      error -> {:tampered, "Unknown tamper detection error: #{inspect(error)}"}
    end
  end

  def verify_evidence_chain(evidence_path) do
    with :ok <- validate_evidence_bundle_exists(evidence_path),
         :ok <- validate_evidence_structure(evidence_path),
         :ok <- validate_evidence_digests(evidence_path),
         :ok <- validate_evidence_chain_integrity(evidence_path) do
      :ok
    else
      {:tampered, reason} -> {:tampered, reason}
      error -> {:tampered, "Evidence chain validation error: #{inspect(error)}"}
    end
  end

  def validate_digests(evidence_path) do
    digests_file = Path.join(evidence_path, "digests.sha256")

    if File.exists?(digests_file) do
      case validate_all_file_digests(evidence_path, digests_file) do
        :ok -> :ok
        {:invalid, reason} -> {:invalid, reason}
      end
    else
      {:invalid, "Digests file not found: #{digests_file}"}
    end
  end

  def detect_git_hook_tampering do
    hooks_to_check = [
      ".githooks/pre-commit",
      ".githooks/pre-push",
      ".githooks/post-commit"
    ]

    tampered_hooks = Enum.filter(hooks_to_check, fn hook_path ->
      if File.exists?(hook_path) do
        # Check if hook has been modified to bypass quality gates
        content = File.read!(hook_path)
        contains_bypass_patterns?(content)
      else
        false
      end
    end)

    if Enum.empty?(tampered_hooks) do
      :ok
    else
      {:tampered, "Git hooks tampered: #{Enum.join(tampered_hooks, ", ")}"}
    end
  end

  def detect_ci_configuration_tampering do
    ci_files = [
      ".gitlab-ci.yml",
      ".gitlab-ci/quality.yml",
      ".github/workflows/quality.yml"
    ]

    tampered_ci = Enum.filter(ci_files, fn ci_path ->
      if File.exists?(ci_path) do
        content = File.read!(ci_path)
        # Check for bypasses or disabled quality gates
        contains_bypass_patterns?(content) or
          String.contains?(content, ["skip_quality", "disable_quality", "allow_failures"])
      else
        false
      end
    end)

    if Enum.empty?(tampered_ci) do
      :ok
    else
      {:tampered, "CI configuration tampered: #{Enum.join(tampered_ci, ", ")}"}
    end
  end

  def detect_recent_forbidden_modifications do
    # Check git log for recent modifications to forbidden files
    {git_output, exit_code} = System.cmd("git", [
      "log",
      "--oneline",
      "--since=24 hours ago",
      "--name-only"
    ])

    if exit_code == 0 do
      modified_files = String.split(git_output, "\n")

      forbidden_modifications = Enum.filter(modified_files, fn file ->
        Enum.any?(@forbidden_modifications, &String.starts_with?(file, &1))
      end)

      if Enum.empty?(forbidden_modifications) do
        :ok
      else
        {:tampered, "Recent forbidden modifications detected: #{Enum.join(forbidden_modifications, ", ")}"}
      end
    else
      {:tampered, "Could not check git history for forbidden modifications"}
    end
  end

  # ============================================================================
  # VALIDATION FUNCTIONS
  # ============================================================================

  defp validate_contract_exists(contract_path) do
    if File.exists?(contract_path) do
      :ok
    else
      {:tampered, "Contract file missing: #{contract_path}"}
    end
  end

  defp validate_contract_not_modified_recently(contract_path) do
    # Check if contract was modified in the last hour (suspicious)
    file_stat = File.stat!(contract_path)
    one_hour_ago = DateTime.add(DateTime.utc_now(), -3600, :second)
    file_modified = DateTime.from_unix!(file_stat.mtime)

    if DateTime.compare(file_modified, one_hour_ago) == :gt do
      {:tampered, "Contract modified recently: #{contract_path}"}
    else
      :ok
    end
  end

  defp validate_contract_digest(contract_path) do
    digest_path = Path.join(Path.dirname(contract_path), "contract.sha256")

    if File.exists?(digest_path) do
      expected_digest_line = File.read!(digest_path) |> String.trim()

      case String.split(expected_digest_line, ~r/\s+/, parts: 2) do
        [expected_digest, _filename] ->
          actual_digest = DigestCalculator.calculate_file_digest(contract_path)

          if actual_digest == expected_digest do
            :ok
          else
            {:tampered, "Contract digest mismatch - expected: #{expected_digest}, actual: #{actual_digest}"}
          end

        _ ->
          {:tampered, "Invalid digest file format: #{digest_path}"}
      end
    else
      {:tampered, "Contract digest file missing: #{digest_path}"}
    end
  end

  defp detect_bypass_environment_variables do
    detected_bypasses = Enum.filter(@bypass_environment_variables, fn var ->
      System.get_env(var) != nil
    end)

    if Enum.empty?(detected_bypasses) do
      :ok
    else
      bypass_values = Enum.map(detected_bypasses, fn var ->
        "#{var}=#{System.get_env(var)}"
      end)

      {:tampered, "Bypass environment variables detected: #{Enum.join(bypass_values, ", ")}"}
    end
  end

  defp validate_no_forbidden_modifications do
    # This is a placeholder - in practice, would integrate with git hooks
    # to prevent modifications to forbidden paths
    :ok
  end

  defp validate_evidence_bundle_exists(evidence_path) do
    if File.exists?(evidence_path) and File.dir?(evidence_path) do
      :ok
    else
      {:tampered, "Evidence bundle not found: #{evidence_path}"}
    end
  end

  defp validate_evidence_structure(evidence_path) do
    required_files = [
      "report.json",
      "report.md",
      "env.json",
      "contract.sha256",
      "digests.sha256",
      "chain.json"
    ]

    missing_files = Enum.filter(required_files, fn file ->
      not File.exists?(Path.join(evidence_path, file))
    end)

    if Enum.empty?(missing_files) do
      :ok
    else
      {:tampered, "Evidence bundle missing files: #{Enum.join(missing_files, ", ")}"}
    end
  end

  defp validate_evidence_digests(evidence_path) do
    validate_digests(evidence_path)
  end

  defp validate_evidence_chain_integrity(evidence_path) do
    chain_file = Path.join(evidence_path, "chain.json")

    if File.exists?(chain_file) do
      try do
        chain_content = File.read!(chain_file)
        chain_data = Jason.decode!(chain_content)

        # Validate chain structure
        required_keys = ["previous_hash", "current_hash", "run_id", "timestamp", "git_sha", "chain_hash"]

        missing_keys = Enum.filter(required_keys, fn key ->
          not Map.has_key?(chain_data, key)
        end)

        if Enum.empty?(missing_keys) do
          validate_chain_hash(chain_data)
        else
          {:tampered, "Chain data missing keys: #{Enum.join(missing_keys, ", ")}"}
        end
      rescue
        error ->
          {:tampered, "Could not parse chain file: #{inspect(error)}"}
      end
    else
      {:tampered, "Chain file not found: #{chain_file}"}
    end
  end

  defp validate_chain_hash(chain_data) do
    # Recreate the chain hash and verify it matches
    chain_link = Map.drop(chain_data, ["chain_hash"])
    chain_content = Jason.encode!(chain_link)
    expected_hash = DigestCalculator.calculate_digest(chain_content)

    actual_hash = chain_data["chain_hash"]

    if expected_hash == actual_hash do
      :ok
    else
      {:tampered, "Chain hash mismatch - expected: #{expected_hash}, actual: #{actual_hash}"}
    end
  end

  defp validate_all_file_digests(evidence_path, digests_file) do
    try do
      digest_content = File.read!(digests_file)
      digest_lines = String.split(digest_content, "\n", trim: true)

      # Skip the MANIFEST line for individual file validation
      file_digest_lines = Enum.filter(digest_lines, fn line ->
        not String.ends_with?(line, "  MANIFEST")
      end)

      validation_results = Enum.map(file_digest_lines, fn line ->
        case String.split(line, ~r/\s+/, parts: 2) do
          [expected_digest, relative_file] ->
            file_path = Path.join(evidence_path, relative_file)

            if File.exists?(file_path) do
              actual_digest = DigestCalculator.calculate_file_digest(file_path)

              if actual_digest == expected_digest do
                :ok
              else
                {:invalid, "Digest mismatch for #{relative_file}: expected #{expected_digest}, got #{actual_digest}"}
              end
            else
              {:invalid, "File not found: #{file_path}"}
            end

          _ ->
            {:invalid, "Invalid digest line format: #{line}"}
        end
      end)

      # Check if all validations passed
      case Enum.find(validation_results, &(elem(&1, 0) != :ok)) do
        nil -> :ok
        {:invalid, reason} -> {:invalid, reason}
      end
    rescue
      error ->
        {:invalid, "Could not validate digests: #{inspect(error)}"}
    end
  end

  defp contains_bypass_patterns?(content) do
    bypass_patterns = [
      "SKIP_QUALITY_GATES",
      "NO_VERIFY",
      "--no-verify",
      "bypass",
      "skip_quality",
      "disable_quality",
      "exit 0  # bypass"
    ]

    Enum.any?(bypass_patterns, fn pattern ->
      String.contains?(content, pattern)
    end)
  end

  def create_baseline_digests(quality_directory) do
    """
    Creates baseline digest file for all critical quality files.
    This establishes the initial trusted state for tamper detection.
    """

    files_to_digest = [
      ".aiad/quality/contract.yml",
      ".githooks/pre-commit",
      ".githooks/pre-push",
      ".gitlab-ci.yml"
    ]

    existing_files = Enum.filter(files_to_digest, &File.exists?/1)

    baseline_digests = Enum.map(existing_files, fn file_path ->
      digest = DigestCalculator.calculate_file_digest(file_path)
      relative_path = Path.relative_to_cwd(file_path)
      "#{digest}  #{relative_path}"
    end)

    baseline_content = Enum.join(baseline_digests, "\n") <> "\n"
    baseline_path = Path.join(quality_directory, "baseline.sha256")

    File.write!(baseline_path, baseline_content)
    baseline_path
  end

  def verify_against_baseline(quality_directory) do
    """
    Verifies current state against established baseline.
    Returns list of files that have been modified since baseline.
    """

    baseline_path = Path.join(quality_directory, "baseline.sha256")

    if File.exists?(baseline_path) do
      baseline_content = File.read!(baseline_path)
      baseline_lines = String.split(baseline_content, "\n", trim: true)

      modifications = Enum.filter(baseline_lines, fn line ->
        case String.split(line, ~r/\s+/, parts: 2) do
          [expected_digest, file_path] ->
            if File.exists?(file_path) do
              actual_digest = DigestCalculator.calculate_file_digest(file_path)
              actual_digest != expected_digest
            else
              true  # File missing is considered modification
            end

          _ ->
            false
        end
      end)

      if Enum.empty?(modifications) do
        :ok
      else
        {:modified, modifications}
      end
    else
      {:error, "Baseline not found: #{baseline_path}"}
    end
  end
end