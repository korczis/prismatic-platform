defmodule PrismaticWeb.ObservabilityController do
  @moduledoc """
  API controller for observability metrics and alerting endpoints.

  Provides REST endpoints for:
  - Metrics collection and export
  - Alert rule management
  - System health status
  - Circuit breaker monitoring
  - Performance analytics

  All endpoints include OpenAPI specifications for documentation.
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias PrismaticWeb.Alerts.Engine
  alias PrismaticWeb.Metrics.Collector
  alias PrismaticWeb.Telemetry.Observability

  # Security: Whitelists for alert rule validation (prevents atom exhaustion)
  @valid_operators ~w(gt gte lt lte eq neq)a
  @valid_severities ~w(info warning critical)a

  tags(["Observability"])

  operation(:get_metrics,
    summary: "Get all system metrics",
    description:
      "Returns comprehensive system metrics including latency, throughput, errors, and circuit breaker status",
    responses: [
      ok:
        {"System metrics", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             latency: %OpenApiSpex.Schema{
               type: :object,
               properties: %{
                 avg: %OpenApiSpex.Schema{type: :number, description: "Average latency in milliseconds"},
                 p50: %OpenApiSpex.Schema{type: :number, description: "50th percentile latency"},
                 p95: %OpenApiSpex.Schema{type: :number, description: "95th percentile latency"},
                 p99: %OpenApiSpex.Schema{type: :number, description: "99th percentile latency"}
               }
             },
             throughput: %OpenApiSpex.Schema{
               type: :object,
               properties: %{
                 current: %OpenApiSpex.Schema{type: :number, description: "Current requests per second"},
                 total: %OpenApiSpex.Schema{type: :integer, description: "Total requests in time window"}
               }
             },
             errors: %OpenApiSpex.Schema{
               type: :object,
               properties: %{
                 rate: %OpenApiSpex.Schema{type: :number, description: "Error rate percentage"},
                 total: %OpenApiSpex.Schema{type: :integer, description: "Total errors in time window"}
               }
             },
             circuit_breakers: %OpenApiSpex.Schema{
               type: :object,
               properties: %{
                 healthy_count: %OpenApiSpex.Schema{type: :integer},
                 total_count: %OpenApiSpex.Schema{type: :integer}
               }
             }
           }
         }}
    ]
  )

  @spec get_metrics(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_metrics(conn, _params) do
    metrics = Collector.get_all_metrics()

    Observability.emit_metrics_exported("json", 1, %{endpoint: "get_metrics"})

    json(conn, metrics)
  end

  operation(:get_health,
    summary: "Get system health status",
    description: "Returns overall system health including component status and readiness",
    responses: [
      ok:
        {"System healthy", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             status: %OpenApiSpex.Schema{
               type: :string,
               description: "System health status (healthy, degraded, unhealthy)"
             },
             components: %OpenApiSpex.Schema{
               type: :object,
               additionalProperties: %OpenApiSpex.Schema{
                 type: :object,
                 properties: %{
                   status: %OpenApiSpex.Schema{type: :string},
                   details: %OpenApiSpex.Schema{type: :object}
                 }
               }
             },
             timestamp: %OpenApiSpex.Schema{type: :string, format: :"date-time"}
           }
         }},
      service_unavailable:
        {"System unhealthy", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             status: %OpenApiSpex.Schema{type: :string, description: "System health status"},
             components: %OpenApiSpex.Schema{type: :object},
             timestamp: %OpenApiSpex.Schema{type: :string, format: :"date-time"}
           }
         }}
    ]
  )

  @spec get_health(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_health(conn, _params) do
    health_status = perform_comprehensive_health_check()

    status_code =
      case health_status.status do
        "healthy" -> 200
        "degraded" -> 200
        "unhealthy" -> 503
      end

    conn
    |> put_status(status_code)
    |> json(health_status)
  end

  operation(:list_alerts,
    summary: "List active alerts",
    description: "Returns all currently active alerts with their status and details",
    responses: [
      ok:
        {"Active alerts", "application/json",
         %OpenApiSpex.Schema{
           type: :array,
           items: %OpenApiSpex.Schema{
             type: :object,
             properties: %{
               id: %OpenApiSpex.Schema{type: :string},
               title: %OpenApiSpex.Schema{type: :string},
               description: %OpenApiSpex.Schema{type: :string},
               severity: %OpenApiSpex.Schema{type: :string, description: "Alert severity level"},
               status: %OpenApiSpex.Schema{type: :string, description: "Alert status"},
               triggered_at: %OpenApiSpex.Schema{type: :string, format: :"date-time"}
             }
           }
         }}
    ]
  )

  @spec list_alerts(term(), term()) :: list()
  def list_alerts(conn, _params) do
    alerts = Engine.list_active_alerts()
    formatted_alerts = Enum.map(alerts, &PrismaticWeb.Alerts.Alert.format_for_display/1)

    json(conn, formatted_alerts)
  end

  operation(:create_alert_rule,
    summary: "Create alert rule",
    description: "Creates a new alert rule with specified thresholds and conditions",
    request_body:
      {"Alert rule", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         required: [:name, :metric_name, :threshold, :operator],
         properties: %{
           name: %OpenApiSpex.Schema{type: :string, description: "Alert rule name"},
           description: %OpenApiSpex.Schema{type: :string, description: "Alert rule description"},
           metric_name: %OpenApiSpex.Schema{type: :string, description: "Metric to monitor"},
           threshold: %OpenApiSpex.Schema{type: :number, description: "Threshold value"},
           operator: %OpenApiSpex.Schema{type: :string, description: "Comparison operator (gt, gte, lt, lte, eq, neq)"},
           severity: %OpenApiSpex.Schema{type: :string, description: "Alert severity (info, warning, critical)"},
           enabled: %OpenApiSpex.Schema{type: :boolean, description: "Whether the rule is enabled"}
         }
       }},
    responses: [
      created:
        {"Alert rule created", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             id: %OpenApiSpex.Schema{type: :string},
             name: %OpenApiSpex.Schema{type: :string},
             metric_name: %OpenApiSpex.Schema{type: :string},
             threshold: %OpenApiSpex.Schema{type: :number},
             operator: %OpenApiSpex.Schema{type: :string},
             severity: %OpenApiSpex.Schema{type: :string},
             enabled: %OpenApiSpex.Schema{type: :boolean}
           }
         }},
      unprocessable_entity:
        {"Validation errors", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             error: %OpenApiSpex.Schema{type: :string}
           }
         }}
    ]
  )

  @spec create_alert_rule(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_alert_rule(conn, %{"alert_rule" => rule_params}) do
    # Convert string keys to atoms for operator
    normalized_params = normalize_rule_params(rule_params)

    case Engine.create_alert_rule(normalized_params) do
      {:ok, rule} ->
        conn
        |> put_status(:created)
        |> json(%{
          id: rule.id,
          name: rule.name,
          description: rule.description,
          metric_name: rule.metric_name,
          threshold: rule.threshold,
          operator: rule.operator,
          severity: rule.severity,
          enabled: rule.enabled,
          created_at: rule.created_at
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: reason})
    end
  end

  operation(:acknowledge_alert,
    summary: "Acknowledge alert",
    description: "Acknowledges an active alert to indicate it has been seen",
    parameters: [
      alert_id: [in: :path, type: :string, description: "Alert ID", required: true]
    ],
    responses: [
      ok:
        {"Alert acknowledged", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             id: %OpenApiSpex.Schema{type: :string},
             status: %OpenApiSpex.Schema{type: :string},
             acknowledged_at: %OpenApiSpex.Schema{type: :string, format: :"date-time"},
             acknowledged_by: %OpenApiSpex.Schema{type: :string}
           }
         }},
      not_found:
        {"Alert not found", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{error: %OpenApiSpex.Schema{type: :string}}
         }}
    ]
  )

  @spec acknowledge_alert(term(), term()) :: term()
  def acknowledge_alert(conn, %{"alert_id" => alert_id}) do
    user_id = get_current_user_id(conn)

    case Engine.acknowledge_alert(alert_id, user_id) do
      {:ok, alert} ->
        json(conn, %{
          id: alert.id,
          status: alert.status,
          acknowledged_at: alert.acknowledged_at,
          acknowledged_by: alert.acknowledged_by
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Alert not found"})

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: reason})
    end
  end

  operation(:get_circuit_breakers,
    summary: "Get circuit breaker status",
    description: "Returns the current status of all circuit breakers in the system",
    responses: [
      ok:
        {"Circuit breaker status", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             healthy_count: %OpenApiSpex.Schema{type: :integer},
             total_count: %OpenApiSpex.Schema{type: :integer},
             breakers: %OpenApiSpex.Schema{
               type: :array,
               items: %OpenApiSpex.Schema{
                 type: :object,
                 properties: %{
                   name: %OpenApiSpex.Schema{type: :string},
                   state: %OpenApiSpex.Schema{
                     type: :string,
                     description: "Circuit breaker state (closed, open, half_open)"
                   },
                   last_updated: %OpenApiSpex.Schema{type: :string, format: :"date-time"}
                 }
               }
             }
           }
         }}
    ]
  )

  @spec get_circuit_breakers(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_circuit_breakers(conn, _params) do
    circuit_breaker_status = Collector.get_circuit_breaker_status()
    json(conn, circuit_breaker_status)
  end

  operation(:get_performance,
    summary: "Get performance metrics",
    description: "Returns detailed performance metrics including latency percentiles and throughput analysis",
    parameters: [
      time_range: [in: :query, type: :string, description: "Time range for metrics (5m, 1h, 24h)", example: "1h"]
    ],
    responses: [
      ok:
        {"Performance metrics", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             latency: %OpenApiSpex.Schema{type: :object},
             throughput: %OpenApiSpex.Schema{type: :object},
             errors: %OpenApiSpex.Schema{type: :object},
             time_range: %OpenApiSpex.Schema{type: :string}
           }
         }}
    ]
  )

  @spec get_performance(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_performance(conn, params) do
    time_range = Map.get(params, "time_range", "1h")

    performance_metrics = %{
      latency: Collector.get_latency_metrics(),
      throughput: Collector.get_throughput_metrics(),
      errors: Collector.get_error_metrics(),
      time_range: time_range,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    json(conn, performance_metrics)
  end

  operation(:export_metrics,
    summary: "Export metrics in Prometheus format",
    description: "Exports all metrics in Prometheus text exposition format for external monitoring systems",
    parameters: [
      include_help: [in: :query, type: :boolean, description: "Include HELP and TYPE comments"]
    ],
    responses: [
      ok: {"Prometheus metrics", "text/plain", %OpenApiSpex.Schema{type: :string}}
    ]
  )

  @spec export_metrics(term(), term()) :: term()
  def export_metrics(conn, params) do
    include_help = Map.get(params, "include_help", "true") == "true"

    metrics = generate_prometheus_metrics(include_help)
    metric_count = count_metrics(metrics)

    Observability.emit_metrics_exported("prometheus", metric_count, %{
      endpoint: "export_metrics",
      include_help: include_help
    })

    conn
    |> put_resp_content_type("text/plain; version=0.0.4; charset=utf-8")
    |> send_resp(200, metrics)
  end

  ## Private Functions

  defp normalize_rule_params(params) do
    # Security: Validate operator and severity against whitelists
    operator = Support.AtomValidator.validate_atom(params["operator"], @valid_operators, :eq)
    severity_str = params["severity"] || "warning"
    severity = Support.AtomValidator.validate_atom(severity_str, @valid_severities, :warning)

    %{
      name: params["name"],
      description: params["description"],
      metric_name: params["metric_name"],
      threshold: params["threshold"],
      operator: operator,
      severity: severity,
      enabled: params["enabled"] || true,
      metadata: params["metadata"] || %{}
    }
  end

  defp get_current_user_id(conn) do
    case conn.assigns[:current_user] do
      %{id: id} -> id
      _ -> "api_user"
    end
  end

  defp perform_comprehensive_health_check do
    components = %{
      database: check_database_health(),
      metrics_collector: check_metrics_collector_health(),
      alert_engine: check_alert_engine_health(),
      pubsub: check_pubsub_health()
    }

    overall_status = determine_overall_status(components)

    %{
      status: overall_status,
      components: components,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp check_database_health do
    case Ecto.Adapters.SQL.query(PrismaticWeb.Repo, "SELECT 1", []) do
      {:ok, _} ->
        %{status: "healthy", details: %{connection: "ok"}}

      {:error, reason} ->
        %{status: "unhealthy", details: %{error: inspect(reason)}}
    end
  rescue
    e ->
      %{status: "unhealthy", details: %{error: inspect(e)}}
  end

  defp check_metrics_collector_health do
    case Process.whereis(Collector) do
      nil ->
        %{status: "unhealthy", details: %{error: "Metrics collector not running"}}

      pid when is_pid(pid) ->
        %{status: "healthy", details: %{pid: inspect(pid)}}
    end
  end

  defp check_alert_engine_health do
    case Process.whereis(Engine) do
      nil ->
        %{status: "unhealthy", details: %{error: "Alert engine not running"}}

      pid when is_pid(pid) ->
        active_alerts = Engine.list_active_alerts()
        %{status: "healthy", details: %{pid: inspect(pid), active_alerts: length(active_alerts)}}
    end
  end

  defp check_pubsub_health do
    case Process.whereis(Prismatic.PubSub) do
      nil ->
        %{status: "unhealthy", details: %{error: "PubSub not running"}}

      pid when is_pid(pid) ->
        %{status: "healthy", details: %{pid: inspect(pid)}}
    end
  end

  defp determine_overall_status(components) do
    statuses = Enum.map(components, fn {_name, component} -> component.status end)

    cond do
      Enum.all?(statuses, &(&1 == "healthy")) -> "healthy"
      Enum.any?(statuses, &(&1 == "unhealthy")) -> "unhealthy"
      true -> "degraded"
    end
  end

  defp generate_prometheus_metrics(include_help) do
    metrics = Collector.get_all_metrics()
    timestamp = DateTime.to_unix(metrics.timestamp, :millisecond)

    lines = []

    # Latency metrics
    lines =
      if include_help do
        [
          "# HELP prismatic_latency_avg_ms Average response latency in milliseconds",
          "# TYPE prismatic_latency_avg_ms gauge" | lines
        ]
      else
        lines
      end

    lines = ["prismatic_latency_avg_ms #{metrics.latency.avg} #{timestamp}" | lines]

    lines =
      if include_help do
        [
          "# HELP prismatic_latency_p95_ms 95th percentile response latency in milliseconds",
          "# TYPE prismatic_latency_p95_ms gauge" | lines
        ]
      else
        lines
      end

    lines = ["prismatic_latency_p95_ms #{metrics.latency.p95} #{timestamp}" | lines]

    # Throughput metrics
    lines =
      if include_help do
        [
          "# HELP prismatic_throughput_rps Current requests per second",
          "# TYPE prismatic_throughput_rps gauge" | lines
        ]
      else
        lines
      end

    lines = ["prismatic_throughput_rps #{metrics.throughput.current} #{timestamp}" | lines]

    # Error metrics
    lines =
      if include_help do
        [
          "# HELP prismatic_error_rate_percent Error rate as percentage",
          "# TYPE prismatic_error_rate_percent gauge" | lines
        ]
      else
        lines
      end

    lines = ["prismatic_error_rate_percent #{metrics.errors.rate} #{timestamp}" | lines]

    # Circuit breaker metrics
    lines =
      if include_help do
        [
          "# HELP prismatic_circuit_breakers_healthy Number of healthy circuit breakers",
          "# TYPE prismatic_circuit_breakers_healthy gauge" | lines
        ]
      else
        lines
      end

    lines = ["prismatic_circuit_breakers_healthy #{metrics.circuit_breakers.healthy_count} #{timestamp}" | lines]

    lines =
      if include_help do
        [
          "# HELP prismatic_circuit_breakers_total Total number of circuit breakers",
          "# TYPE prismatic_circuit_breakers_total gauge" | lines
        ]
      else
        lines
      end

    lines = ["prismatic_circuit_breakers_total #{metrics.circuit_breakers.total_count} #{timestamp}" | lines]

    # Individual circuit breaker states
    lines =
      Enum.reduce(metrics.circuit_breakers.breakers, lines, fn breaker, acc_lines ->
        state_value =
          case breaker.state do
            "closed" -> 0
            "half_open" -> 1
            "open" -> 2
          end

        help_lines =
          if include_help do
            [
              "# HELP prismatic_circuit_breaker_state Circuit breaker state (0=closed, 1=half_open, 2=open)",
              "# TYPE prismatic_circuit_breaker_state gauge"
            ]
          else
            []
          end

        metric_line = "prismatic_circuit_breaker_state{name=\"#{breaker.name}\"} #{state_value} #{timestamp}"

        help_lines ++ [metric_line | acc_lines]
      end)

    lines
    |> Enum.reverse()
    |> Enum.join("\n")
    |> Kernel.<>("\n")
  end

  defp count_metrics(metrics_text) do
    metrics_text
    |> String.split("\n")
    |> Enum.count(&(not String.starts_with?(&1, "#") and String.trim(&1) != ""))
  end
end
