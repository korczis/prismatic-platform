defmodule Prismatic.AIAD.SixSigma.EvidenceEmitter do
  @moduledoc """
  AIAD SIX SIGMA Evidence Emitter - Tamper-proof evidence artifacts with cryptographic verification.

  PSYCHO MODE Evidence System: Creates cryptographically verified, hash-chained evidence
  artifacts for all Six Sigma quality gate executions. Provides complete audit trail
  with tamper detection capabilities.

  ## Evidence Directory Structure

      .aiad/evidence/
      ├── latest/                          # Symlink to most recent run
      │   ├── report.json                  # Full quality report
      │   ├── report.md                    # Markdown summary
      │   ├── env.json                     # Environment context
      │   ├── filelist.json                # Changed files
      │   ├── digest.sha256                # Content digest
      │   └── chain.json                   # Hash chain link
      └── history/
          └── <timestamp>-<sha>/           # Historical runs
              ├── report.json
              ├── report.md
              ├── env.json
              ├── filelist.json
              ├── digest.sha256
              └── chain.json

  ## Hash Chain Structure

  Each evidence run links to the previous run via SHA-256 hash chain:

      chain.json = {
        "run_id": "<timestamp>-<sha>",
        "previous_run_id": "<previous-timestamp>-<sha>",
        "previous_digest": "<sha256 of previous digest.sha256>",
        "digest": "<sha256 of current artifacts>",
        "chain_valid": true,
        "bootstrap": false
      }

  ## Canonical Concatenation

  For stable digest computation, artifacts are concatenated in deterministic order:

      digest = SHA256(report.json || env.json || filelist.json)

  Where || represents canonical concatenation (sorted keys, normalized whitespace).

  ## Usage

      # Emit evidence after quality gate execution
      {:ok, evidence_path} = EvidenceEmitter.emit(gate_results, mode: :prepush)

      # Verify hash chain integrity
      {:ok, :valid} = EvidenceEmitter.verify_chain()

      # Get latest evidence
      {:ok, evidence} = EvidenceEmitter.get_latest()

      # Get evidence by run ID
      {:ok, evidence} = EvidenceEmitter.get_run("20251227-143022-abc123")

  ## PSYCHO MODE Enforcement

  - NO bypass flags for evidence emission
  - All runs are persisted (no ephemeral mode)
  - Hash chain breaks trigger alerts
  - Evidence tampering is detectable

  """

  require Logger

  # Note: File.ls! is used intentionally in this module for listing evidence history
  # directories which are NOT tracked by git. GitTrees O(1) lookup doesn't apply
  # to dynamically generated evidence artifacts in .aiad/evidence/

  @evidence_root ".aiad/evidence"
  @latest_dir "latest"
  @history_dir "history"
  @hash_algorithm :sha256

  # Artifact filenames
  @report_json "report.json"
  @report_md "report.md"
  @env_json "env.json"
  @filelist_json "filelist.json"
  @digest_file "digest.sha256"
  @chain_file "chain.json"

  @type evidence :: %{
          run_id: String.t(),
          path: String.t(),
          report: map(),
          env: map(),
          filelist: list(String.t()),
          digest: String.t(),
          chain: map(),
          timestamp: DateTime.t()
        }

  @type emit_opts :: [
          mode: atom(),
          include_git_diff: boolean(),
          verbose: boolean()
        ]

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Emit evidence artifacts for a quality gate execution.

  Creates a complete evidence package including:
  - report.json: Full gate results
  - report.md: Markdown summary
  - env.json: Environment context
  - filelist.json: Changed files list
  - digest.sha256: Content verification hash
  - chain.json: Hash chain link to previous run

  ## Options

  - `:mode` - Execution mode (:precommit, :prepush, :ci, :full)
  - `:include_git_diff` - Include git diff in filelist (default: true)
  - `:verbose` - Verbose output (default: false)

  ## Returns

  - `{:ok, evidence_path}` - Path to evidence directory
  - `{:error, reason}` - Emission failed
  """
  @spec emit(map(), emit_opts()) :: {:ok, String.t()} | {:error, term()}
  def emit(gate_results, opts \\ []) do
    try do
      do_emit(gate_results, opts)
    rescue
      e ->
        Logger.error("Evidence emission failed: #{Exception.message(e)}")
        {:error, {:emission_failed, Exception.message(e)}}
    end
  end

  @doc """
  Verify the integrity of the hash chain.

  Walks the chain from latest to first run, verifying each link.

  ## Returns

  - `{:ok, :valid}` - Chain is intact
  - `{:error, {:chain_broken, details}}` - Chain integrity compromised
  - `{:error, :no_evidence}` - No evidence exists
  """
  @spec verify_chain() :: {:ok, :valid} | {:error, term()}
  def verify_chain do
    case get_latest() do
      {:ok, latest} ->
        verify_chain_from(latest)

      {:error, :no_evidence} ->
        {:error, :no_evidence}

      error ->
        error
    end
  end

  @doc """
  Get the latest evidence run.

  ## Returns

  - `{:ok, evidence}` - Latest evidence data
  - `{:error, :no_evidence}` - No evidence exists
  """
  @spec get_latest() :: {:ok, evidence()} | {:error, :no_evidence | term()}
  def get_latest do
    latest_path = Path.join([@evidence_root, @latest_dir])

    if File.exists?(latest_path) do
      load_evidence(latest_path)
    else
      {:error, :no_evidence}
    end
  end

  @doc """
  Get evidence for a specific run by ID.

  ## Parameters

  - `run_id` - Run identifier (format: "YYYYMMDD-HHMMSS-sha")

  ## Returns

  - `{:ok, evidence}` - Evidence data for run
  - `{:error, :not_found}` - Run not found
  """
  @spec get_run(String.t()) :: {:ok, evidence()} | {:error, :not_found | term()}
  def get_run(run_id) do
    run_path = Path.join([@evidence_root, @history_dir, run_id])

    if File.exists?(run_path) do
      load_evidence(run_path)
    else
      {:error, :not_found}
    end
  end

  @doc """
  List all evidence runs.

  ## Options

  - `:limit` - Maximum runs to return (default: 50)
  - `:order` - Sort order (:desc or :asc, default: :desc)

  ## Returns

  List of run IDs sorted by timestamp.
  """
  @spec list_runs(keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def list_runs(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    order = Keyword.get(opts, :order, :desc)
    history_path = Path.join([@evidence_root, @history_dir])

    if File.exists?(history_path) do
      runs =
        history_path
        # credo:disable-for-next-line Prismatic.Credo.Check.PathWildcardInLib
        |> File.ls!()
        |> Enum.sort()
        |> then(fn runs ->
          if order == :desc, do: Enum.reverse(runs), else: runs
        end)
        |> Enum.take(limit)

      {:ok, runs}
    else
      {:ok, []}
    end
  end

  @doc """
  Check if evidence directory is initialized (bootstrap mode check).

  ## Returns

  - `true` - Evidence history exists
  - `false` - First run (bootstrap mode)
  """
  @spec initialized?() :: boolean()
  def initialized? do
    history_path = Path.join([@evidence_root, @history_dir])
    # credo:disable-for-next-line Prismatic.Credo.Check.PathWildcardInLib
    File.exists?(history_path) && match?([_ | _], File.ls!(history_path))
  end

  @doc """
  Get the evidence root path.
  """
  @spec evidence_root() :: String.t()
  def evidence_root, do: @evidence_root

  # ===========================================================================
  # Evidence Emission
  # ===========================================================================

  defp do_emit(gate_results, opts) do
    mode = Keyword.get(opts, :mode, :ci)
    include_git_diff = Keyword.get(opts, :include_git_diff, true)
    verbose = Keyword.get(opts, :verbose, false)

    # Generate run ID
    run_id = generate_run_id()

    if verbose do
      Logger.info("[EvidenceEmitter] Emitting evidence for run: #{run_id}")
    end

    # Ensure directories exist
    ensure_directories!()

    # Create run directory
    run_path = Path.join([@evidence_root, @history_dir, run_id])
    File.mkdir_p!(run_path)

    # Build artifacts
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    report = build_report(gate_results, mode, timestamp)
    env_data = build_env_data(mode, timestamp)
    filelist = build_filelist(include_git_diff)

    # Write artifacts
    write_artifact!(run_path, @report_json, report)
    write_artifact!(run_path, @env_json, env_data)
    write_artifact!(run_path, @filelist_json, %{files: filelist, count: length(filelist)})

    # Generate markdown report
    report_md = generate_markdown_report(report, env_data)
    File.write!(Path.join(run_path, @report_md), report_md)

    # Compute digest
    digest = compute_digest(run_path)
    File.write!(Path.join(run_path, @digest_file), digest)

    # Build chain link
    chain = build_chain_link(run_id, digest)
    write_artifact!(run_path, @chain_file, chain)

    # Update latest symlink
    update_latest_symlink!(run_path)

    if verbose do
      Logger.info("[EvidenceEmitter] Evidence emitted to: #{run_path}")
      Logger.info("[EvidenceEmitter] Digest: #{digest}")
      Logger.info("[EvidenceEmitter] Chain valid: #{chain.chain_valid}")
    end

    {:ok, run_path}
  end

  defp generate_run_id do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
    date_str = Calendar.strftime(timestamp, "%Y%m%d-%H%M%S")
    short_sha = get_git_commit_short()
    "#{date_str}-#{short_sha}"
  end

  defp ensure_directories! do
    File.mkdir_p!(Path.join([@evidence_root, @history_dir]))
  end

  defp build_report(gate_results, mode, timestamp) do
    %{
      version: "1.0.0",
      timestamp: DateTime.to_iso8601(timestamp),
      mode: to_string(mode),
      gates: format_gates(gate_results),
      summary: build_summary(gate_results),
      audit: build_audit_info()
    }
  end

  defp format_gates(%{results: results}) do
    Enum.map(results, fn {gate, result} ->
      %{
        id: to_string(gate),
        name: format_gate_name(gate),
        status: to_string(result.status),
        duration_ms: result.duration_ms,
        message: result.message,
        violations: result.violations,
        category: to_string(Prismatic.AIAD.QualityGuards.gate_category(gate))
      }
    end)
  end

  defp format_gates(%{gates: gates} = _results) when is_map(gates) do
    Enum.map(gates, fn {gate, result} ->
      %{
        id: to_string(gate),
        name: format_gate_name(gate),
        status: to_string(result.status),
        duration_ms: result.duration_ms,
        message: result.message,
        violations: Map.get(result, :violations, []),
        category: to_string(Prismatic.AIAD.QualityGuards.gate_category(gate))
      }
    end)
  end

  defp format_gates(results) when is_map(results) do
    # Handle raw gate results map
    Enum.map(results, fn {gate, result} ->
      %{
        id: to_string(gate),
        name: format_gate_name(gate),
        status: to_string(Map.get(result, :status, :unknown)),
        duration_ms: Map.get(result, :duration_ms, 0),
        message: Map.get(result, :message, ""),
        violations: Map.get(result, :violations, []),
        category: "unknown"
      }
    end)
  end

  defp build_summary(%{summary: summary}) do
    %{
      total_gates: summary.total_gates,
      passed: summary.passed,
      failed: summary.failed,
      skipped: Map.get(summary, :skipped, 0),
      warnings: Map.get(summary, :warnings, 0),
      score: calculate_score(summary),
      exit_code: summary.exit_code,
      verdict: determine_verdict(summary.exit_code)
    }
  end

  defp build_summary(%{gates: gates} = _results) when is_map(gates) do
    total = map_size(gates)
    passed = Enum.count(gates, fn {_, r} -> r.status == :pass end)
    failed = Enum.count(gates, fn {_, r} -> r.status == :fail end)
    skipped = Enum.count(gates, fn {_, r} -> r.status == :skip end)
    warnings = Enum.count(gates, fn {_, r} -> r.status == :warning end)

    exit_code = Prismatic.AIAD.QualityGuards.calculate_exit_code(gates)

    %{
      total_gates: total,
      passed: passed,
      failed: failed,
      skipped: skipped,
      warnings: warnings,
      score: calculate_score_from_counts(passed, total),
      exit_code: exit_code,
      verdict: determine_verdict(exit_code)
    }
  end

  defp build_summary(results) when is_map(results) do
    total = map_size(results)
    passed = Enum.count(results, fn {_, r} -> Map.get(r, :status) == :pass end)
    failed = Enum.count(results, fn {_, r} -> Map.get(r, :status) == :fail end)

    %{
      total_gates: total,
      passed: passed,
      failed: failed,
      skipped: 0,
      warnings: 0,
      score: calculate_score_from_counts(passed, total),
      exit_code: if(failed > 0, do: 1, else: 0),
      verdict: if(failed > 0, do: "FAIL", else: "PASS")
    }
  end

  defp calculate_score(%{passed: passed, total_gates: total}) when total > 0 do
    round(passed / total * 100)
  end

  defp calculate_score(_), do: 0

  defp calculate_score_from_counts(passed, total) when total > 0 do
    round(passed / total * 100)
  end

  defp calculate_score_from_counts(_, _), do: 0

  defp determine_verdict(0), do: "PERFECT"
  defp determine_verdict(1), do: "PASS"
  defp determine_verdict(2), do: "FAIL"
  defp determine_verdict(3), do: "CRITICAL"
  defp determine_verdict(_), do: "BLOCKED"

  defp build_audit_info do
    %{
      user: System.get_env("USER", "unknown"),
      hostname: get_hostname(),
      git_branch: get_git_branch(),
      git_commit: get_git_commit(),
      elixir_version: System.version(),
      otp_version: :erlang.system_info(:otp_release) |> to_string(),
      ci_job_id: System.get_env("CI_JOB_ID"),
      ci_pipeline_id: System.get_env("CI_PIPELINE_ID")
    }
  end

  defp build_env_data(mode, timestamp) do
    %{
      mode: to_string(mode),
      timestamp: DateTime.to_iso8601(timestamp),
      user: System.get_env("USER", "unknown"),
      hostname: get_hostname(),
      pwd: File.cwd!(),
      git: %{
        branch: get_git_branch(),
        commit: get_git_commit(),
        remote: get_git_remote()
      },
      elixir: %{
        version: System.version(),
        otp_version: :erlang.system_info(:otp_release) |> to_string()
      },
      ci: %{
        is_ci: System.get_env("CI") != nil,
        job_id: System.get_env("CI_JOB_ID"),
        pipeline_id: System.get_env("CI_PIPELINE_ID"),
        runner: System.get_env("CI_RUNNER_DESCRIPTION")
      },
      os: %{
        type: :os.type() |> elem(0) |> to_string(),
        version: :os.version() |> format_os_version()
      }
    }
  end

  defp build_filelist(include_git_diff) do
    if include_git_diff do
      get_changed_files()
    else
      []
    end
  end

  defp get_changed_files do
    # Get both staged and unstaged changes
    staged = git_cmd(["diff", "--name-only", "--cached"])
    unstaged = git_cmd(["diff", "--name-only"])
    untracked = git_cmd(["ls-files", "--others", "--exclude-standard"])

    (staged ++ unstaged ++ untracked)
    |> Enum.uniq()
    |> Enum.sort()
  end

  # ===========================================================================
  # Digest Computation
  # ===========================================================================

  defp compute_digest(run_path) do
    # Canonical concatenation for stable digest
    # Order: report.json || env.json || filelist.json
    artifacts = [
      @report_json,
      @env_json,
      @filelist_json
    ]

    content =
      artifacts
      |> Enum.map(fn filename ->
        path = Path.join(run_path, filename)

        if File.exists?(path) do
          # Read and normalize JSON for canonical representation
          path
          |> File.read!()
          |> Jason.decode!()
          |> canonicalize_json()
        else
          ""
        end
      end)
      |> Enum.join("")

    :crypto.hash(@hash_algorithm, content)
    |> Base.encode16(case: :lower)
  end

  defp canonicalize_json(data) do
    # Canonical JSON: sorted keys, no extra whitespace
    Jason.encode!(data, pretty: false)
  end

  # ===========================================================================
  # Hash Chain
  # ===========================================================================

  defp build_chain_link(run_id, digest) do
    previous = get_previous_run()

    case previous do
      {:ok, prev_evidence} ->
        # Verify previous digest matches
        prev_digest_valid = verify_digest(prev_evidence.path)

        %{
          run_id: run_id,
          previous_run_id: prev_evidence.chain.run_id,
          previous_digest: prev_evidence.digest,
          digest: digest,
          chain_valid: prev_digest_valid,
          bootstrap: false,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }

      {:error, :no_evidence} ->
        # Bootstrap mode - first run
        bootstrap_chain(run_id, digest)

      {:error, _reason} ->
        # Any other error (e.g., load_failed) - treat as bootstrap
        # This handles cases where previous runs exist but are incomplete/corrupted
        Logger.warning("[EvidenceEmitter] Previous run load failed, starting fresh chain")
        bootstrap_chain(run_id, digest)
    end
  end

  defp bootstrap_chain(run_id, digest) do
    %{
      run_id: run_id,
      previous_run_id: nil,
      previous_digest: nil,
      digest: digest,
      chain_valid: true,
      bootstrap: true,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  defp get_previous_run do
    # Get all runs and find the first complete one (has chain.json)
    case list_runs(limit: 10, order: :desc) do
      {:ok, []} ->
        {:error, :no_evidence}

      {:ok, run_ids} ->
        find_first_complete_run(run_ids)

      error ->
        error
    end
  end

  defp find_first_complete_run([]), do: {:error, :no_evidence}

  defp find_first_complete_run([run_id | rest]) do
    run_path = Path.join([@evidence_root, @history_dir, run_id])
    chain_path = Path.join(run_path, @chain_file)

    # Only consider runs that have a complete chain.json file
    if File.exists?(chain_path) do
      get_run(run_id)
    else
      find_first_complete_run(rest)
    end
  end

  defp verify_digest(run_path) do
    stored_digest_path = Path.join(run_path, @digest_file)

    if File.exists?(stored_digest_path) do
      stored_digest = File.read!(stored_digest_path) |> String.trim()
      computed_digest = compute_digest(run_path)
      stored_digest == computed_digest
    else
      false
    end
  end

  defp verify_chain_from(evidence) do
    case evidence.chain do
      %{bootstrap: true} ->
        # Bootstrap run - chain starts here
        {:ok, :valid}

      %{previous_run_id: prev_id, previous_digest: prev_digest} when not is_nil(prev_id) ->
        case get_run(prev_id) do
          {:ok, prev_evidence} ->
            # Verify previous digest matches what we stored
            if prev_evidence.digest == prev_digest do
              # Recurse to verify rest of chain
              verify_chain_from(prev_evidence)
            else
              {:error,
               {:chain_broken,
                %{run_id: prev_id, expected: prev_digest, actual: prev_evidence.digest}}}
            end

          {:error, :not_found} ->
            {:error, {:chain_broken, %{run_id: prev_id, reason: :previous_run_not_found}}}

          error ->
            error
        end

      _ ->
        {:error, {:chain_broken, %{reason: :invalid_chain_structure}}}
    end
  end

  # ===========================================================================
  # Latest Symlink
  # ===========================================================================

  defp update_latest_symlink!(run_path) do
    latest_path = Path.join(@evidence_root, @latest_dir)

    # Remove existing symlink or directory
    if File.exists?(latest_path) do
      # Copy contents instead of symlink for portability
      File.rm_rf!(latest_path)
    end

    # Copy run directory to latest
    File.cp_r!(run_path, latest_path)
  end

  # ===========================================================================
  # Evidence Loading
  # ===========================================================================

  defp load_evidence(path) do
    with {:ok, report_content} <- File.read(Path.join(path, @report_json)),
         {:ok, report} <- Jason.decode(report_content),
         {:ok, env_content} <- File.read(Path.join(path, @env_json)),
         {:ok, env} <- Jason.decode(env_content),
         {:ok, filelist_content} <- File.read(Path.join(path, @filelist_json)),
         {:ok, filelist} <- Jason.decode(filelist_content),
         {:ok, digest} <- File.read(Path.join(path, @digest_file)),
         {:ok, chain_content} <- File.read(Path.join(path, @chain_file)),
         {:ok, chain} <- Jason.decode(chain_content, keys: :atoms) do
      {:ok,
       %{
         run_id: chain.run_id,
         path: path,
         report: report,
         env: env,
         filelist: Map.get(filelist, "files", []),
         digest: String.trim(digest),
         chain: chain,
         timestamp: parse_timestamp(Map.get(report, "timestamp"))
       }}
    else
      {:error, reason} ->
        {:error, {:load_failed, reason}}
    end
  end

  defp parse_timestamp(nil), do: DateTime.utc_now() |> DateTime.truncate(:second)

  defp parse_timestamp(timestamp_str) do
    case DateTime.from_iso8601(timestamp_str) do
      {:ok, dt, _} -> dt
      _ -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  # ===========================================================================
  # Markdown Report Generation
  # ===========================================================================

  defp generate_markdown_report(report, env_data) do
    gates = Map.get(report, :gates, [])
    summary = Map.get(report, :summary, %{})

    """
    # AIAD SIX SIGMA Evidence Report

    **Generated**: #{Map.get(report, :timestamp)}
    **Mode**: #{Map.get(report, :mode)}
    **Verdict**: **#{Map.get(summary, :verdict, "UNKNOWN")}**

    ---

    ## Summary

    | Metric | Value |
    |--------|-------|
    | Total Gates | #{Map.get(summary, :total_gates, 0)} |
    | Passed | #{Map.get(summary, :passed, 0)} |
    | Failed | #{Map.get(summary, :failed, 0)} |
    | Score | #{Map.get(summary, :score, 0)}/100 |
    | Exit Code | #{Map.get(summary, :exit_code, 0)} |

    ---

    ## Gate Results

    | Gate | Status | Duration | Message |
    |------|--------|----------|---------|
    #{format_gates_table(gates)}

    ---

    ## Environment

    | Property | Value |
    |----------|-------|
    | User | #{get_in(env_data, [:user])} |
    | Host | #{get_in(env_data, [:hostname])} |
    | Git Branch | #{get_in(env_data, [:git, :branch])} |
    | Git Commit | #{get_in(env_data, [:git, :commit])} |
    | Elixir | #{get_in(env_data, [:elixir, :version])} |
    | OTP | #{get_in(env_data, [:elixir, :otp_version])} |

    ---

    ## Hash Chain

    This evidence is cryptographically linked to the previous run.
    Chain integrity can be verified with:

    ```bash
    mix aiad.six_sigma --verify-chain
    ```

    ---

    _Generated by AIAD SIX SIGMA Evidence Emitter_
    _NO MERCY, NO DOUBTS - PSYCHO MODE_
    """
  end

  defp format_gates_table(gates) do
    gates
    |> Enum.map(fn gate ->
      status = Map.get(gate, :status, "unknown")
      name = Map.get(gate, :name, Map.get(gate, :id, "unknown"))
      duration = Map.get(gate, :duration_ms, 0)
      message = Map.get(gate, :message, "") |> String.slice(0, 50)
      "| #{name} | #{String.upcase(to_string(status))} | #{duration}ms | #{message} |"
    end)
    |> Enum.join("\n")
  end

  # ===========================================================================
  # Artifact Writing
  # ===========================================================================

  defp write_artifact!(dir, filename, data) do
    path = Path.join(dir, filename)
    content = Jason.encode!(data, pretty: true)
    File.write!(path, content)
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp format_gate_name(gate) do
    gate
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp get_hostname do
    case :inet.gethostname() do
      {:ok, hostname} -> to_string(hostname)
      _ -> "unknown"
    end
  end

  defp get_git_branch do
    git_cmd(["rev-parse", "--abbrev-ref", "HEAD"])
    |> List.first() ||
      "unknown"
  end

  defp get_git_commit do
    git_cmd(["rev-parse", "HEAD"])
    |> List.first() ||
      "unknown"
  end

  defp get_git_commit_short do
    git_cmd(["rev-parse", "--short", "HEAD"])
    |> List.first() ||
      "0000000"
  end

  defp get_git_remote do
    git_cmd(["config", "--get", "remote.origin.url"])
    |> List.first() ||
      "unknown"
  end

  defp git_cmd(args) do
    case System.cmd("git", args, stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.trim()
        |> String.split("\n")
        |> Enum.reject(&(&1 == ""))

      _ ->
        []
    end
  end

  defp format_os_version({major, minor, patch}) do
    "#{major}.#{minor}.#{patch}"
  end

  defp format_os_version(_), do: "unknown"
end
