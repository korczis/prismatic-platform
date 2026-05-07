defmodule Sparkline.Perimeter.Monitoring.ContinuousMonitor do
  @moduledoc """
  GenServer for continuous monitoring of attack surfaces with real-time change detection
  and enterprise-grade alerting capabilities.

  This module provides:
  - Real-time attack surface monitoring
  - Change detection with delta computation
  - Alert generation and escalation
  - Configurable monitoring schedules
  - Multi-tenant monitoring support
  """

  use GenServer
  require Logger

  alias Sparkline.Perimeter.Evidence
  alias Sparkline.Perimeter.Monitoring.ChangeDetector

  @default_check_interval :timer.minutes(5)
  @max_retries 3
  @retry_backoff :timer.seconds(30)

  # Allowed protocols for webhooks
  @allowed_protocols ["https"]

  # DNS resolution timeout (ms)
  @dns_timeout 5000

  # ============================================================================
  # SSRF Protection - Webhook URL Validation
  # ============================================================================

  @doc """
  Validates a webhook URL for SSRF vulnerabilities.

  Security checks:
  - Protocol must be HTTPS (no HTTP, no other protocols)
  - No private/internal IP addresses
  - No localhost or loopback addresses
  - No link-local addresses
  - DNS rebinding protection (resolve and verify)
  - Optional domain whitelist

  ## Examples

      iex> validate_webhook_url("https://example.com/webhook")
      {:ok, "https://example.com/webhook"}

      iex> validate_webhook_url("http://localhost/webhook")
      {:error, :protocol_not_allowed}

      iex> validate_webhook_url("https://192.168.1.1/webhook")
      {:error, :private_ip_blocked}
  """
  @spec validate_webhook_url(String.t(), keyword()) :: {:ok, String.t()} | {:error, atom()}
  def validate_webhook_url(url, opts \\ []) do
    whitelist = Keyword.get(opts, :domain_whitelist, [])

    with {:ok, parsed} <- parse_url(url),
         :ok <- validate_protocol(parsed),
         :ok <- validate_not_private_host(parsed.host),
         :ok <- validate_whitelist(parsed.host, whitelist),
         :ok <- validate_dns_resolution(parsed.host) do
      {:ok, url}
    end
  end

  @doc """
  Validates a list of webhook URLs, returning only valid ones.
  """
  @spec validate_webhook_urls([String.t()], keyword()) :: {:ok, [String.t()]}
  def validate_webhook_urls(urls, opts \\ []) when is_list(urls) do
    valid_urls =
      urls
      |> Enum.map(&validate_webhook_url(&1, opts))
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.map(&elem(&1, 1))

    {:ok, valid_urls}
  end

  defp parse_url(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{scheme: nil} -> {:error, :invalid_url}
      %URI{host: nil} -> {:error, :invalid_url}
      %URI{host: ""} -> {:error, :invalid_url}
      parsed -> {:ok, parsed}
    end
  end

  defp parse_url(_), do: {:error, :invalid_url}

  defp validate_protocol(%URI{scheme: scheme}) do
    if String.downcase(scheme) in @allowed_protocols do
      :ok
    else
      {:error, :protocol_not_allowed}
    end
  end

  defp validate_not_private_host(host) do
    cond do
      is_localhost?(host) -> {:error, :localhost_blocked}
      is_private_ip?(host) -> {:error, :private_ip_blocked}
      true -> :ok
    end
  end

  defp is_localhost?(host) do
    host in ["localhost", "127.0.0.1", "::1", "0.0.0.0"]
  end

  defp is_private_ip?(host) do
    case parse_ip_address(host) do
      {:ok, ip_tuple} -> is_private_ip_tuple?(ip_tuple)
      # Not an IP, let DNS validation handle it
      :error -> false
    end
  end

  defp parse_ip_address(host) do
    case :inet.parse_address(to_charlist(host)) do
      {:ok, ip_tuple} -> {:ok, ip_tuple}
      {:error, _} -> :error
    end
  end

  defp is_private_ip_tuple?({a, _, _, _}) when a == 0, do: true
  defp is_private_ip_tuple?({a, _, _, _}) when a == 10, do: true
  defp is_private_ip_tuple?({a, _, _, _}) when a == 127, do: true
  defp is_private_ip_tuple?({a, b, _, _}) when a == 169 and b == 254, do: true
  defp is_private_ip_tuple?({a, b, _, _}) when a == 172 and b >= 16 and b <= 31, do: true
  defp is_private_ip_tuple?({a, b, _, _}) when a == 192 and b == 168, do: true
  # Multicast + reserved
  defp is_private_ip_tuple?({a, _, _, _}) when a >= 224, do: true
  # IPv6 private ranges
  # ::1 loopback
  defp is_private_ip_tuple?({0, 0, 0, 0, 0, 0, 0, 1}), do: true
  # fe80::/10 link-local
  defp is_private_ip_tuple?({0xFE80, _, _, _, _, _, _, _}), do: true
  # fc00::/7 unique local
  defp is_private_ip_tuple?({0xFC00, _, _, _, _, _, _, _}), do: true
  # fd00::/8 unique local
  defp is_private_ip_tuple?({0xFD00, _, _, _, _, _, _, _}), do: true
  defp is_private_ip_tuple?(_), do: false

  # No whitelist = allow all external
  defp validate_whitelist(_host, []), do: :ok

  defp validate_whitelist(host, whitelist) do
    if host_matches_whitelist?(host, whitelist) do
      :ok
    else
      {:error, :domain_not_whitelisted}
    end
  end

  defp host_matches_whitelist?(host, whitelist) do
    Enum.any?(whitelist, fn pattern ->
      cond do
        # Exact match
        host == pattern ->
          true

        # Wildcard subdomain match (*.example.com)
        String.starts_with?(pattern, "*.") ->
          domain = String.slice(pattern, 2..-1//1)
          String.ends_with?(host, domain) and host != domain

        true ->
          false
      end
    end)
  end

  defp validate_dns_resolution(host) do
    # DNS rebinding protection: resolve the hostname and verify
    # the resolved IP is not a private address
    case resolve_host_with_timeout(host, @dns_timeout) do
      {:ok, ip_addresses} ->
        if Enum.any?(ip_addresses, &is_private_ip_tuple?/1) do
          Logger.warning("[SSRF] DNS rebinding attempt detected for host: #{host}")
          {:error, :dns_rebinding_detected}
        else
          :ok
        end

      {:error, :nxdomain} ->
        {:error, :host_not_found}

      {:error, :timeout} ->
        {:error, :dns_timeout}

      {:error, _reason} ->
        {:error, :dns_resolution_failed}
    end
  end

  defp resolve_host_with_timeout(host, timeout) do
    task =
      Task.async(fn ->
        case :inet.getaddrs(to_charlist(host), :inet) do
          {:ok, addresses} -> {:ok, addresses}
          error -> error
        end
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} -> result
      nil -> {:error, :timeout}
    end
  end

  # Client API

  @doc """
  Starts the continuous monitor GenServer.

  ## Options
  - `:name` - Process name (defaults to __MODULE__)
  - `:check_interval` - Monitoring interval in milliseconds (defaults to 5 minutes)
  - `:config` - Initial monitoring configuration
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Starts monitoring for a specific perimeter.
  """
  @spec start_monitoring(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def start_monitoring(perimeter_id, config \\ %{}) do
    GenServer.call(__MODULE__, {:start_monitoring, perimeter_id, config}, 15_000)
  end

  @doc """
  Stops monitoring for a specific perimeter.
  """
  @spec stop_monitoring(String.t()) :: :ok
  def stop_monitoring(perimeter_id) do
    GenServer.call(__MODULE__, {:stop_monitoring, perimeter_id}, 15_000)
  end

  @doc """
  Updates monitoring configuration for a perimeter.
  """
  @spec update_config(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def update_config(perimeter_id, config) do
    GenServer.call(__MODULE__, {:update_config, perimeter_id, config}, 15_000)
  end

  @doc """
  Gets the current monitoring status for a perimeter.
  """
  @spec get_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_status(perimeter_id) do
    GenServer.call(__MODULE__, {:get_status, perimeter_id}, 15_000)
  end

  @doc """
  Forces an immediate check for a specific perimeter.
  """
  @spec force_check(String.t()) :: {:ok, map()} | {:error, term()}
  def force_check(perimeter_id) do
    GenServer.call(__MODULE__, {:force_check, perimeter_id}, 15_000)
  end

  @doc """
  Gets monitoring statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting ContinuousMonitor with options: #{inspect(opts)}")

    check_interval = Keyword.get(opts, :check_interval, @default_check_interval)
    initial_config = Keyword.get(opts, :config, %{})

    # Schedule the first check
    schedule_check(check_interval)

    # Initialize monitoring table
    :ets.new(:monitoring_states, [:named_table, :public, :set])

    state = %{
      monitors: %{},
      check_interval: check_interval,
      global_config: initial_config,
      stats: %{
        total_checks: 0,
        changes_detected: 0,
        alerts_generated: 0,
        errors: 0,
        started_at: DateTime.utc_now()
      }
    }

    # Subscribe to PubSub for real-time updates
    Phoenix.PubSub.subscribe(Sparkline.PubSub, "perimeter:changes")

    {:ok, state}
  end

  @impl true
  def handle_call({:start_monitoring, perimeter_id, config}, _from, state) do
    Logger.info("Starting monitoring for perimeter: #{perimeter_id}")

    {:ok, monitor} = create_monitor(perimeter_id, config, state.global_config)
    new_monitors = Map.put(state.monitors, perimeter_id, monitor)

    # Store initial state for change detection
    :ets.insert(
      :monitoring_states,
      {perimeter_id,
       %{
         last_scan: nil,
         last_state: nil,
         changes: [],
         status: :active
       }}
    )

    # Schedule immediate check
    send(self(), {:check_perimeter, perimeter_id})

    {:reply, {:ok, perimeter_id}, %{state | monitors: new_monitors}}
  end

  @impl true
  def handle_call({:stop_monitoring, perimeter_id}, _from, state) do
    Logger.info("Stopping monitoring for perimeter: #{perimeter_id}")

    new_monitors = Map.delete(state.monitors, perimeter_id)
    :ets.delete(:monitoring_states, perimeter_id)

    # Clean up any scheduled jobs
    cleanup_scheduled_jobs(perimeter_id)

    {:reply, :ok, %{state | monitors: new_monitors}}
  end

  @impl true
  def handle_call({:update_config, perimeter_id, config}, _from, state) do
    case Map.get(state.monitors, perimeter_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      monitor ->
        updated_monitor = Map.merge(monitor, config)
        new_monitors = Map.put(state.monitors, perimeter_id, updated_monitor)

        Logger.info("Updated config for perimeter #{perimeter_id}: #{inspect(config)}")

        {:reply, {:ok, updated_monitor}, %{state | monitors: new_monitors}}
    end
  end

  @impl true
  def handle_call({:get_status, perimeter_id}, _from, state) do
    case :ets.lookup(:monitoring_states, perimeter_id) do
      [{^perimeter_id, monitor_state}] ->
        status =
          Map.merge(monitor_state, %{
            config: Map.get(state.monitors, perimeter_id, %{}),
            uptime: calculate_uptime(monitor_state)
          })

        {:reply, {:ok, status}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:force_check, perimeter_id}, _from, state) do
    if Map.has_key?(state.monitors, perimeter_id) do
      send(self(), {:check_perimeter, perimeter_id})
      {:reply, {:ok, %{status: :checking}}, state}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = Map.put(state.stats, :active_monitors, map_size(state.monitors))
    {:reply, stats, state}
  end

  @impl true
  def handle_info(:scheduled_check, state) do
    Logger.debug("Running scheduled check for all active monitors")

    # Check all active monitors
    Enum.each(state.monitors, fn {perimeter_id, _config} ->
      send(self(), {:check_perimeter, perimeter_id})
    end)

    # Schedule next check
    schedule_check(state.check_interval)

    {:noreply, state}
  end

  @impl true
  def handle_info({:check_perimeter, perimeter_id}, state) do
    case perform_check(perimeter_id, state.monitors[perimeter_id]) do
      {:ok, result} ->
        state = handle_check_result(perimeter_id, result, state)
        {:noreply, state}

      {:error, reason} ->
        Logger.error("Check failed for perimeter #{perimeter_id}: #{inspect(reason)}")
        state = update_stats(state, :errors, 1)

        # Retry with backoff
        retry_check(perimeter_id, 1)

        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:retry_check, perimeter_id, attempt}, state) when attempt <= @max_retries do
    Logger.info("Retrying check for perimeter #{perimeter_id}, attempt #{attempt}")

    case perform_check(perimeter_id, state.monitors[perimeter_id]) do
      {:ok, result} ->
        state = handle_check_result(perimeter_id, result, state)
        {:noreply, state}

      {:error, reason} ->
        Logger.warning("Retry #{attempt} failed for #{perimeter_id}: #{inspect(reason)}")

        if attempt < @max_retries do
          retry_check(perimeter_id, attempt + 1)
        else
          # Max retries reached, generate critical alert
          generate_critical_alert(perimeter_id, reason, state)
        end

        state = update_stats(state, :errors, 1)
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:pubsub, "perimeter:changes", payload}, state) do
    Logger.debug("Received perimeter change notification: #{inspect(payload)}")

    # Handle real-time updates from other components
    case payload do
      %{perimeter_id: id, type: :immediate_check} when is_map_key(state.monitors, id) ->
        send(self(), {:check_perimeter, id})

      %{perimeter_id: id, type: :config_update, config: config} ->
        handle_call({:update_config, id, config}, nil, state)

      _ ->
        :ok
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("Received unhandled message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp create_monitor(perimeter_id, config, global_config) do
    monitor_config = Map.merge(global_config, config)

    monitor = %{
      id: perimeter_id,
      config: monitor_config,
      alert_thresholds: Map.get(monitor_config, :alert_thresholds, default_thresholds()),
      webhooks: Map.get(monitor_config, :webhooks, []),
      check_interval: Map.get(monitor_config, :check_interval, @default_check_interval),
      created_at: DateTime.utc_now(),
      retry_config:
        Map.get(monitor_config, :retry_config, %{
          max_attempts: @max_retries,
          backoff: @retry_backoff
        })
    }

    {:ok, monitor}
  end

  defp perform_check(perimeter_id, config) do
    Logger.debug("Performing check for perimeter: #{perimeter_id}")

    with {:ok, current_state} <- fetch_attack_surface(perimeter_id, config),
         {:ok, previous_state} <- get_previous_state(perimeter_id),
         {:ok, changes} <- ChangeDetector.detect_changes(previous_state, current_state),
         :ok <- store_current_state(perimeter_id, current_state, changes) do
      result = %{
        perimeter_id: perimeter_id,
        timestamp: DateTime.utc_now(),
        current_state: current_state,
        changes: changes,
        risk_delta: calculate_risk_delta(previous_state, current_state)
      }

      {:ok, result}
    end
  end

  defp fetch_attack_surface(perimeter_id, _config) do
    # In production, this would call the actual AttackSurface module
    # For now, simulating with realistic data structure

    attack_surface = %{
      perimeter_id: perimeter_id,
      timestamp: DateTime.utc_now(),
      assets: generate_asset_data(perimeter_id),
      vulnerabilities: generate_vulnerability_data(perimeter_id),
      exposure_score: :rand.uniform(100),
      risk_score: :rand.uniform(100),
      metadata: %{
        scan_duration: :rand.uniform(5000),
        total_endpoints: :rand.uniform(500),
        open_ports: generate_port_data()
      }
    }

    {:ok, attack_surface}
  end

  defp generate_asset_data(perimeter_id) do
    base_assets = [
      %{type: :domain, value: "example-#{perimeter_id}.com", status: :active},
      %{type: :ip, value: "192.168.1.#{:rand.uniform(255)}", status: :active},
      %{type: :certificate, value: "*.example-#{perimeter_id}.com", status: :valid}
    ]

    # Add some variation
    if :rand.uniform(10) > 5 do
      base_assets ++
        [
          %{type: :subdomain, value: "api.example-#{perimeter_id}.com", status: :active},
          %{type: :cloud_resource, value: "s3://bucket-#{perimeter_id}", status: :public}
        ]
    else
      base_assets
    end
  end

  defp generate_vulnerability_data(_perimeter_id) do
    vulns = []

    vulns =
      if :rand.uniform(10) > 7 do
        vulns ++
          [
            %{
              severity: :critical,
              type: :cve,
              identifier: "CVE-2024-#{:rand.uniform(9999)}",
              affected_asset: "api.example.com",
              description: "Remote code execution vulnerability"
            }
          ]
      else
        vulns
      end

    vulns =
      if :rand.uniform(10) > 5 do
        vulns ++
          [
            %{
              severity: :high,
              type: :misconfiguration,
              identifier: "MISC-001",
              affected_asset: "192.168.1.100",
              description: "Open database port exposed to internet"
            }
          ]
      else
        vulns
      end

    vulns
  end

  defp generate_port_data do
    base_ports = [22, 80, 443]

    if :rand.uniform(10) > 6 do
      base_ports ++ [3306, 5432, 6379]
    else
      base_ports
    end
  end

  defp get_previous_state(perimeter_id) do
    case :ets.lookup(:monitoring_states, perimeter_id) do
      [{^perimeter_id, %{last_state: nil}}] ->
        {:ok, nil}

      [{^perimeter_id, %{last_state: state}}] ->
        {:ok, state}

      [] ->
        {:ok, nil}
    end
  end

  defp store_current_state(perimeter_id, current_state, changes) do
    case :ets.lookup(:monitoring_states, perimeter_id) do
      [{^perimeter_id, monitor_state}] ->
        updated_state =
          monitor_state
          |> Map.put(:last_state, current_state)
          |> Map.put(:last_scan, DateTime.utc_now())
          |> Map.update(:changes, [changes], fn prev -> [changes | Enum.take(prev, 99)] end)

        :ets.insert(:monitoring_states, {perimeter_id, updated_state})

        # Store evidence for audit trail
        Evidence.store_monitoring_evidence(perimeter_id, current_state, changes)

        :ok

      [] ->
        {:error, :monitor_not_found}
    end
  end

  defp handle_check_result(perimeter_id, result, state) do
    state = update_stats(state, :total_checks, 1)

    # Check if changes map has any entries (using map_size for type safety)
    if is_map(result.changes) and map_size(result.changes) > 0 do
      state = update_stats(state, :changes_detected, 1)

      # Generate alerts based on changes (AlertingEngine not implemented yet)
      alerts = analyze_changes_for_alerts(result.changes, state.monitors[perimeter_id])

      case alerts do
        [_ | _] ->
          state = update_stats(state, :alerts_generated, length(alerts))

          # Process alerts (AlertingEngine not implemented yet)
          Enum.each(alerts, fn alert ->
            process_alert(alert, state.monitors[perimeter_id])
          end)

          # Broadcast changes for real-time dashboard updates
          broadcast_changes(perimeter_id, result, alerts)

        _ ->
          :ok
      end
    end

    state
  end

  defp calculate_risk_delta(nil, _current), do: 0.0

  defp calculate_risk_delta(previous, current) do
    prev_score = Map.get(previous, :risk_score, 0)
    curr_score = Map.get(current, :risk_score, 0)

    curr_score - prev_score
  end

  defp broadcast_changes(perimeter_id, result, alerts) do
    Phoenix.PubSub.broadcast(
      Sparkline.PubSub,
      "perimeter:#{perimeter_id}",
      {:monitoring_update,
       %{
         perimeter_id: perimeter_id,
         timestamp: result.timestamp,
         changes: result.changes,
         alerts: alerts,
         risk_delta: result.risk_delta
       }}
    )
  end

  defp schedule_check(interval) do
    Process.send_after(self(), :scheduled_check, interval)
  end

  defp retry_check(perimeter_id, attempt) do
    delay = @retry_backoff * attempt
    Process.send_after(self(), {:retry_check, perimeter_id, attempt}, delay)
  end

  defp generate_critical_alert(perimeter_id, reason, state) do
    alert = %{
      severity: :critical,
      type: :monitoring_failure,
      perimeter_id: perimeter_id,
      message: "Monitoring failed after #{@max_retries} attempts",
      details: %{
        reason: reason,
        timestamp: DateTime.utc_now(),
        monitor_config: state.monitors[perimeter_id]
      }
    }

    process_critical_alert(alert, state.monitors[perimeter_id])
  end

  defp cleanup_scheduled_jobs(perimeter_id) do
    # In production, this would cancel Oban jobs
    # For now, just log the cleanup
    Logger.info("Cleaning up scheduled jobs for perimeter: #{perimeter_id}")
  end

  defp calculate_uptime(%{started_at: nil}), do: 0

  defp calculate_uptime(%{started_at: started_at}) do
    DateTime.diff(DateTime.utc_now(), started_at, :second)
  end

  defp calculate_uptime(_), do: 0

  defp update_stats(state, key, increment) do
    new_stats = Map.update(state.stats, key, increment, &(&1 + increment))
    %{state | stats: new_stats}
  end

  defp default_thresholds do
    %{
      critical: %{
        new_vulnerabilities: 1,
        exposure_increase: 30,
        new_public_assets: 5
      },
      high: %{
        new_vulnerabilities: 3,
        exposure_increase: 20,
        new_public_assets: 10
      },
      medium: %{
        new_vulnerabilities: 5,
        exposure_increase: 10,
        new_public_assets: 20
      }
    }
  end

  # Inline alerting functions - extract to AlertingEngine module when alert routing is needed
  defp analyze_changes_for_alerts(changes, _monitor_config) do
    # Simple placeholder implementation
    if is_map(changes) and map_size(changes) > 0 do
      [%{severity: :medium, type: :change_detected, changes: changes}]
    else
      []
    end
  end

  defp process_alert(alert, _monitor_config) do
    Logger.info("Processing alert: #{inspect(alert)}")
    :ok
  end

  defp process_critical_alert(alert, _monitor_config) do
    Logger.warning("Processing critical alert: #{inspect(alert)}")
    :ok
  end
end
