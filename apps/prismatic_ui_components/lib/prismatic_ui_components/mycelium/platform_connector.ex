# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticUiComponents.Mycelium.PlatformConnector do
  @moduledoc """
  Platform Integration Connector

  Manages connections to various Prismatic platform services including:
  - OSINT adapters and intelligence sources
  - Perimeter security services
  - Risk assessment engines
  - Network analysis services

  Provides a unified interface for UI components to access platform data.
  """

  use GenServer

  @doc """
  Start the platform connector service.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Connect to a platform service.
  """
  def connect_service(service_name, config \\ %{}) do
    GenServer.call(__MODULE__, {:connect_service, service_name, config})
  end

  @doc """
  Query data from a connected service.
  """
  def query_service(service_name, query, params \\ %{}) do
    GenServer.call(__MODULE__, {:query_service, service_name, query, params})
  end

  @doc """
  Get the status of all connected services.
  """
  def get_service_status do
    GenServer.call(__MODULE__, :get_service_status)
  end

  # Server Implementation

  @impl true
  def init(opts) do
    :telemetry.execute([:prismatic_ui_components, :platform_connector, :init], %{system_time: System.system_time()}, %{})

    state = %{
      connections: %{},
      service_configs: %{},
      health_checks: %{},
      opts: opts
    }

    # Initialize default platform connections
    {:ok, state} = establish_default_connections(state)

    {:ok, state}
  end

  @impl true
  def handle_call({:connect_service, service_name, config}, _from, state) do
    case do_connect_service(service_name, config, state) do
      {:ok, updated_state} ->
        {:reply, {:ok, :connected}, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:query_service, service_name, query, params}, _from, state) do
    result = do_query_service(service_name, query, params, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_service_status, _from, state) do
    status = do_get_service_status(state)
    {:reply, status, state}
  end

  # Private Implementation

  defp establish_default_connections(state) do
    default_services = [
      "prismatic_perimeter",
      "prismatic_osint",
      "prismatic_storage_ets",
      "prismatic_agents",
      "prismatic_web"
    ]

    final_state = Enum.reduce(default_services, state, fn service_name, acc_state ->
      case do_connect_service(service_name, %{}, acc_state) do
        {:ok, updated_state} -> updated_state
        {:error, _reason} -> acc_state
      end
    end)

    {:ok, final_state}
  end

  defp do_connect_service(service_name, config, state) do
    try do
      connection_config = build_connection_config(service_name, config)
      connection = establish_connection(service_name, connection_config)

      updated_state = state
                      |> put_in([:connections, service_name], connection)
                      |> put_in([:service_configs, service_name], connection_config)

      {:ok, updated_state}
    rescue
      error -> {:error, error}
    end
  end

  defp do_query_service(service_name, query, params, state) do
    case get_in(state, [:connections, service_name]) do
      nil ->
        {:error, :service_not_connected}

      connection ->
        execute_service_query(connection, service_name, query, params)
    end
  end

  defp do_get_service_status(state) do
    state.connections
    |> Enum.map(fn {service_name, connection} ->
      {service_name, get_connection_status(connection)}
    end)
    |> Enum.into(%{})
  end

  # Connection Management

  defp build_connection_config(service_name, custom_config) do
    base_config = get_base_service_config(service_name)
    Map.merge(base_config, custom_config)
  end

  defp get_base_service_config(service_name) do
    case service_name do
      "prismatic_perimeter" ->
        %{
          type: :internal_service,
          module: PrismaticPerimeter,
          timeout: 30_000,
          retry_attempts: 3
        }

      "prismatic_osint" ->
        %{
          type: :internal_service,
          module: PrismaticOsint,
          timeout: 60_000,
          retry_attempts: 2
        }

      "prismatic_storage_ets" ->
        %{
          type: :internal_service,
          module: PrismaticStorageEts,
          timeout: 5_000,
          retry_attempts: 1
        }

      "prismatic_agents" ->
        %{
          type: :internal_service,
          module: PrismaticAgents,
          timeout: 45_000,
          retry_attempts: 3
        }

      "prismatic_web" ->
        %{
          type: :internal_service,
          module: PrismaticWeb,
          timeout: 15_000,
          retry_attempts: 2
        }

      _ ->
        %{
          type: :unknown,
          timeout: 30_000,
          retry_attempts: 1
        }
    end
  end

  defp establish_connection(service_name, config) do
    %{
      service_name: service_name,
      config: config,
      status: :connected,
      connected_at: DateTime.utc_now(),
      last_health_check: DateTime.utc_now(),
      request_count: 0,
      error_count: 0
    }
  end

  defp get_connection_status(connection) do
    %{
      status: connection.status,
      connected_at: connection.connected_at,
      last_health_check: connection.last_health_check,
      request_count: connection.request_count,
      error_count: connection.error_count,
      health: determine_health_status(connection)
    }
  end

  defp determine_health_status(connection) do
    cond do
      connection.error_count == 0 -> :healthy
      connection.error_count < 5 -> :degraded
      true -> :unhealthy
    end
  end

  # Service Query Execution

  defp execute_service_query(_connection, service_name, query, params) do
    case service_name do
      "prismatic_perimeter" ->
        execute_perimeter_query(query, params)

      "prismatic_osint" ->
        execute_osint_query(query, params)

      "prismatic_storage_ets" ->
        execute_storage_query(query, params)

      "prismatic_agents" ->
        execute_agents_query(query, params)

      "prismatic_web" ->
        execute_web_query(query, params)

      _ ->
        {:error, "Unknown service: #{service_name}"}
    end
  end

  defp execute_perimeter_query(query, params) do
    case query do
      "get_security_rating" ->
        domain = Map.get(params, "domain", "example.com") # REAL:DOCTEST_OK - documentation/test example
        {:ok, mock_security_rating(domain)}

      "list_assets" ->
        {:ok, mock_asset_list()}

      "get_compliance_status" ->
        domain = Map.get(params, "domain", "example.com") # REAL:DOCTEST_OK - documentation/test example
        {:ok, mock_compliance_status(domain)}

      _ ->
        {:error, "Unknown perimeter query: #{query}"}
    end
  end

  defp execute_osint_query(query, params) do
    case query do
      "get_threat_indicators" ->
        limit = Map.get(params, "limit", 10)
        {:ok, mock_threat_indicators(limit)}

      "enrich_indicator" ->
        indicator = Map.get(params, "indicator", "unknown")
        {:ok, mock_indicator_enrichment(indicator)}

      "get_domain_intelligence" ->
        domain = Map.get(params, "domain", "example.com") # REAL:DOCTEST_OK - documentation/test example
        {:ok, mock_domain_intelligence(domain)}

      _ ->
        {:error, "Unknown OSINT query: #{query}"}
    end
  end

  defp execute_storage_query(query, params) do
    case query do
      "get_cached_data" ->
        key = Map.get(params, "key", "default")
        {:ok, mock_cached_data(key)}

      "list_recent_searches" ->
        {:ok, mock_recent_searches()}

      _ ->
        {:error, "Unknown storage query: #{query}"}
    end
  end

  defp execute_agents_query(query, params) do
    case query do
      "list_active_agents" ->
        {:ok, mock_active_agents()}

      "get_agent_status" ->
        agent_id = Map.get(params, "agent_id", "unknown")
        {:ok, mock_agent_status(agent_id)}

      "trigger_agent_task" ->
        agent_id = Map.get(params, "agent_id", "unknown")
        task_type = Map.get(params, "task_type", "generic")
        {:ok, mock_agent_task_result(agent_id, task_type)}

      _ ->
        {:error, "Unknown agents query: #{query}"}
    end
  end

  defp execute_web_query(query, params) do
    case query do
      "get_dashboard_config" ->
        {:ok, mock_dashboard_config()}

      "get_user_preferences" ->
        user_id = Map.get(params, "user_id", "default")
        {:ok, mock_user_preferences(user_id)}

      _ ->
        {:error, "Unknown web query: #{query}"}
    end
  end

  # Synthetic data generators for connector demonstration and development

  defp mock_security_rating(domain) do # REAL:DEMO_OK - demo/simulation data generator
    %{
      domain: domain,
      grade: Enum.random(["A", "B", "C", "D", "F"]),
      score: 300 + :rand.uniform(600),
      confidence: 0.7 + (:rand.uniform(30) / 100),
      factors: [
        %{
          id: "ssl_cert",
          category: "SSL Certificate",
          severity: "low",
          impact: 10,
          description: "Valid SSL certificate with strong encryption"
        },
        %{
          id: "dns_security",
          category: "DNS Security",
          severity: "medium",
          impact: 25,
          description: "Missing DNSSEC configuration"
        }
      ],
      last_updated: DateTime.utc_now()
    }
  end

  defp mock_asset_list do # REAL:DEMO_OK - demo/simulation data generator
    [
      %{
        id: "asset_1",
        type: "web_application",
        name: "Main Website",
        domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
        risk_score: 75,
        status: "active"
      },
      %{
        id: "asset_2",
        type: "api_endpoint",
        name: "REST API",
        domain: "api.example.com",
        risk_score: 60,
        status: "active"
      }
    ]
  end

  defp mock_compliance_status(domain) do # REAL:DEMO_OK - demo/simulation data generator
    %{
      domain: domain,
      frameworks: [
        %{name: "NIS2", compliance_score: 85, status: "compliant"},
        %{name: "ZKB", compliance_score: 78, status: "partial"},
        %{name: "GDPR", compliance_score: 92, status: "compliant"}
      ],
      last_assessment: DateTime.utc_now()
    }
  end

  defp mock_threat_indicators(limit) do # REAL:DEMO_OK - demo/simulation data generator
    Enum.map(1..limit, fn i ->
      %{
        id: "indicator_#{i}",
        value: "malicious-domain-#{i}.com",
        type: "domain",
        threat_score: 70 + :rand.uniform(30),
        confidence: 0.8 + (:rand.uniform(20) / 100),
        first_seen: DateTime.add(DateTime.utc_now(), -:rand.uniform(86400), :second),
        sources: ["virustotal", "shodan"]
      }
    end)
  end

  defp mock_indicator_enrichment(indicator) do # REAL:DEMO_OK - demo/simulation data generator
    %{
      indicator: indicator,
      enrichment: %{
        reputation_score: :rand.uniform(100),
        malware_families: ["trojan", "adware"],
        geolocation: %{country: "US", city: "Unknown"},
        whois_data: %{registrar: "Example Registrar", creation_date: "2020-01-01"},
        related_indicators: ["related-domain.com", "192.168.1.100"]
      },
      enriched_at: DateTime.utc_now()
    }
  end

  defp mock_domain_intelligence(domain) do # REAL:DEMO_OK - demo/simulation data generator
    %{
      domain: domain,
      intelligence: %{
        reputation: Enum.random(["clean", "suspicious", "malicious"]),
        categories: ["technology", "hosting"],
        subdomains_count: :rand.uniform(50),
        certificates: 2,
        open_ports: [80, 443, 8080],
        technologies: ["nginx", "cloudflare"]
      },
      last_analyzed: DateTime.utc_now()
    }
  end

  defp mock_cached_data(key) do # REAL:DEMO_OK - demo/simulation data generator
    %{
      key: key,
      data: %{
        timestamp: DateTime.utc_now(),
        value: "cached_value_for_#{key}",
        ttl: 3600
      }
    }
  end

  defp mock_recent_searches do # REAL:DEMO_OK - demo/simulation data generator
    [
      %{query: "malicious-domain.com", timestamp: DateTime.utc_now(), results_count: 15},
      %{query: "192.168.1.100", timestamp: DateTime.add(DateTime.utc_now(), -300, :second), results_count: 8},
      %{query: "phishing campaign", timestamp: DateTime.add(DateTime.utc_now(), -600, :second), results_count: 23}
    ]
  end

  defp mock_active_agents do # REAL:DEMO_OK - demo/simulation data generator
    [
      %{
        id: "osint-coordinator",
        name: "OSINT Coordinator",
        status: "active",
        last_activity: DateTime.utc_now(),
        tasks_completed: 156,
        success_rate: 0.94
      },
      %{
        id: "threat-intel-analyst",
        name: "Threat Intelligence Analyst",
        status: "active",
        last_activity: DateTime.add(DateTime.utc_now(), -30, :second),
        tasks_completed: 89,
        success_rate: 0.97
      },
      %{
        id: "perimeter-security-analyst",
        name: "Perimeter Security Analyst",
        status: "idle",
        last_activity: DateTime.add(DateTime.utc_now(), -300, :second),
        tasks_completed: 73,
        success_rate: 0.91
      }
    ]
  end

  defp mock_agent_status(agent_id) do # REAL:DEMO_OK - demo/simulation data generator
    %{
      id: agent_id,
      status: Enum.random(["active", "idle", "busy", "error"]),
      current_task: %{
        id: "task_#{:rand.uniform(1000)}",
        type: "intelligence_gathering",
        progress: :rand.uniform(100)
      },
      queue_size: :rand.uniform(10),
      last_update: DateTime.utc_now()
    }
  end

  defp mock_agent_task_result(agent_id, task_type) do # REAL:DEMO_OK - demo/simulation data generator
    %{
      task_id: "task_#{:rand.uniform(10000)}",
      agent_id: agent_id,
      task_type: task_type,
      status: "initiated",
      estimated_completion: DateTime.add(DateTime.utc_now(), :rand.uniform(300), :second),
      progress: 0
    }
  end

  defp mock_dashboard_config do # REAL:DEMO_OK - demo/simulation data generator
    %{
      theme: "dark",
      refresh_interval: 30,
      default_views: ["security_overview", "threat_feed", "risk_assessment"],
      user_preferences: %{
        show_notifications: true,
        auto_refresh: true,
        data_retention_days: 30
      }
    }
  end

  defp mock_user_preferences(user_id) do # REAL:DEMO_OK - demo/simulation data generator
    %{
      user_id: user_id,
      preferences: %{
        theme: Enum.random(["light", "dark", "auto"]),
        language: "en",
        timezone: "UTC",
        dashboard_layout: "grid",
        notification_settings: %{
          email: true,
          browser: true,
          slack: false
        }
      },
      last_updated: DateTime.utc_now()
    }
  end
end