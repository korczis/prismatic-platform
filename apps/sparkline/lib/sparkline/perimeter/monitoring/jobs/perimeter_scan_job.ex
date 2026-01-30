defmodule Sparkline.Perimeter.Monitoring.Jobs.PerimeterScanJob do
  @moduledoc """
  Oban job for scheduled perimeter scanning and monitoring.

  This job:
  - Executes scheduled attack surface scans
  - Triggers change detection analysis
  - Generates alerts for discovered issues
  - Updates monitoring dashboards
  """

  use Oban.Worker,
    queue: :monitoring,
    priority: 2,
    max_attempts: 3,
    tags: ["monitoring", "perimeter", "scan"]

  require Logger

  alias Sparkline.Perimeter.Monitoring.ContinuousMonitor

  @impl Oban.Worker
  def perform(%Oban.Job{args: args}) do
    perimeter_id = Map.fetch!(args, "perimeter_id")
    scan_type = Map.get(args, "scan_type", "scheduled")

    Logger.info("Starting #{scan_type} perimeter scan for: #{perimeter_id}")

    with :ok <- validate_perimeter(perimeter_id),
         {:ok, result} <- execute_scan(perimeter_id, scan_type),
         :ok <- process_results(perimeter_id, result),
         :ok <- schedule_next_scan(perimeter_id, args) do
      Logger.info("Completed perimeter scan for: #{perimeter_id}")
      :ok
    else
      {:error, reason} = error ->
        Logger.error("Perimeter scan failed for #{perimeter_id}: #{inspect(reason)}")
        error
    end
  end

  @impl Oban.Worker
  def timeout(_job), do: :timer.minutes(10)

  # Private Functions

  defp validate_perimeter(perimeter_id) do
    case ContinuousMonitor.get_status(perimeter_id) do
      {:ok, %{status: :active}} -> :ok
      {:ok, %{status: status}} -> {:error, {:invalid_status, status}}
      {:error, :not_found} -> {:error, :perimeter_not_found}
      error -> error
    end
  end

  defp execute_scan(perimeter_id, scan_type) do
    start_time = System.monotonic_time(:millisecond)

    result =
      case scan_type do
        "full" -> perform_full_scan(perimeter_id)
        "incremental" -> perform_incremental_scan(perimeter_id)
        "scheduled" -> perform_scheduled_scan(perimeter_id)
        "emergency" -> perform_emergency_scan(perimeter_id)
        _ -> {:error, :unknown_scan_type}
      end

    scan_duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, scan_result} ->
        enriched_result = Map.put(scan_result, :scan_duration_ms, scan_duration)
        {:ok, enriched_result}

      error ->
        error
    end
  end

  defp perform_full_scan(perimeter_id) do
    Logger.debug("Executing full scan for perimeter: #{perimeter_id}")

    # Comprehensive scan of all assets
    with {:ok, domains} <- scan_domains(perimeter_id),
         {:ok, ips} <- scan_ip_ranges(perimeter_id),
         {:ok, certificates} <- scan_certificates(perimeter_id),
         {:ok, cloud_assets} <- scan_cloud_resources(perimeter_id),
         {:ok, vulnerabilities} <- scan_vulnerabilities(perimeter_id),
         {:ok, exposures} <- calculate_exposure(perimeter_id) do
      {:ok,
       %{
         type: :full,
         timestamp: DateTime.utc_now(),
         domains: domains,
         ips: ips,
         certificates: certificates,
         cloud_assets: cloud_assets,
         vulnerabilities: vulnerabilities,
         exposures: exposures
       }}
    end
  end

  defp perform_incremental_scan(perimeter_id) do
    Logger.debug("Executing incremental scan for perimeter: #{perimeter_id}")

    # Quick scan of known assets for changes
    with {:ok, changed_assets} <- detect_asset_changes(perimeter_id),
         {:ok, new_vulnerabilities} <- scan_new_vulnerabilities(perimeter_id),
         {:ok, exposure_delta} <- calculate_exposure_delta(perimeter_id) do
      {:ok,
       %{
         type: :incremental,
         timestamp: DateTime.utc_now(),
         changed_assets: changed_assets,
         new_vulnerabilities: new_vulnerabilities,
         exposure_delta: exposure_delta
       }}
    end
  end

  defp perform_scheduled_scan(perimeter_id) do
    # Standard scheduled scan - balance between speed and thoroughness
    Logger.debug("Executing scheduled scan for perimeter: #{perimeter_id}")

    with {:ok, critical_assets} <- scan_critical_assets(perimeter_id),
         {:ok, vulnerabilities} <- scan_vulnerabilities(perimeter_id, :high_priority),
         {:ok, exposure} <- calculate_exposure(perimeter_id) do
      {:ok,
       %{
         type: :scheduled,
         timestamp: DateTime.utc_now(),
         critical_assets: critical_assets,
         vulnerabilities: vulnerabilities,
         exposure: exposure
       }}
    end
  end

  defp perform_emergency_scan(perimeter_id) do
    # Fast, focused scan for incident response
    Logger.debug("Executing emergency scan for perimeter: #{perimeter_id}")

    with {:ok, active_threats} <- detect_active_threats(perimeter_id),
         {:ok, critical_vulns} <- scan_critical_vulnerabilities(perimeter_id) do
      {:ok,
       %{
         type: :emergency,
         timestamp: DateTime.utc_now(),
         active_threats: active_threats,
         critical_vulnerabilities: critical_vulns,
         requires_immediate_action: length(active_threats) > 0
       }}
    end
  end

  defp process_results(perimeter_id, result) do
    # Trigger monitor to process the scan results
    case ContinuousMonitor.force_check(perimeter_id) do
      {:ok, _} ->
        broadcast_scan_complete(perimeter_id, result)
        :ok

      error ->
        error
    end
  end

  defp schedule_next_scan(perimeter_id, args) do
    if Map.get(args, "recurring", true) do
      interval = Map.get(args, "interval_minutes", 60)

      _next_args =
        args
        |> Map.put("perimeter_id", perimeter_id)
        |> Map.put("scan_type", "scheduled")

      %{perimeter_id: perimeter_id}
      |> __MODULE__.new(schedule_in: {interval, :minutes})
      |> Oban.insert()

      Logger.debug("Scheduled next scan for #{perimeter_id} in #{interval} minutes")
    end

    :ok
  end

  defp broadcast_scan_complete(perimeter_id, result) do
    Phoenix.PubSub.broadcast(
      Sparkline.PubSub,
      "perimeter:#{perimeter_id}",
      {:scan_complete,
       %{
         perimeter_id: perimeter_id,
         timestamp: DateTime.utc_now(),
         result: result
       }}
    )
  end

  # Scanning Functions (Simulated for now)

  defp scan_domains(perimeter_id) do
    # In production, would use DNS enumeration, subdomain discovery, etc.
    domains = [
      %{domain: "example-#{perimeter_id}.com", status: :active},
      %{domain: "api.example-#{perimeter_id}.com", status: :active},
      %{domain: "admin.example-#{perimeter_id}.com", status: :inactive}
    ]

    {:ok, domains}
  end

  defp scan_ip_ranges(_perimeter_id) do
    # In production, would scan IP ranges, check open ports, services
    ips = [
      %{ip: "192.168.1.#{:rand.uniform(255)}", ports: [80, 443], status: :active},
      %{ip: "10.0.0.#{:rand.uniform(255)}", ports: [22], status: :active}
    ]

    {:ok, ips}
  end

  defp scan_certificates(perimeter_id) do
    # In production, would check SSL certificates, expiration, validity
    certs = [
      %{
        domain: "*.example-#{perimeter_id}.com",
        issuer: "Let's Encrypt",
        expires: DateTime.add(DateTime.utc_now(), 90 * 24 * 3600, :second),
        status: :valid
      }
    ]

    {:ok, certs}
  end

  defp scan_cloud_resources(perimeter_id) do
    # In production, would scan AWS, Azure, GCP resources
    resources = [
      %{type: :s3_bucket, name: "data-#{perimeter_id}", visibility: :private},
      %{type: :ec2_instance, id: "i-#{:rand.uniform(999_999)}", status: :running}
    ]

    {:ok, resources}
  end

  defp scan_vulnerabilities(_perimeter_id, _priority \\ :all) do
    # In production, would use vulnerability scanners, CVE databases
    vulns =
      if :rand.uniform(10) > 7 do
        [
          %{
            severity: :high,
            cve: "CVE-2024-#{:rand.uniform(9999)}",
            affected: "nginx/1.18.0",
            description: "Remote code execution"
          }
        ]
      else
        []
      end

    {:ok, vulns}
  end

  defp scan_critical_vulnerabilities(perimeter_id) do
    # Fast scan for critical issues only
    scan_vulnerabilities(perimeter_id, :critical)
  end

  defp scan_new_vulnerabilities(perimeter_id) do
    # Check for newly disclosed vulnerabilities
    scan_vulnerabilities(perimeter_id, :new)
  end

  defp calculate_exposure(_perimeter_id) do
    # Calculate overall exposure score
    score = :rand.uniform(100)
    {:ok, %{score: score, factors: ["public_assets", "open_ports", "vulnerabilities"]}}
  end

  defp calculate_exposure_delta(_perimeter_id) do
    # Calculate change in exposure since last scan
    # -10 to +10
    delta = :rand.uniform(20) - 10
    {:ok, %{delta: delta, direction: if(delta > 0, do: :increasing, else: :decreasing)}}
  end

  defp detect_asset_changes(perimeter_id) do
    # Detect changes in known assets
    changes = %{
      new: [],
      removed: [],
      modified: [%{asset: "api.example-#{perimeter_id}.com", change: "new_endpoint"}]
    }

    {:ok, changes}
  end

  defp scan_critical_assets(perimeter_id) do
    # Focus on business-critical assets
    assets = [
      %{name: "production-api-#{perimeter_id}", status: :healthy, risk: :low}
    ]

    {:ok, assets}
  end

  defp detect_active_threats(_perimeter_id) do
    # Check for active exploitation attempts
    # Empty for simulation
    threats = []
    {:ok, threats}
  end
end
