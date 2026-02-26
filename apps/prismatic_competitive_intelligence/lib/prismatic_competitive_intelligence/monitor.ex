defmodule PrismaticCompetitiveIntelligence.Monitor do
  @moduledoc """
  Real-time competitive monitoring system.

  Continuously monitors major cybersecurity vendors for strategic changes,
  product announcements, pricing updates, acquisition activities, and
  technology developments.

  ## Monitored Vendors

  - CrowdStrike (endpoint security leader)
  - SentinelOne (AI-powered security)
  - Palo Alto Networks (network security)
  - Fortinet (unified security)
  - Check Point (advanced threat prevention)
  - Rapid7 (vulnerability management)
  - Qualys (cloud security)
  - Tenable (exposure management)
  - Splunk (security analytics)
  - IBM Security (enterprise security)

  ## Monitoring Sources

  - SEC filings (earnings, strategic announcements)
  - Product release notes and documentation
  - Pricing page changes
  - Job postings (strategic hiring patterns)
  - Patent filings
  - Conference presentations and demos
  - Social media and press releases
  - Customer case studies and testimonials
  """

  use GenServer
  require Logger

  alias PrismaticCompetitiveIntelligence.Monitor.{
    DataSource,
    Collector,
    Analyzer,
    AlertManager
  }

  # Vendor configurations
  @vendors %{
    crowdstrike: %{
      name: "CrowdStrike",
      ticker: "CRWD",
      domain: "crowdstrike.com",
      api_endpoints: [
        "https://www.crowdstrike.com/products/",
        "https://www.crowdstrike.com/pricing/",
        "https://docs.crowdstrike.com/"
      ],
      monitoring_frequency: :hourly,
      priority: :high
    },
    sentinelone: %{
      name: "SentinelOne",
      ticker: "S",
      domain: "sentinelone.com",
      api_endpoints: [
        "https://www.sentinelone.com/products/",
        "https://www.sentinelone.com/pricing/",
        "https://docs.sentinelone.com/"
      ],
      monitoring_frequency: :hourly,
      priority: :high
    },
    palo_alto: %{
      name: "Palo Alto Networks",
      ticker: "PANW",
      domain: "paloaltonetworks.com",
      api_endpoints: [
        "https://www.paloaltonetworks.com/products/",
        "https://www.paloaltonetworks.com/prisma/",
        "https://docs.paloaltonetworks.com/"
      ],
      monitoring_frequency: :hourly,
      priority: :high
    }
  }

  defstruct [
    :active_monitors,
    :monitoring_status,
    :data_sources,
    :last_update,
    :alerts,
    :metrics
  ]

  ## Public API

  @doc """
  Start monitoring specified vendors.
  """
  @spec start_monitoring(list(atom())) :: {:ok, map()} | {:error, term()}
  def start_monitoring(vendors) when is_list(vendors) do
    GenServer.call(__MODULE__, {:start_monitoring, vendors})
  end

  @doc """
  Stop monitoring for specified vendors.
  """
  @spec stop_monitoring(list(atom())) :: {:ok, map()} | {:error, term()}
  def stop_monitoring(vendors) when is_list(vendors) do
    GenServer.call(__MODULE__, {:stop_monitoring, vendors})
  end

  @doc """
  Get current monitoring status.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc """
  Get latest intelligence data for a vendor.
  """
  @spec get_vendor_data(atom()) :: {:ok, map()} | {:error, term()}
  def get_vendor_data(vendor) when is_atom(vendor) do
    GenServer.call(__MODULE__, {:get_vendor_data, vendor})
  end

  @doc """
  Configure monitoring parameters for a vendor.
  """
  @spec configure_vendor(atom(), map()) :: :ok | {:error, term()}
  def configure_vendor(vendor, config) when is_atom(vendor) and is_map(config) do
    GenServer.call(__MODULE__, {:configure_vendor, vendor, config})
  end

  ## GenServer Implementation

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      active_monitors: MapSet.new(),
      monitoring_status: :stopped,
      data_sources: %{},
      last_update: nil,
      alerts: [],
      metrics: %{
        total_requests: 0,
        successful_requests: 0,
        failed_requests: 0,
        average_response_time: 0.0
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:start_monitoring, vendors}, _from, state) do
    Logger.info("Starting competitive monitoring for vendors: #{inspect(vendors)}")

    # Validate vendors
    valid_vendors = Enum.filter(vendors, &Map.has_key?(@vendors, &1))
    invalid_vendors = vendors -- valid_vendors

    if length(invalid_vendors) > 0 do
      Logger.warning("Invalid vendors: #{inspect(invalid_vendors)}")
    end

    # Initialize data sources for valid vendors
    data_sources =
      valid_vendors
      |> Enum.reduce(state.data_sources, fn vendor, acc ->
        vendor_config = @vendors[vendor]
        Map.put(acc, vendor, initialize_data_source(vendor, vendor_config))
      end)

    # Start monitoring processes
    active_monitors = MapSet.union(state.active_monitors, MapSet.new(valid_vendors))

    # Schedule periodic data collection
    Enum.each(valid_vendors, &schedule_collection/1)

    new_state = %{
      state
      | active_monitors: active_monitors,
        monitoring_status: :monitoring,
        data_sources: data_sources,
        last_update: DateTime.utc_now()
    }

    result = %{
      active_monitors: MapSet.size(active_monitors),
      status: :monitoring,
      valid_vendors: valid_vendors,
      invalid_vendors: invalid_vendors
    }

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:stop_monitoring, vendors}, _from, state) do
    Logger.info("Stopping competitive monitoring for vendors: #{inspect(vendors)}")

    # Remove vendors from active monitoring
    active_monitors = MapSet.difference(state.active_monitors, MapSet.new(vendors))

    # Cancel scheduled collections
    Enum.each(vendors, &cancel_collection/1)

    # Update monitoring status
    monitoring_status =
      if MapSet.size(active_monitors) == 0, do: :stopped, else: :monitoring

    new_state = %{
      state
      | active_monitors: active_monitors,
        monitoring_status: monitoring_status,
        last_update: DateTime.utc_now()
    }

    result = %{
      active_monitors: MapSet.size(active_monitors),
      status: monitoring_status,
      stopped_vendors: vendors
    }

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      active_monitors: MapSet.to_list(state.active_monitors),
      monitoring_status: state.monitoring_status,
      last_update: state.last_update,
      metrics: state.metrics,
      alerts_count: length(state.alerts)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_vendor_data, vendor}, _from, state) do
    case Map.get(state.data_sources, vendor) do
      nil ->
        {:reply, {:error, :vendor_not_monitored}, state}

      data_source ->
        data = DataSource.get_latest_data(data_source)
        {:reply, {:ok, data}, state}
    end
  end

  @impl true
  def handle_call({:configure_vendor, vendor, config}, _from, state) do
    if MapSet.member?(state.active_monitors, vendor) do
      # Update vendor configuration
      updated_data_sources =
        Map.update!(state.data_sources, vendor, fn data_source ->
          DataSource.update_config(data_source, config)
        end)

      new_state = %{state | data_sources: updated_data_sources}
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :vendor_not_monitored}, state}
    end
  end

  @impl true
  def handle_info({:collect_data, vendor}, state) do
    Logger.debug("Collecting data for vendor: #{vendor}")

    if MapSet.member?(state.active_monitors, vendor) do
      case Map.get(state.data_sources, vendor) do
        nil ->
          Logger.error("No data source found for vendor: #{vendor}")
          {:noreply, state}

        data_source ->
          # Perform data collection
          case DataSource.collect_data(data_source) do
            {:ok, new_data} ->
              # Update metrics
              updated_metrics = update_metrics(state.metrics, :success)

              # Check for significant changes
              alerts =
                case Analyzer.detect_changes(vendor, new_data) do
                  {:ok, []} -> state.alerts
                  {:ok, changes} -> state.alerts ++ create_alerts(vendor, changes)
                  {:error, _} -> state.alerts
                end

              # Schedule next collection
              schedule_collection(vendor)

              new_state = %{
                state
                | metrics: updated_metrics,
                  alerts: alerts,
                  last_update: DateTime.utc_now()
              }

              {:noreply, new_state}

            {:error, reason} ->
              Logger.error("Data collection failed for #{vendor}: #{inspect(reason)}")

              updated_metrics = update_metrics(state.metrics, :failure)
              new_state = %{state | metrics: updated_metrics}

              # Retry collection after delay
              schedule_collection(vendor, :retry)

              {:noreply, new_state}
          end
      end
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp initialize_data_source(vendor, config) do
    DataSource.new(%{
      vendor: vendor,
      name: config.name,
      domain: config.domain,
      endpoints: config.api_endpoints,
      frequency: config.monitoring_frequency,
      priority: config.priority,
      collectors: [
        Collector.WebScraper,
        Collector.SECFilings,
        Collector.JobPostings,
        Collector.PatentFilings,
        Collector.SocialMedia
      ]
    })
  end

  defp schedule_collection(vendor, type \\ :normal) do
    delay =
      case type do
        :normal -> get_collection_interval(vendor)
        :retry -> 5_000  # 5 seconds for retry
      end

    Process.send_after(self(), {:collect_data, vendor}, delay)
  end

  defp cancel_collection(vendor) do
    # Implementation would cancel any scheduled collections
    # This is a simplified version
    Logger.debug("Cancelled collection scheduling for: #{vendor}")
  end

  defp get_collection_interval(vendor) do
    case @vendors[vendor][:monitoring_frequency] do
      :hourly -> 3_600_000   # 1 hour
      :daily -> 86_400_000   # 24 hours
      _ -> 3_600_000         # Default to 1 hour
    end
  end

  defp update_metrics(metrics, result) do
    total = metrics.total_requests + 1
    successful = if result == :success, do: metrics.successful_requests + 1, else: metrics.successful_requests
    failed = if result == :failure, do: metrics.failed_requests + 1, else: metrics.failed_requests

    %{
      total_requests: total,
      successful_requests: successful,
      failed_requests: failed,
      average_response_time: metrics.average_response_time  # Would be updated with actual timing
    }
  end

  defp create_alerts(vendor, changes) do
    Enum.map(changes, fn change ->
      %{
        id: generate_alert_id(),
        vendor: vendor,
        type: change.type,
        severity: change.severity,
        message: change.message,
        timestamp: DateTime.utc_now(),
        data: change.data
      }
    end)
  end

  defp generate_alert_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end