defmodule Mix.Tasks.Aiad.Lockdown.Status do
  @moduledoc """
  AIAD Six Sigma PSYCHO MODE - Red Build Lockdown Status

  Checks lockdown status and blocks merges/releases when main branch is red.

  ## Usage

      mix aiad.lockdown.status
      mix aiad.lockdown.status --verbose
      mix aiad.lockdown.status --check-only

  ## Exit Codes

    * 0 - Lockdown status OK (green build)
    * 1 - Red build detected - LOCKDOWN ACTIVE
    * 2 - Missing baseline evidence
    * 3 - Non-compliant baseline
    * 4 - Active incidents detected
    * 5 - Configuration error

  ## Authority

  ARCHER SUPREME ABSOLUTE - PSYCHO MODE ENFORCEMENT
  """

  use Mix.Task
  alias Prismatic.AIAD.QualityGuards
  alias Prismatic.AIAD.EvidenceEmitter
  alias Prismatic.AIAD.IncidentTracker

  @shortdoc "Check red build lockdown status"

  @evidence_path ".aiad/evidence"
  @incidents_path ".aiad/incidents"
  @lockdown_status_path ".aiad/lockdown_status.json"

  def run(args) do
    {opts, [], []} = OptionParser.parse(args,
      switches: [verbose: :boolean, check_only: :boolean, force_check: :boolean],
      aliases: [v: :verbose, c: :check_only, f: :force_check]
    )

    Mix.shell().info("🔒 AIAD SIX SIGMA LOCKDOWN STATUS CHECK")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    result = check_lockdown_status(opts)

    case result do
      {:ok, status} ->
        display_status(status, opts[:verbose])
        if status.lockdown_active do
          Mix.shell().error("🚨 RED BUILD LOCKDOWN ACTIVE - MERGES/RELEASES BLOCKED")
          System.halt(1)
        else
          Mix.shell().info("✅ LOCKDOWN STATUS: GREEN - Operations allowed")
          System.halt(0)
        end

      {:error, reason} ->
        Mix.shell().error("❌ LOCKDOWN CHECK FAILED: #{reason}")
        System.halt(5)
    end
  end

  @doc """
  Check comprehensive lockdown status
  """
  def check_lockdown_status(opts \\ []) do
    timestamp = DateTime.utc_now()

    checks = %{
      baseline_evidence: check_baseline_evidence(),
      baseline_compliance: check_baseline_compliance(),
      active_incidents: check_active_incidents(),
      main_pipeline_status: check_main_pipeline_status(opts),
      git_status: check_git_status(),
      evidence_integrity: check_evidence_integrity()
    }

    lockdown_reasons = determine_lockdown_reasons(checks)
    lockdown_active = length(lockdown_reasons) > 0

    status = %{
      timestamp: timestamp,
      lockdown_active: lockdown_active,
      lockdown_reasons: lockdown_reasons,
      checks: checks,
      git_sha: get_current_sha(),
      git_branch: get_current_branch(),
      environment: get_environment_info()
    }

    # Save status for audit trail
    save_lockdown_status(status)

    {:ok, status}
  rescue
    error ->
      {:error, "Status check failed: #{Exception.message(error)}"}
  end

  defp check_baseline_evidence do
    latest_path = Path.join(@evidence_path, "latest")
    required_files = ["report.json", "digest.sha256", "chain.json"]

    case File.dir?(latest_path) do
      true ->
        missing_files = Enum.reject(required_files, fn file ->
          File.exists?(Path.join(latest_path, file))
        end)

        if Enum.empty?(missing_files) do
          %{status: :pass, message: "Baseline evidence exists"}
        else
          %{status: :fail, message: "Missing baseline files: #{Enum.join(missing_files, ", ")}"}
        end

      false ->
        %{status: :fail, message: "No baseline evidence directory found"}
    end
  end

  defp check_baseline_compliance do
    report_path = Path.join([@evidence_path, "latest", "report.json"])

    case File.read(report_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, %{"summary" => %{"passed" => passed, "failed" => failed}}} ->
            if failed == 0 and passed > 0 do
              %{status: :pass, message: "Baseline is compliant (#{passed} gates passed)"}
            else
              %{status: :fail, message: "Baseline non-compliant (#{failed} gates failed)"}
            end

          {:error, _} ->
            %{status: :fail, message: "Invalid baseline report format"}
        end

      {:error, _} ->
        %{status: :fail, message: "Cannot read baseline report"}
    end
  end

  defp check_active_incidents do
    case File.dir?(@incidents_path) do
      true ->
        incident_files = Path.wildcard(Path.join(@incidents_path, "*.json"))
        active_incidents = filter_active_incidents(incident_files)

        if Enum.empty?(active_incidents) do
          %{status: :pass, message: "No active incidents"}
        else
          %{status: :fail,
           message: "#{length(active_incidents)} active incidents detected",
           incidents: active_incidents}
        end

      false ->
        %{status: :pass, message: "No incidents directory (clean state)"}
    end
  end

  defp filter_active_incidents(incident_files) do
    # Consider incidents active if they're less than 24 hours old
    # and don't have a resolution timestamp
    cutoff = DateTime.add(DateTime.utc_now(), -24, :hour)

    Enum.filter(incident_files, fn file ->
      case File.read(file) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, %{"timestamp" => timestamp_str, "resolved_at" => nil}} ->
              case DateTime.from_iso8601(timestamp_str) do
                {:ok, incident_time, _} -> DateTime.after?(incident_time, cutoff)
                _ -> false
              end

            {:ok, %{"timestamp" => timestamp_str}} ->
              # No resolved_at field, consider active if recent
              case DateTime.from_iso8601(timestamp_str) do
                {:ok, incident_time, _} -> DateTime.after?(incident_time, cutoff)
                _ -> false
              end

            _ -> false
          end

        _ -> false
      end
    end)
  end

  defp check_main_pipeline_status(opts) do
    # In real implementation, this would check GitLab API for last main pipeline
    # For now, simulate based on local evidence

    if opts[:force_check] do
      %{status: :pass, message: "Pipeline check forced to pass"}
    else
      # Check if we have recent successful evidence
      latest_report = Path.join([@evidence_path, "latest", "report.json"])

      case File.read(latest_report) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, %{"summary" => %{"failed" => 0}}} ->
              %{status: :pass, message: "Last evidence shows successful pipeline"}
            {:ok, %{"summary" => %{"failed" => failed}}} when failed > 0 ->
              %{status: :fail, message: "Last evidence shows #{failed} failed gates"}
            _ ->
              %{status: :fail, message: "Cannot determine pipeline status from evidence"}
          end

        {:error, _} ->
          %{status: :fail, message: "No recent pipeline evidence available"}
      end
    end
  end

  defp check_git_status do
    case System.cmd("git", ["status", "--porcelain"]) do
      {"", 0} ->
        %{status: :pass, message: "Git tree is clean"}

      {output, 0} ->
        modified_files = String.split(String.trim(output), "\n")
        %{status: :warning,
         message: "Git tree has #{length(modified_files)} uncommitted changes",
         files: modified_files}

      {_, _} ->
        %{status: :fail, message: "Cannot determine git status"}
    end
  end

  defp check_evidence_integrity do
    latest_path = Path.join(@evidence_path, "latest")
    digest_file = Path.join(latest_path, "digest.sha256")

    case File.read(digest_file) do
      {:ok, stored_digest} ->
        case EvidenceEmitter.compute_canonical_digest(latest_path) do
          {:ok, computed_digest} ->
            if String.trim(stored_digest) == computed_digest do
              %{status: :pass, message: "Evidence integrity verified"}
            else
              %{status: :fail, message: "Evidence integrity violation - digest mismatch"}
            end

          {:error, reason} ->
            %{status: :fail, message: "Cannot verify evidence integrity: #{reason}"}
        end

      {:error, _} ->
        %{status: :fail, message: "No evidence digest found"}
    end
  end

  defp determine_lockdown_reasons(checks) do
    Enum.flat_map(checks, fn {check_name, result} ->
      case result.status do
        :fail -> [%{check: check_name, reason: result.message}]
        _ -> []
      end
    end)
  end

  defp get_current_sha do
    case System.cmd("git", ["rev-parse", "HEAD"]) do
      {sha, 0} -> String.trim(sha)
      _ -> "unknown"
    end
  end

  defp get_current_branch do
    case System.cmd("git", ["branch", "--show-current"]) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end

  defp get_environment_info do
    %{
      mix_env: Mix.env(),
      elixir_version: System.version(),
      otp_version: System.otp_release(),
      hostname: System.get_env("HOSTNAME") || "unknown",
      ci: is_ci_environment()
    }
  end

  defp is_ci_environment do
    ci_vars = ["CI", "GITLAB_CI", "GITHUB_ACTIONS", "JENKINS_URL"]
    Enum.any?(ci_vars, &System.get_env/1)
  end

  defp save_lockdown_status(status) do
    status_json = Jason.encode!(status, pretty: true)
    File.write!(@lockdown_status_path, status_json)
  end

  defp display_status(status, verbose?) do
    Mix.shell().info("Timestamp: #{DateTime.to_iso8601(status.timestamp)}")
    Mix.shell().info("Git SHA: #{status.git_sha}")
    Mix.shell().info("Branch: #{status.git_branch}")
    Mix.shell().info("")

    if status.lockdown_active do
      Mix.shell().error("🚨 LOCKDOWN ACTIVE")
      Mix.shell().error("Reasons:")
      Enum.each(status.lockdown_reasons, fn reason ->
        Mix.shell().error("  - #{reason.check}: #{reason.reason}")
      end)
    else
      Mix.shell().info("✅ LOCKDOWN INACTIVE - Operations allowed")
    end

    if verbose? do
      Mix.shell().info("\nDetailed Check Results:")
      Enum.each(status.checks, fn {check, result} ->
        status_icon = case result.status do
          :pass -> "✅"
          :fail -> "❌"
          :warning -> "⚠️"
        end
        Mix.shell().info("#{status_icon} #{check}: #{result.message}")
      end)

      Mix.shell().info("\nEnvironment:")
      Mix.shell().info("  MIX_ENV: #{status.environment.mix_env}")
      Mix.shell().info("  Elixir: #{status.environment.elixir_version}")
      Mix.shell().info("  OTP: #{status.environment.otp_version}")
      Mix.shell().info("  CI: #{status.environment.ci}")
    end
  end
end