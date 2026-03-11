defmodule Prismatic.AIAD.SixSigma.IncidentTracker do
  @moduledoc """
  AIAD SIX SIGMA PSYCHO MODE Incident Tracking System.

  Provides structured incident creation, management, and reporting for
  compliance violations detected by the Six Sigma quality enforcement system.

  ## Incident Types

  - `:contract_mismatch` - Agent/command contract violations
  - `:evidence_tamper` - Evidence chain integrity violations
  - `:bypass_attempt` - Unauthorized bypass flag usage
  - `:regression` - Quality regression detected
  - `:gate_failure` - Quality gate execution failure

  ## Incident Storage

  Incidents are stored as JSON files in `.aiad/incidents/` with naming:
  `<timestamp>-<short_sha>.json`

  ## Usage

      # Create incident on gate failure
      {:ok, incident} = IncidentTracker.create_incident(:gate_failure, %{
        gate: :compile_warnings,
        violations: [...],
        mode: :ci
      })

      # List recent incidents
      {:ok, incidents} = IncidentTracker.list_incidents(limit: 10)

      # Get incident by ID
      {:ok, incident} = IncidentTracker.get_incident("20251226T120000Z-abc123")

  ## CI Integration

  Incidents are automatically uploaded as CI artifacts via `.gitlab-ci/six-sigma.yml`.
  """

  require Logger

  @incidents_dir ".aiad/incidents"
  @schema_version "1.0.0"

  @type incident_type ::
          :contract_mismatch
          | :evidence_tamper
          | :bypass_attempt
          | :regression
          | :gate_failure

  @type severity :: :critical | :high | :medium | :low

  @type incident :: %{
          id: String.t(),
          schema_version: String.t(),
          type: incident_type(),
          severity: severity(),
          timestamp: String.t(),
          mode: atom(),
          environment: map(),
          violation: map(),
          gate_details: map() | nil,
          remediation: map(),
          metadata: map()
        }

  @incident_types [
    :contract_mismatch,
    :evidence_tamper,
    :bypass_attempt,
    :regression,
    :gate_failure
  ]

  @severity_map %{
    contract_mismatch: :high,
    evidence_tamper: :critical,
    bypass_attempt: :critical,
    regression: :high,
    gate_failure: :medium
  }

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Create a new incident and persist to disk.

  ## Parameters

  - `type` - Incident type (see @incident_types)
  - `details` - Map containing incident details:
    - `:gate` - Gate that failed (for gate_failure)
    - `:violations` - List of violations
    - `:mode` - Execution mode (precommit, prepush, ci, full)
    - `:message` - Human-readable message
    - `:metadata` - Additional metadata

  ## Returns

  - `{:ok, incident}` - Incident created successfully
  - `{:error, reason}` - Creation failed
  """
  @spec create_incident(incident_type(), map()) :: {:ok, incident()} | {:error, term()}
  def create_incident(type, details) when type in @incident_types do
    try do
      do_create_incident(type, details)
    rescue
      e -> {:error, {:creation_failed, Exception.message(e)}}
    end
  end

  def create_incident(type, _details) do
    {:error, {:invalid_type, type, @incident_types}}
  end

  @doc """
  Auto-create incident from gate result.

  Convenience function that creates an incident from a gate execution result.
  """
  @spec create_from_gate_result(atom(), map(), atom()) :: {:ok, incident()} | {:error, term()}
  def create_from_gate_result(gate, result, mode \\ :ci) do
    create_incident(:gate_failure, %{
      gate: gate,
      violations: result[:violations] || [],
      mode: mode,
      message: result[:message] || "Gate #{gate} failed",
      metadata: Map.get(result, :metadata, %{})
    })
  end

  @doc """
  Create incident for bypass attempt.
  """
  @spec create_bypass_incident(list(atom()), atom(), map()) ::
          {:ok, incident()} | {:error, term()}
  def create_bypass_incident(bypassed_gates, mode, context \\ %{}) do
    create_incident(:bypass_attempt, %{
      bypassed_gates: bypassed_gates,
      mode: mode,
      message: "Bypass attempt detected for gates: #{inspect(bypassed_gates)}",
      metadata: context
    })
  end

  @doc """
  Create incident for regression detection.
  """
  @spec create_regression_incident(atom(), map(), map()) :: {:ok, incident()} | {:error, term()}
  def create_regression_incident(gate, current_result, previous_result) do
    create_incident(:regression, %{
      gate: gate,
      current: current_result,
      previous: previous_result,
      message: "Quality regression detected in gate: #{gate}",
      mode: :ci
    })
  end

  @doc """
  List incidents with optional filtering.

  ## Options

  - `:limit` - Maximum number of incidents to return (default: 50)
  - `:type` - Filter by incident type
  - `:severity` - Filter by severity
  - `:since` - Only incidents after this DateTime
  """
  @spec list_incidents(keyword()) :: {:ok, list(incident())} | {:error, term()}
  def list_incidents(opts \\ []) do
    try do
      do_list_incidents(opts)
    rescue
      e -> {:error, {:list_failed, Exception.message(e)}}
    end
  end

  @doc """
  Get a specific incident by ID.
  """
  @spec get_incident(String.t()) :: {:ok, incident()} | {:error, :not_found | term()}
  def get_incident(incident_id) do
    path = incident_path(incident_id)

    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content, keys: :atoms) do
          {:ok, incident} -> {:ok, incident}
          {:error, reason} -> {:error, {:decode_failed, reason}}
        end

      {:error, :enoent} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, {:read_failed, reason}}
    end
  end

  @doc """
  Delete an incident by ID.
  """
  @spec delete_incident(String.t()) :: :ok | {:error, term()}
  def delete_incident(incident_id) do
    path = incident_path(incident_id)

    case File.rm(path) do
      :ok -> :ok
      {:error, :enoent} -> {:error, :not_found}
      {:error, reason} -> {:error, {:delete_failed, reason}}
    end
  end

  @doc """
  Get incident statistics.
  """
  @spec get_statistics() :: {:ok, map()} | {:error, term()}
  def get_statistics do
    case list_incidents(limit: 1000) do
      {:ok, incidents} ->
        stats = %{
          total: Enum.count(incidents),
          by_type: count_by_field(incidents, :type),
          by_severity: count_by_field(incidents, :severity),
          last_24h: count_recent(incidents, 24),
          last_7d: count_recent(incidents, 24 * 7),
          generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }

        {:ok, stats}

      error ->
        error
    end
  end

  @doc """
  Generate summary report for CI.
  """
  @spec generate_ci_summary() :: {:ok, String.t()} | {:error, term()}
  def generate_ci_summary do
    case list_incidents(limit: 100) do
      {:ok, incidents} ->
        summary = build_ci_summary(incidents)
        {:ok, summary}

      error ->
        error
    end
  end

  @doc """
  Ensure incidents directory exists.
  """
  @spec ensure_incidents_dir() :: :ok | {:error, term()}
  def ensure_incidents_dir do
    case File.mkdir_p(@incidents_dir) do
      :ok -> :ok
      {:error, reason} -> {:error, {:mkdir_failed, reason}}
    end
  end

  @doc """
  Get the incidents directory path.
  """
  @spec incidents_dir() :: String.t()
  def incidents_dir, do: @incidents_dir

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp do_create_incident(type, details) do
    # Ensure directory exists
    :ok = ensure_incidents_dir()

    # Generate incident ID
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
    timestamp_str = format_timestamp(timestamp)
    short_sha = get_short_sha()
    incident_id = "#{timestamp_str}-#{short_sha}"

    # Build incident structure
    incident = %{
      id: incident_id,
      schema_version: @schema_version,
      type: type,
      severity: Map.get(@severity_map, type, :medium),
      timestamp: DateTime.to_iso8601(timestamp),
      mode: Map.get(details, :mode) || :unknown,
      environment: build_environment_attestation(),
      violation: build_violation(type, details),
      gate_details: build_gate_details(type, details),
      remediation: build_remediation(type, details),
      metadata: build_metadata(details)
    }

    # Persist to disk
    path = incident_path(incident_id)
    json = Jason.encode!(incident, pretty: true)

    case File.write(path, json) do
      :ok ->
        Logger.warning("[SIX SIGMA INCIDENT] Created incident #{incident_id}: #{type}")
        {:ok, incident}

      {:error, reason} ->
        {:error, {:write_failed, reason}}
    end
  end

  defp do_list_incidents(opts) do
    limit = Keyword.get(opts, :limit, 50)
    type_filter = Keyword.get(opts, :type)
    severity_filter = Keyword.get(opts, :severity)
    since = Keyword.get(opts, :since)

    case File.ls(@incidents_dir) do
      {:ok, files} ->
        incidents =
          files
          |> Enum.filter(&String.ends_with?(&1, ".json"))
          |> Enum.sort(:desc)
          |> Enum.take(limit * 2)
          |> Enum.map(&load_incident/1)
          |> Enum.filter(&match?({:ok, _}, &1))
          |> Enum.map(fn {:ok, i} -> i end)
          |> filter_by_type(type_filter)
          |> filter_by_severity(severity_filter)
          |> filter_by_since(since)
          |> Enum.take(limit)

        {:ok, incidents}

      {:error, :enoent} ->
        {:ok, []}

      {:error, reason} ->
        {:error, {:list_dir_failed, reason}}
    end
  end

  defp load_incident(filename) do
    path = Path.join(@incidents_dir, filename)

    with {:ok, content} <- File.read(path),
         {:ok, incident} <- Jason.decode(content, keys: :atoms) do
      {:ok, incident}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp filter_by_type(incidents, nil), do: incidents

  defp filter_by_type(incidents, type) do
    Enum.filter(incidents, &(&1.type == type || &1.type == to_string(type)))
  end

  defp filter_by_severity(incidents, nil), do: incidents

  defp filter_by_severity(incidents, severity) do
    Enum.filter(incidents, &(&1.severity == severity || &1.severity == to_string(severity)))
  end

  defp filter_by_since(incidents, nil), do: incidents

  defp filter_by_since(incidents, since) do
    Enum.filter(incidents, fn incident ->
      case DateTime.from_iso8601(incident.timestamp) do
        {:ok, ts, _} -> DateTime.compare(ts, since) in [:gt, :eq]
        _ -> false
      end
    end)
  end

  defp incident_path(incident_id) do
    Path.join(@incidents_dir, "#{incident_id}.json")
  end

  defp format_timestamp(datetime) do
    datetime
    |> DateTime.to_iso8601(:basic)
    |> String.replace(~r/[:\-]/, "")
    |> String.slice(0, 15)
  end

  defp get_short_sha do
    case System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true) do
      {sha, 0} -> String.trim(sha)
      _ -> random_id()
    end
  end

  defp random_id do
    :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
  end

  defp build_environment_attestation do
    %{
      user: System.get_env("USER", "unknown"),
      hostname: get_hostname(),
      git_branch: get_git_info("rev-parse", ["--abbrev-ref", "HEAD"]),
      git_commit: get_git_info("rev-parse", ["--short", "HEAD"]),
      git_author: get_git_info("log", ["-1", "--format=%an"]),
      elixir_version: System.version(),
      otp_version: :erlang.system_info(:otp_release) |> to_string(),
      ci_job_id: System.get_env("CI_JOB_ID"),
      ci_pipeline_id: System.get_env("CI_PIPELINE_ID"),
      ci_project_path: System.get_env("CI_PROJECT_PATH"),
      ci_commit_ref: System.get_env("CI_COMMIT_REF_NAME"),
      working_directory: File.cwd!(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  defp build_violation(type, details) do
    base = %{
      type: type,
      message: Map.get(details, :message) || default_message(type),
      violations: Map.get(details, :violations) || []
    }

    case type do
      :contract_mismatch ->
        Map.merge(base, %{
          contract_id: Map.get(details, :contract_id),
          expected: Map.get(details, :expected),
          actual: Map.get(details, :actual)
        })

      :evidence_tamper ->
        Map.merge(base, %{
          evidence_hash: Map.get(details, :evidence_hash),
          expected_hash: Map.get(details, :expected_hash),
          tamper_location: Map.get(details, :tamper_location)
        })

      :bypass_attempt ->
        Map.merge(base, %{
          bypassed_gates: Map.get(details, :bypassed_gates) || [],
          bypass_source: Map.get(details, :bypass_source) || "unknown"
        })

      :regression ->
        Map.merge(base, %{
          gate: Map.get(details, :gate),
          current_state: Map.get(details, :current),
          previous_state: Map.get(details, :previous),
          regression_delta: calculate_regression_delta(details)
        })

      :gate_failure ->
        Map.merge(base, %{
          gate: Map.get(details, :gate),
          exit_code: Map.get(details, :exit_code),
          violation_count: Enum.count(Map.get(details, :violations) || [])
        })
    end
  end

  defp build_gate_details(:gate_failure, details) do
    %{
      gate: Map.get(details, :gate),
      category: gate_category(Map.get(details, :gate)),
      duration_ms: Map.get(details, :duration_ms),
      violations: format_violations(Map.get(details, :violations) || []),
      output: truncate_output(Map.get(details, :output))
    }
  end

  defp build_gate_details(:regression, details) do
    %{
      gate: Map.get(details, :gate),
      category: gate_category(Map.get(details, :gate)),
      current: Map.get(details, :current),
      previous: Map.get(details, :previous)
    }
  end

  defp build_gate_details(_type, _details), do: nil

  defp build_remediation(type, details) do
    %{
      suggested_action: suggested_action(type, details),
      documentation_link: documentation_link(type),
      auto_fix_available: auto_fix_available?(type),
      priority: remediation_priority(type)
    }
  end

  defp build_metadata(details) do
    base_meta = Map.get(details, :metadata) || %{}

    Map.merge(base_meta, %{
      incident_tracker_version: @schema_version,
      created_by: "Prismatic.AIAD.SixSigma.IncidentTracker"
    })
  end

  defp default_message(:contract_mismatch), do: "Contract mismatch detected"
  defp default_message(:evidence_tamper), do: "Evidence tampering detected"
  defp default_message(:bypass_attempt), do: "Unauthorized bypass attempt detected"
  defp default_message(:regression), do: "Quality regression detected"
  defp default_message(:gate_failure), do: "Quality gate failure"

  defp suggested_action(:contract_mismatch, _) do
    "Review and update contract definitions. Run `mix aiad.contracts.validate` to identify mismatches."
  end

  defp suggested_action(:evidence_tamper, _) do
    "CRITICAL: Evidence chain compromised. Investigate immediately. Review git history for unauthorized changes."
  end

  defp suggested_action(:bypass_attempt, details) do
    gates = Map.get(details, :bypassed_gates) || []
    "Remove bypass flags for gates: #{inspect(gates)}. Bypasses are logged and audited."
  end

  defp suggested_action(:regression, details) do
    "Fix regression in gate #{Map.get(details, :gate)}. Compare with previous passing state and resolve violations."
  end

  defp suggested_action(:gate_failure, details) do
    gate = Map.get(details, :gate)

    case gate do
      :compile_warnings -> "Run `mix compile --warnings-as-errors` and fix all warnings."
      :format -> "Run `mix format` to auto-fix formatting issues."
      :credo -> "Run `mix credo --strict` and address all issues."
      :tests -> "Run `mix test --failed` to identify and fix failing tests."
      :coverage -> "Increase test coverage. Run `mix test --cover` for details."
      :deps -> "Update vulnerable dependencies with `mix deps.update`."
      :security -> "Review and fix security issues. Check for hardcoded secrets."
      :deterministic -> "Clear build artifacts with `mix clean` and rebuild."
      _ -> "Review gate #{gate} output and fix violations."
    end
  end

  defp documentation_link(:contract_mismatch), do: "docs/aiad/contracts.md"
  defp documentation_link(:evidence_tamper), do: "docs/aiad/evidence-chain.md"
  defp documentation_link(:bypass_attempt), do: "docs/aiad/bypass-policy.md"
  defp documentation_link(:regression), do: "docs/aiad/regression-prevention.md"
  defp documentation_link(:gate_failure), do: "docs/aiad/quality-gates.md"

  defp auto_fix_available?(:format), do: true
  defp auto_fix_available?(:gate_failure), do: false
  defp auto_fix_available?(_), do: false

  defp remediation_priority(:evidence_tamper), do: "P0 - IMMEDIATE"
  defp remediation_priority(:bypass_attempt), do: "P0 - IMMEDIATE"
  defp remediation_priority(:contract_mismatch), do: "P1 - HIGH"
  defp remediation_priority(:regression), do: "P1 - HIGH"
  defp remediation_priority(:gate_failure), do: "P2 - NORMAL"

  defp gate_category(gate) do
    categories = %{
      compile_warnings: :critical,
      tests: :critical,
      security: :security,
      deps: :security,
      format: :quality,
      credo: :quality,
      coverage: :quality,
      deterministic: :integrity
    }

    Map.get(categories, gate, :unknown)
  end

  defp format_violations(violations) do
    violations
    |> Enum.take(20)
    |> Enum.map(fn v ->
      case v do
        %{file: file, line: line, message: msg} ->
          %{file: file, line: line, message: msg}

        %{file: file, message: msg} ->
          %{file: file, message: msg}

        %{message: msg} ->
          %{message: msg}

        other ->
          %{raw: inspect(other)}
      end
    end)
  end

  defp truncate_output(nil), do: nil

  defp truncate_output(output) when is_binary(output) do
    if String.length(output) > 5000 do
      String.slice(output, 0, 5000) <> "\n... [truncated]"
    else
      output
    end
  end

  defp truncate_output(other), do: inspect(other)

  defp calculate_regression_delta(details) do
    current = Map.get(details, :current, %{})
    previous = Map.get(details, :previous, %{})

    current_violations =
      Map.get(current, :violation_count) || Enum.count(Map.get(current, :violations, []))

    previous_violations =
      Map.get(previous, :violation_count) || Enum.count(Map.get(previous, :violations, []))

    %{
      violation_delta: current_violations - previous_violations,
      current_violations: current_violations,
      previous_violations: previous_violations
    }
  end

  defp get_hostname do
    case :inet.gethostname() do
      {:ok, hostname} -> to_string(hostname)
      _ -> "unknown"
    end
  end

  defp get_git_info(cmd, args) do
    case System.cmd("git", [cmd | args], stderr_to_stdout: true) do
      {output, 0} -> String.trim(output)
      _ -> "unknown"
    end
  end

  defp count_by_field(incidents, field) do
    incidents
    |> Enum.group_by(&Map.get(&1, field))
    |> Enum.map(fn {key, items} -> {key, Enum.count(items)} end)
    |> Map.new()
  end

  defp count_recent(incidents, hours) do
    cutoff =
      DateTime.utc_now()
      |> DateTime.add(-hours * 3600, :second)

    Enum.count(incidents, fn incident ->
      case DateTime.from_iso8601(incident.timestamp) do
        {:ok, ts, _} -> DateTime.compare(ts, cutoff) in [:gt, :eq]
        _ -> false
      end
    end)
  end

  defp build_ci_summary(incidents) do
    stats = %{
      total: Enum.count(incidents),
      critical: Enum.count(incidents, &(&1.severity == :critical || &1.severity == "critical")),
      high: Enum.count(incidents, &(&1.severity == :high || &1.severity == "high")),
      medium: Enum.count(incidents, &(&1.severity == :medium || &1.severity == "medium")),
      low: Enum.count(incidents, &(&1.severity == :low || &1.severity == "low"))
    }

    recent = Enum.take(incidents, 5)

    recent_summary =
      recent
      |> Enum.map(fn i ->
        "  - [#{i.severity}] #{i.type}: #{i.violation.message}"
      end)
      |> Enum.join("\n")

    """
    ===============================================================
    AIAD SIX SIGMA INCIDENT SUMMARY
    ===============================================================

    Total Incidents: #{stats.total}
    - Critical: #{stats.critical}
    - High: #{stats.high}
    - Medium: #{stats.medium}
    - Low: #{stats.low}

    Recent Incidents:
    #{if recent_summary == "", do: "  No incidents recorded.", else: recent_summary}

    Generated: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
    ===============================================================
    """
  end
end
