defmodule PrismaticSecurity.ContinuousValidator do
  @moduledoc """
  Continuous validation monitoring system for open source repositories.

  This GenServer continuously monitors public repositories to ensure no private
  code or sensitive information leaks occur over time. It runs periodic scans,
  monitors for new commits, and provides automated alerts and remediation.

  ## Features

  - Periodic full repository scans
  - Real-time commit monitoring via webhooks
  - Automated alerting on policy violations
  - Integration with IP leakage scanner
  - Remediation recommendations and automation
  - Compliance reporting and audit trails

  ## Usage

      # Start the validator for a repository
      {:ok, pid} = ContinuousValidator.start_link(repo_config)

      # Add a repository to monitor
      ContinuousValidator.add_repository(pid, %{
        name: "prismatic-sdk-public",
        path: "/path/to/repo",
        remote_url: "git@github.com:company/prismatic-sdk-public.git",
        scan_frequency: :daily,
        alert_threshold: :high
      })

      # Trigger immediate scan
      ContinuousValidator.scan_repository(pid, "prismatic-sdk-public")
  """

  use GenServer
  require Logger

  alias PrismaticSecurity.IPLeakageScanner
  alias PrismaticSecurity.AlertManager
  alias PrismaticSecurity.ComplianceReporter

  @type repository_config :: %{
          name: String.t(),
          path: String.t(),
          remote_url: String.t(),
          branch: String.t(),
          scan_frequency: :hourly | :daily | :weekly,
          alert_threshold: :critical | :high | :medium | :low,
          enabled: boolean(),
          last_scan: DateTime.t() | nil,
          last_commit: String.t() | nil
        }

  @type validator_state :: %{
          repositories: %{String.t() => repository_config()},
          scan_timer: reference() | nil,
          webhook_server: pid() | nil,
          alert_manager: pid() | nil,
          compliance_reporter: pid() | nil,
          config: map()
        }

  @default_config %{
    scan_interval_ms: 60_000,  # 1 minute check interval
    max_concurrent_scans: 3,
    webhook_port: 4567,
    alert_retention_days: 30,
    compliance_report_frequency: :weekly
  }

  # Client API

  @doc """
  Start the continuous validator with optional configuration.
  """
  @spec start_link(map()) :: GenServer.on_start()
  def start_link(config \\ %{}) do
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  @doc """
  Add a repository to continuous monitoring.
  """
  @spec add_repository(pid(), repository_config()) :: :ok | {:error, String.t()}
  def add_repository(pid \\ __MODULE__, repo_config) do
    GenServer.call(pid, {:add_repository, repo_config})
  end

  @doc """
  Remove a repository from monitoring.
  """
  @spec remove_repository(pid(), String.t()) :: :ok | {:error, String.t()}
  def remove_repository(pid \\ __MODULE__, repo_name) do
    GenServer.call(pid, {:remove_repository, repo_name})
  end

  @doc """
  List all monitored repositories.
  """
  @spec list_repositories(pid()) :: [repository_config()]
  def list_repositories(pid \\ __MODULE__) do
    GenServer.call(pid, :list_repositories)
  end

  @doc """
  Trigger an immediate scan of a specific repository.
  """
  @spec scan_repository(pid(), String.t()) :: {:ok, map()} | {:error, String.t()}
  def scan_repository(pid \\ __MODULE__, repo_name) do
    GenServer.call(pid, {:scan_repository, repo_name}, 120_000)
  end

  @doc """
  Get the current status of the validator.
  """
  @spec get_status(pid()) :: map()
  def get_status(pid \\ __MODULE__) do
    GenServer.call(pid, :get_status)
  end

  @doc """
  Update configuration for a repository.
  """
  @spec update_repository(pid(), String.t(), map()) :: :ok | {:error, String.t()}
  def update_repository(pid \\ __MODULE__, repo_name, updates) do
    GenServer.call(pid, {:update_repository, repo_name, updates})
  end

  @doc """
  Enable or disable monitoring for a repository.
  """
  @spec toggle_repository(pid(), String.t(), boolean()) :: :ok | {:error, String.t()}
  def toggle_repository(pid \\ __MODULE__, repo_name, enabled) do
    GenServer.call(pid, {:toggle_repository, repo_name, enabled})
  end

  # Server Implementation

  @impl GenServer
  def init(config) do
    Logger.info("Starting Prismatic Security Continuous Validator")

    merged_config = Map.merge(@default_config, config)

    # Start dependent services
    {:ok, alert_manager} = AlertManager.start_link()
    {:ok, compliance_reporter} = ComplianceReporter.start_link()

    # Schedule periodic scans
    timer = schedule_scan_cycle(merged_config.scan_interval_ms)

    state = %{
      repositories: %{},
      scan_timer: timer,
      webhook_server: nil,
      alert_manager: alert_manager,
      compliance_reporter: compliance_reporter,
      config: merged_config
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:add_repository, repo_config}, _from, state) do
    case validate_repository_config(repo_config) do
      :ok ->
        repo_name = repo_config.name
        updated_config = Map.merge(default_repository_config(), repo_config)

        new_repositories = Map.put(state.repositories, repo_name, updated_config)
        new_state = %{state | repositories: new_repositories}

        Logger.info("Added repository to monitoring: #{repo_name}")
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:remove_repository, repo_name}, _from, state) do
    case Map.has_key?(state.repositories, repo_name) do
      true ->
        new_repositories = Map.delete(state.repositories, repo_name)
        new_state = %{state | repositories: new_repositories}
        Logger.info("Removed repository from monitoring: #{repo_name}")
        {:reply, :ok, new_state}

      false ->
        {:reply, {:error, "Repository not found: #{repo_name}"}, state}
    end
  end

  @impl GenServer
  def handle_call(:list_repositories, _from, state) do
    repos = Map.values(state.repositories)
    {:reply, repos, state}
  end

  @impl GenServer
  def handle_call({:scan_repository, repo_name}, _from, state) do
    case Map.get(state.repositories, repo_name) do
      nil ->
        {:reply, {:error, "Repository not found: #{repo_name}"}, state}

      repo_config ->
        result = perform_repository_scan(repo_config)

        # Update last scan time
        updated_config = Map.put(repo_config, :last_scan, DateTime.utc_now())
        new_repositories = Map.put(state.repositories, repo_name, updated_config)
        new_state = %{state | repositories: new_repositories}

        {:reply, result, new_state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      total_repositories: map_size(state.repositories),
      enabled_repositories: count_enabled_repositories(state.repositories),
      last_scan_cycle: get_last_scan_cycle(),
      alert_manager_status: AlertManager.get_status(state.alert_manager),
      uptime: get_uptime()
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call({:update_repository, repo_name, updates}, _from, state) do
    case Map.get(state.repositories, repo_name) do
      nil ->
        {:reply, {:error, "Repository not found: #{repo_name}"}, state}

      repo_config ->
        updated_config = Map.merge(repo_config, updates)

        case validate_repository_config(updated_config) do
          :ok ->
            new_repositories = Map.put(state.repositories, repo_name, updated_config)
            new_state = %{state | repositories: new_repositories}
            {:reply, :ok, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl GenServer
  def handle_call({:toggle_repository, repo_name, enabled}, _from, state) do
    case Map.get(state.repositories, repo_name) do
      nil ->
        {:reply, {:error, "Repository not found: #{repo_name}"}, state}

      repo_config ->
        updated_config = Map.put(repo_config, :enabled, enabled)
        new_repositories = Map.put(state.repositories, repo_name, updated_config)
        new_state = %{state | repositories: new_repositories}

        action = if enabled, do: "enabled", else: "disabled"
        Logger.info("Repository #{action}: #{repo_name}")

        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  def handle_info(:scan_cycle, state) do
    Logger.debug("Starting periodic scan cycle")

    # Scan repositories that need scanning
    repositories_to_scan = get_repositories_needing_scan(state.repositories)

    Enum.each(repositories_to_scan, fn {repo_name, repo_config} ->
      Task.start(fn ->
        Logger.info("Scanning repository: #{repo_name}")
        perform_repository_scan(repo_config)
      end)
    end)

    # Schedule next scan cycle
    timer = schedule_scan_cycle(state.config.scan_interval_ms)
    new_state = %{state | scan_timer: timer}

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:webhook, payload}, state) do
    Logger.debug("Received webhook payload")

    {:ok, repo_name, commit_info} = parse_webhook_payload(payload)
    handle_repository_update(repo_name, commit_info, state)
  end

  @impl GenServer
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl GenServer
  def terminate(reason, state) do
    Logger.info("Shutting down Continuous Validator: #{inspect(reason)}")

    # Cancel scan timer
    if state.scan_timer do
      Process.cancel_timer(state.scan_timer)
    end

    # Stop dependent services
    if state.alert_manager do
      GenServer.stop(state.alert_manager)
    end

    if state.compliance_reporter do
      GenServer.stop(state.compliance_reporter)
    end

    :ok
  end

  # Private Helper Functions

  defp default_repository_config do
    %{
      name: "",
      path: "",
      remote_url: "",
      branch: "main",
      scan_frequency: :daily,
      alert_threshold: :high,
      enabled: true,
      last_scan: nil,
      last_commit: nil
    }
  end

  defp validate_repository_config(config) do
    required_fields = [:name, :path, :remote_url]

    missing_fields = Enum.filter(required_fields, fn field ->
      not Map.has_key?(config, field) or is_nil(Map.get(config, field)) or Map.get(config, field) == ""
    end)

    case missing_fields do
      [] ->
        # Check if path exists
        if File.exists?(config.path) do
          :ok
        else
          {:error, "Repository path does not exist: #{config.path}"}
        end

      fields ->
        {:error, "Missing required fields: #{Enum.join(fields, ", ")}"}
    end
  end

  defp perform_repository_scan(repo_config) do
    Logger.info("Performing scan on repository: #{repo_config.name}")

    start_time = System.monotonic_time(:millisecond)

    case IPLeakageScanner.scan_repository(repo_config.path) do
      {:ok, scan_result} ->
        end_time = System.monotonic_time(:millisecond)
        duration_ms = end_time - start_time

        # Process scan results
        process_scan_results(repo_config, scan_result)

        enhanced_result = Map.put(scan_result, :repository, repo_config.name)
        enhanced_result = Map.put(enhanced_result, :scan_duration_ms, duration_ms)

        {:ok, enhanced_result}

      {:error, reason} ->
        Logger.error("Repository scan failed for #{repo_config.name}: #{reason}")
        {:error, reason}
    end
  end

  defp process_scan_results(repo_config, scan_result) do
    case scan_result.status do
      :blocked ->
        Logger.error("CRITICAL: Repository #{repo_config.name} has critical IP leakage issues")

        # Send immediate alert
        AlertManager.send_alert(
          :critical,
          "IP Leakage Detection",
          "Critical issues detected in repository: #{repo_config.name}",
          %{
            repository: repo_config.name,
            critical_count: scan_result.summary.critical_count,
            findings: scan_result.findings
          }
        )

        # Consider automated remediation if configured
        maybe_trigger_remediation(repo_config, scan_result)

      :warning ->
        if repo_config.alert_threshold in [:high, :medium, :low] do
          Logger.warning("WARNING: Repository #{repo_config.name} has high-severity findings")

          AlertManager.send_alert(
            :warning,
            "IP Leakage Warning",
            "High-severity findings in repository: #{repo_config.name}",
            %{
              repository: repo_config.name,
              high_count: scan_result.summary.high_count,
              findings: scan_result.findings
            }
          )
        end

      :pass ->
        Logger.info("Repository scan passed: #{repo_config.name}")
    end

    # Update compliance reporting
    ComplianceReporter.record_scan_result(repo_config.name, scan_result)
  end

  defp maybe_trigger_remediation(repo_config, scan_result) do
    # This would implement automated remediation based on configuration
    # For now, just log what would be done
    Logger.info("Automated remediation recommended for #{repo_config.name}")

    remediation_actions = generate_remediation_plan(scan_result.findings)
    Logger.debug("Remediation plan: #{inspect(remediation_actions)}")
  end

  defp generate_remediation_plan(findings) do
    Enum.map(findings, fn finding ->
      case {finding.category, finding.severity} do
        {:credentials, :critical} ->
          %{
            action: :remove_content,
            file: finding.file_path,
            line: finding.line_number,
            recommendation: "Remove hardcoded credential immediately"
          }

        {:infrastructure, :critical} ->
          %{
            action: :replace_with_variable,
            file: finding.file_path,
            line: finding.line_number,
            recommendation: "Replace with environment variable"
          }

        {:confidential, :high} ->
          %{
            action: :remove_content,
            file: finding.file_path,
            line: finding.line_number,
            recommendation: "Remove confidential content"
          }

        _ ->
          %{
            action: :manual_review,
            file: finding.file_path,
            line: finding.line_number,
            recommendation: finding.recommendation
          }
      end
    end)
  end

  defp get_repositories_needing_scan(repositories) do
    now = DateTime.utc_now()

    Enum.filter(repositories, fn {_name, repo_config} ->
      repo_config.enabled and needs_scan?(repo_config, now)
    end)
  end

  defp needs_scan?(repo_config, now) do
    case repo_config.last_scan do
      nil ->
        true

      last_scan ->
        interval_seconds = case repo_config.scan_frequency do
          :hourly -> 3600
          :daily -> 86400
          :weekly -> 604800
        end

        DateTime.diff(now, last_scan) >= interval_seconds
    end
  end

  defp schedule_scan_cycle(interval_ms) do
    Process.send_after(self(), :scan_cycle, interval_ms)
  end

  defp count_enabled_repositories(repositories) do
    Enum.count(repositories, fn {_name, config} -> config.enabled end)
  end

  defp get_last_scan_cycle do
    # This would be tracked in state if needed
    DateTime.utc_now()
  end

  defp get_uptime do
    # This would track actual uptime
    System.monotonic_time(:second)
  end

  defp handle_repository_update(repo_name, _commit_info, state) do
    case Map.get(state.repositories, repo_name) do
      nil ->
        Logger.warning("Received webhook for unknown repository: #{repo_name}")
        {:noreply, state}

      repo_config ->
        Logger.info("Repository updated via webhook: #{repo_name}")

        # Trigger immediate scan for webhook updates
        Task.start(fn ->
          perform_repository_scan(repo_config)
        end)

        {:noreply, state}
    end
  end

  defp parse_webhook_payload(_payload) do
    # This would parse GitHub/GitLab webhook payloads
    # For now, return a simple success
    {:ok, "unknown", %{}}
  end
end