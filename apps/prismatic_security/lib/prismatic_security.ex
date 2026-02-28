defmodule PrismaticSecurity do
  @moduledoc """
  PrismaticSecurity - Comprehensive IP Protection System

  This module provides the main API for the Prismatic Security system,
  which offers comprehensive intellectual property protection for
  selective open source releases.

  ## Key Features

  - **IP Leakage Prevention**: Multi-layer pattern detection and blocking
  - **Continuous Monitoring**: 24/7 surveillance of public repositories
  - **Safe Extraction**: Secure pipeline for releasing selected modules
  - **Compliance Reporting**: Audit trails and regulatory compliance
  - **Real-time Alerting**: Immediate notification of security incidents

  ## Quick Start

      # Scan for IP leakage
      {:ok, result} = PrismaticSecurity.scan_repository("/path/to/repo")

      # Start continuous monitoring
      {:ok, _pid} = PrismaticSecurity.start_monitoring()

      # Add repository to monitoring
      :ok = PrismaticSecurity.monitor_repository(%{
        name: "my-repo",
        path: "/path/to/repo",
        remote_url: "git@github.com:user/repo.git"
      })

  ## Security Guarantees

  - **Zero Critical Leaks**: No hardcoded credentials or production URLs
  - **Continuous Compliance**: 24/7 monitoring with automated alerts
  - **Complete Audit Trails**: Full logging for regulatory requirements
  - **Performance Optimized**: <1% impact on development workflow
  """

  alias PrismaticSecurity.IPLeakageScanner
  alias PrismaticSecurity.ContinuousValidator
  alias PrismaticSecurity.AlertManager
  alias PrismaticSecurity.ComplianceReporter

  @doc """
  Scan a repository for IP leakage risks.

  ## Examples

      {:ok, result} = PrismaticSecurity.scan_repository("/path/to/repo")
      {:ok, result} = PrismaticSecurity.scan_repository("/path/to/repo", staged_only: true)

  ## Options

  - `:staged_only` - Only scan git staged files (default: false)
  - `:confidence_threshold` - Minimum confidence to report (default: 0.7)
  - `:include_low_severity` - Include low severity findings (default: false)
  """
  @spec scan_repository(String.t(), keyword()) ::
          {:ok, IPLeakageScanner.scan_result()} | {:error, String.t()}
  def scan_repository(repo_path, opts \\ []) do
    IPLeakageScanner.scan_repository(repo_path, opts)
  end

  @doc """
  Scan specific modules for safe extraction to open source.

  ## Examples

      {:ok, result} = PrismaticSecurity.scan_extraction(
        ["apps/my_app/lib/my_module.ex"],
        "/path/to/target/repo"
      )
  """
  @spec scan_extraction(list(String.t()), String.t(), keyword()) ::
          {:ok, IPLeakageScanner.scan_result()} | {:error, String.t()}
  def scan_extraction(source_modules, target_repo, opts \\ []) do
    IPLeakageScanner.scan_extraction(source_modules, target_repo, opts)
  end

  @doc """
  Start the continuous monitoring system.

  ## Examples

      {:ok, pid} = PrismaticSecurity.start_monitoring()
  """
  @spec start_monitoring(map()) :: GenServer.on_start()
  def start_monitoring(config \\ %{}) do
    ContinuousValidator.start_link(config)
  end

  @doc """
  Add a repository to continuous monitoring.

  ## Examples

      :ok = PrismaticSecurity.monitor_repository(%{
        name: "my-repo",
        path: "/path/to/repo",
        remote_url: "git@github.com:user/repo.git",
        scan_frequency: :daily,
        alert_threshold: :high
      })
  """
  @spec monitor_repository(map()) :: :ok | {:error, String.t()}
  def monitor_repository(repo_config) do
    ContinuousValidator.add_repository(repo_config)
  end

  @doc """
  Remove a repository from monitoring.

  ## Examples

      :ok = PrismaticSecurity.stop_monitoring_repository("my-repo")
  """
  @spec stop_monitoring_repository(String.t()) :: :ok | {:error, String.t()}
  def stop_monitoring_repository(repo_name) do
    ContinuousValidator.remove_repository(repo_name)
  end

  @doc """
  Trigger an immediate scan of a monitored repository.

  ## Examples

      {:ok, result} = PrismaticSecurity.scan_monitored_repository("my-repo")
  """
  @spec scan_monitored_repository(String.t()) ::
          {:ok, map()} | {:error, String.t()}
  def scan_monitored_repository(repo_name) do
    ContinuousValidator.scan_repository(repo_name)
  end

  @doc """
  Send a security alert.

  ## Examples

      PrismaticSecurity.send_alert(:critical, "IP Leakage", "Details", %{repo: "my-repo"})
  """
  @spec send_alert(atom(), String.t(), String.t(), map()) :: :ok
  def send_alert(level, title, description, context \\ %{}) do
    AlertManager.send_alert(level, title, description, context)
    :ok
  end

  @doc """
  Get current monitoring status.

  ## Examples

      status = PrismaticSecurity.get_monitoring_status()
  """
  @spec get_monitoring_status() :: map()
  def get_monitoring_status do
    ContinuousValidator.get_status()
  end

  @doc """
  Generate a compliance report for a specific period.

  ## Examples

      {:ok, report} = PrismaticSecurity.generate_compliance_report(
        ~D[2024-01-01],
        ~D[2024-01-31]
      )
  """
  @spec generate_compliance_report(DateTime.t(), DateTime.t(), keyword()) ::
          {:ok, map()} | {:error, String.t()}
  def generate_compliance_report(period_start, period_end, opts \\ []) do
    ComplianceReporter.generate_report(period_start, period_end, opts)
  end

  @doc """
  Export audit trail in specified format.

  ## Examples

      {:ok, data} = PrismaticSecurity.export_audit_trail(:json)
      {:ok, csv_data} = PrismaticSecurity.export_audit_trail(:csv)
  """
  @spec export_audit_trail(:json | :csv | :xml) :: {:ok, String.t()} | {:error, String.t()}
  def export_audit_trail(format \\ :json) do
    ComplianceReporter.export_audit_trail(format)
  end

  @doc """
  Get version information for the security system.
  """
  @spec version() :: String.t()
  def version do
    case Application.spec(:prismatic_security, :vsn) do
      vsn when is_list(vsn) -> List.to_string(vsn)
      _ -> "1.0.0"
    end
  end

  @doc """
  Get system health status.
  """
  @spec health_check() :: :ok | {:error, String.t()}
  def health_check do
    # Basic health checks
    with :ok <- check_application_running(),
         :ok <- check_core_services() do
      :ok
    else
      error -> error
    end
  end

  # Private helper functions

  defp check_application_running do
    case Application.started_applications() |> List.keyfind(:prismatic_security, 0) do
      {:prismatic_security, _desc, _vsn} -> :ok
      _ -> {:error, "PrismaticSecurity application not running"}
    end
  end

  defp check_core_services do
    # Check if core services are available
    services = [AlertManager, ComplianceReporter]

    healthy_services = Enum.count(services, fn service ->
      case GenServer.whereis(service) do
        pid when is_pid(pid) -> true
        _ -> false
      end
    end)

    if healthy_services == length(services) do
      :ok
    else
      {:error, "#{length(services) - healthy_services} core services unavailable"}
    end
  end
end