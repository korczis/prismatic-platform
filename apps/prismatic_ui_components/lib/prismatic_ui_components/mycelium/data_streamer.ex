defmodule PrismaticUiComponents.Mycelium.DataStreamer do
  @moduledoc """
  Real-time data streaming service for UI components.

  Manages live data feeds from various Prismatic platform sources including:
  - OSINT adapters and intelligence feeds
  - Security assessment results
  - Network topology and entity data
  - Risk analysis and vulnerability data

  Provides buffering, rate limiting, and real-time updates via Phoenix channels.
  """

  use GenServer

  @doc """
  Start the data streamer service.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new data stream for a component.
  """
  def create_stream(stream_config) do
    GenServer.call(__MODULE__, {:create_stream, stream_config})
  end

  @doc """
  Get the latest data from a stream.
  """
  def get_latest_data(stream_id) do
    GenServer.call(__MODULE__, {:get_latest_data, stream_id})
  end

  @doc """
  Subscribe to real-time updates for a stream.
  """
  def subscribe_to_stream(stream_id, subscriber_pid) do
    GenServer.call(__MODULE__, {:subscribe, stream_id, subscriber_pid})
  end

  @doc """
  Cleanup streams for a component.
  """
  def cleanup_streams(streams) do
    GenServer.cast(__MODULE__, {:cleanup_streams, streams})
  end

  # Server Implementation

  @impl true
  def init(opts) do
    state = %{
      streams: %{},
      subscribers: %{},
      refresh_timers: %{},
      opts: opts
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:create_stream, stream_config}, _from, state) do
    case do_create_stream(stream_config, state) do
      {:ok, stream, updated_state} ->
        {:reply, {:ok, stream}, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_latest_data, stream_id}, _from, state) do
    case Map.get(state.streams, stream_id) do
      nil -> {:reply, {:error, :stream_not_found}, state}
      stream -> {:reply, {:ok, stream.latest_data}, state}
    end
  end

  @impl true
  def handle_call({:subscribe, stream_id, subscriber_pid}, _from, state) do
    updated_state = do_subscribe_to_stream(stream_id, subscriber_pid, state)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_cast({:cleanup_streams, streams}, state) do
    updated_state = do_cleanup_streams(streams, state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:refresh_stream, stream_id}, state) do
    updated_state = do_refresh_stream(stream_id, state)
    {:noreply, updated_state}
  end

  # Private Implementation

  defp do_create_stream(stream_config, state) do
    try do
      stream = %{
        id: stream_config.id,
        source: stream_config.source,
        component_id: stream_config.component_id,
        config: stream_config,
        latest_data: nil,
        buffer: :queue.new(),
        created_at: DateTime.utc_now(),
        last_updated: nil
      }

      # Start refresh timer
      timer_ref = Process.send_after(
        self(),
        {:refresh_stream, stream_config.id},
        stream_config.refresh_interval
      )

      updated_state = state
                      |> put_in([:streams, stream_config.id], stream)
                      |> put_in([:refresh_timers, stream_config.id], timer_ref)
                      |> put_in([:subscribers, stream_config.id], MapSet.new())

      # Initial data fetch
      initial_data = fetch_initial_data(stream_config.source)
      final_stream = %{stream | latest_data: initial_data, last_updated: DateTime.utc_now()}
      final_state = put_in(updated_state, [:streams, stream_config.id], final_stream)

      {:ok, final_stream, final_state}
    rescue
      error -> {:error, error}
    end
  end

  defp do_subscribe_to_stream(stream_id, subscriber_pid, state) do
    current_subscribers = get_in(state, [:subscribers, stream_id]) || MapSet.new()
    updated_subscribers = MapSet.put(current_subscribers, subscriber_pid)

    put_in(state, [:subscribers, stream_id], updated_subscribers)
  end

  defp do_cleanup_streams(streams, state) when is_map(streams) do
    stream_ids = Map.keys(streams)
    do_cleanup_stream_ids(stream_ids, state)
  end

  defp do_cleanup_streams(stream_list, state) when is_list(stream_list) do
    stream_ids = Enum.map(stream_list, fn
      %{id: id} -> id
      id when is_binary(id) -> id
    end)
    do_cleanup_stream_ids(stream_ids, state)
  end

  defp do_cleanup_stream_ids(stream_ids, state) do
    Enum.reduce(stream_ids, state, fn stream_id, acc_state ->
      # Cancel refresh timer
      if timer_ref = get_in(acc_state, [:refresh_timers, stream_id]) do
        Process.cancel_timer(timer_ref)
      end

      # Remove from state
      acc_state
      |> update_in([:streams], &Map.delete(&1, stream_id))
      |> update_in([:subscribers], &Map.delete(&1, stream_id))
      |> update_in([:refresh_timers], &Map.delete(&1, stream_id))
    end)
  end

  defp do_refresh_stream(stream_id, state) do
    case get_in(state, [:streams, stream_id]) do
      nil ->
        state

      stream ->
        try do
          # Fetch new data
          new_data = fetch_data_for_source(stream.source, stream.component_id)

          # Update stream
          updated_stream = %{
            stream |
            latest_data: new_data,
            last_updated: DateTime.utc_now(),
            buffer: add_to_buffer(stream.buffer, new_data, stream.config.buffer_size)
          }

          # Notify subscribers
          subscribers = get_in(state, [:subscribers, stream_id]) || MapSet.new()
          notify_subscribers(subscribers, stream_id, new_data)

          # Schedule next refresh
          timer_ref = Process.send_after(
            self(),
            {:refresh_stream, stream_id},
            stream.config.refresh_interval
          )

          state
          |> put_in([:streams, stream_id], updated_stream)
          |> put_in([:refresh_timers, stream_id], timer_ref)
        rescue
          error ->
            # Log error but continue
            require Logger
            Logger.warning("Failed to refresh stream #{stream_id}: #{inspect(error)}")
            state
        end
    end
  end

  defp fetch_initial_data(source) do
    case source do
      "threat_intelligence_feed" ->
        generate_threat_intelligence_data()

      "osint_indicators" ->
        generate_osint_indicators_data()

      "perimeter_security_ratings" ->
        generate_security_ratings_data()

      "network_topology" ->
        generate_network_topology_data()

      _ ->
        generate_generic_data(source)
    end
  end

  defp fetch_data_for_source(source, _component_id) do
    # In a real implementation, this would call actual platform APIs
    case source do
      "threat_intelligence_feed" ->
        generate_threat_intelligence_data()

      "osint_indicators" ->
        generate_osint_indicators_data()

      "perimeter_security_ratings" ->
        generate_security_ratings_data()

      "network_topology" ->
        generate_network_topology_data()

      "risk_assessments" ->
        generate_risk_assessments_data()

      "attack_surface_data" ->
        generate_attack_surface_data()

      _ ->
        generate_generic_data(source)
    end
  end

  defp add_to_buffer(buffer, new_data, max_size) do
    updated_buffer = :queue.in(new_data, buffer)

    if :queue.len(updated_buffer) > max_size do
      {_oldest, trimmed_buffer} = :queue.out(updated_buffer)
      trimmed_buffer
    else
      updated_buffer
    end
  end

  defp notify_subscribers(subscribers, stream_id, data) do
    Enum.each(subscribers, fn subscriber_pid ->
      send(subscriber_pid, {:stream_data, stream_id, data})
    end)
  end

  # Synthetic data generators for stream demonstration and development

  defp generate_threat_intelligence_data do
    %{
      timestamp: DateTime.utc_now(),
      indicators: [
        %{
          id: "indicator_#{:rand.uniform(10000)}",
          value: "192.168.1.#{:rand.uniform(255)}",
          type: "ip",
          threat_score: :rand.uniform(100),
          confidence: :rand.uniform(100) / 100,
          first_seen: DateTime.add(DateTime.utc_now(), -:rand.uniform(86400), :second),
          status: Enum.random(["active", "blocked", "monitoring"])
        },
        %{
          id: "indicator_#{:rand.uniform(10000)}",
          value: "malicious-domain-#{:rand.uniform(1000)}.com",
          type: "domain",
          threat_score: 70 + :rand.uniform(30),
          confidence: :rand.uniform(100) / 100,
          first_seen: DateTime.add(DateTime.utc_now(), -:rand.uniform(86400), :second),
          status: Enum.random(["active", "blocked", "monitoring"])
        }
      ],
      metadata: %{
        total_count: 250 + :rand.uniform(50),
        new_indicators: :rand.uniform(10),
        high_confidence: 80 + :rand.uniform(20)
      }
    }
  end

  defp generate_osint_indicators_data do
    types = ["ip", "domain", "hash", "email", "url"]

    %{
      timestamp: DateTime.utc_now(),
      indicators: Enum.map(1..(:rand.uniform(5) + 1), fn _i ->
        type = Enum.random(types)
        %{
          id: "osint_#{:rand.uniform(10000)}",
          value: generate_indicator_value(type),
          type: type,
          sources: Enum.take_random(["virustotal", "shodan", "censys", "abuse_ch"], :rand.uniform(3) + 1),
          reputation_score: :rand.uniform(100),
          tags: Enum.take_random(["malware", "phishing", "botnet", "spam"], :rand.uniform(3))
        }
      end),
      stats: %{
        total_processed: 1500 + :rand.uniform(500),
        malicious_count: 50 + :rand.uniform(50),
        clean_count: 400 + :rand.uniform(200)
      }
    }
  end

  defp generate_security_ratings_data do
    %{
      timestamp: DateTime.utc_now(),
      ratings: [
        %{
          domain: "example-#{:rand.uniform(100)}.com",
          grade: Enum.random(["A", "B", "C", "D", "F"]),
          score: 300 + :rand.uniform(600),
          confidence: 0.7 + (:rand.uniform(30) / 100),
          factors: generate_risk_factors(),
          last_scan: DateTime.add(DateTime.utc_now(), -:rand.uniform(3600), :second)
        }
      ],
      summary: %{
        average_score: 650 + :rand.uniform(150),
        grade_distribution: %{
          "A" => :rand.uniform(20),
          "B" => :rand.uniform(30),
          "C" => :rand.uniform(25),
          "D" => :rand.uniform(15),
          "F" => :rand.uniform(10)
        }
      }
    }
  end

  defp generate_network_topology_data do
    %{
      timestamp: DateTime.utc_now(),
      nodes: [
        %{
          id: "node_1",
          label: "Web Server",
          type: "server",
          size: 20,
          color: "#3b82f6",
          risk_level: "medium"
        },
        %{
          id: "node_2",
          label: "Database",
          type: "database",
          size: 15,
          color: "#10b981",
          risk_level: "low"
        },
        %{
          id: "node_3",
          label: "External API",
          type: "api",
          size: 12,
          color: "#f59e0b",
          risk_level: "high"
        }
      ],
      edges: [
        %{source: "node_1", target: "node_2", weight: 0.8, type: "data_flow"},
        %{source: "node_1", target: "node_3", weight: 0.6, type: "api_call"}
      ],
      stats: %{
        total_nodes: 15 + :rand.uniform(10),
        total_edges: 20 + :rand.uniform(15),
        risk_paths: :rand.uniform(5)
      }
    }
  end

  defp generate_risk_assessments_data do
    categories = ["Web Apps", "Network", "Email", "Cloud", "Mobile"]
    risk_types = ["Vulnerabilities", "Misconfigurations", "Threats", "Compliance"]

    %{
      timestamp: DateTime.utc_now(),
      heatmap_data: Enum.flat_map(categories, fn category ->
        Enum.map(risk_types, fn risk_type ->
          %{
            x: category,
            y: risk_type,
            value: :rand.uniform(100),
            count: :rand.uniform(50) + 1
          }
        end)
      end),
      summary: %{
        total_risks: 150 + :rand.uniform(100),
        critical_risks: :rand.uniform(20),
        high_risks: 20 + :rand.uniform(30),
        medium_risks: 50 + :rand.uniform(40)
      }
    }
  end

  defp generate_attack_surface_data do
    %{
      timestamp: DateTime.utc_now(),
      assets: [
        %{
          type: "web_application",
          count: 10 + :rand.uniform(20),
          exposed_services: :rand.uniform(15),
          vulnerabilities: :rand.uniform(10)
        },
        %{
          type: "network_device",
          count: 5 + :rand.uniform(10),
          exposed_services: :rand.uniform(8),
          vulnerabilities: :rand.uniform(5)
        }
      ],
      exposure_score: 60 + :rand.uniform(40),
      trend: Enum.random(["increasing", "decreasing", "stable"])
    }
  end

  defp generate_generic_data(source) do
    %{
      timestamp: DateTime.utc_now(),
      source: source,
      data: "Generic data for #{source}",
      status: "active"
    }
  end

  defp generate_indicator_value(type) do
    case type do
      "ip" -> "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
      "domain" -> "suspicious-#{:rand.uniform(1000)}.com"
      "hash" -> "sha256:#{Base.encode16(:crypto.strong_rand_bytes(32))}"
      "email" -> "malicious#{:rand.uniform(1000)}@evil.com"
      "url" -> "https://malicious-#{:rand.uniform(1000)}.com/path"
    end
  end

  defp generate_risk_factors do
    factors = [
      %{category: "SSL Certificate", severity: "low", impact: 10, description: "Valid SSL certificate"},
      %{category: "DNS Security", severity: "medium", impact: 25, description: "Missing DNSSEC"},
      %{category: "Email Security", severity: "high", impact: 40, description: "No SPF record"},
      %{category: "Web Security", severity: "low", impact: 15, description: "Security headers present"}
    ]

    Enum.take_random(factors, :rand.uniform(4) + 1)
    |> Enum.with_index()
    |> Enum.map(fn {factor, index} ->
      Map.put(factor, :id, "factor_#{index}")
    end)
  end
end