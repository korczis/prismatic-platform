defmodule PrismaticWeb.API.AutohealController do
  @moduledoc """
  REST API controller for autonomous self-healing system.

  Provides HTTP endpoints for:
  - System health monitoring
  - Issue detection and scanning
  - Automatic repair operations
  - Continuous healing cycles
  - Healing reports generation
  - SEADF integration status

  ## Endpoints

  - `GET /api/autoheal/health` - Get system health
  - `POST /api/autoheal/scan` - Scan for issues
  - `POST /api/autoheal/fix` - Apply fixes
  - `POST /api/autoheal/continuous` - Run continuous healing
  - `GET /api/autoheal/report` - Generate healing report
  - `GET /api/autoheal/levels` - List healing levels
  - `GET /api/autoheal/seadf` - Get SEADF status

  ## OpenAPI Documentation

  All endpoints are documented with OpenApiSpex schemas for automatic
  OpenAPI/Swagger documentation generation.

  Authority: SUPREME | Classification: HEALING API
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias Prismatic.AutoHealing

  require Logger

  # OpenAPI operation specifications

  operation(:health,
    summary: "Get system health",
    description: """
    Get the current health status of the autonomous healing system.

    Returns comprehensive health metrics including quality score, component status, and network coverage.
    """,
    parameters: [],
    responses: [
      ok: {"Health status", "application/json",
        %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string, example: "healthy"},
            quality_score: %Schema{type: :integer, example: 100},
            compilation: %Schema{type: :string, example: "passing"},
            tests: %Schema{type: :string, example: "passing"},
            quality_gates: %Schema{type: :string, example: "passing"},
            network_coverage: %Schema{type: :integer, example: 97},
            success_rate: %Schema{type: :integer, example: 100}
          }
        }}
    ]
  )

  @doc """
  GET /api/autoheal/health

  Get current system health status.
  """
  @spec health(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def health(conn, _params) do
    Logger.info("[AutohealAPI] Health request")

    case AutoHealing.get_health() do
      {:ok, health} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: health.status,
          quality_score: health.quality_score,
          compilation: health.compilation,
          tests: health.tests,
          quality_gates: health.quality_gates,
          network_coverage: health.network_coverage,
          success_rate: health.success_rate
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:scan,
    summary: "Scan for issues",
    description: """
    Scan the system for issues without applying fixes.

    Scans compilation, tests, quality gates, and mycelial network for problems.
    """,
    parameters: [],
    request_body: {"Scan request", "application/json",
      %Schema{
        type: :object,
        properties: %{
          scope: %Schema{type: :string, example: "all", description: "Scan scope: all, compilation, tests, quality, network"},
          verbose: %Schema{type: :boolean, example: false, description: "Enable verbose output"}
        }
      }},
    responses: [
      ok: {"Scan result", "application/json",
        %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string, example: "healthy"},
            total: %Schema{type: :integer, example: 0},
            compilation: %Schema{type: :integer, example: 0},
            tests: %Schema{type: :integer, example: 0},
            quality: %Schema{type: :integer, example: 0},
            network: %Schema{type: :integer, example: 0},
            duration_ms: %Schema{type: :integer, example: 150}
          }
        }}
    ]
  )

  @doc """
  POST /api/autoheal/scan

  Scan for issues.
  """
  @spec scan(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def scan(conn, params) do
    scope = parse_scope(Map.get(params, "scope", "all"))
    verbose = Map.get(params, "verbose", false)

    Logger.info("[AutohealAPI] Scan request: scope=#{scope}, verbose=#{verbose}")

    case AutoHealing.scan(scope: scope, verbose: verbose) do
      {:ok, result} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: result.status,
          total: result.total,
          compilation: length(result.compilation),
          tests: length(result.tests),
          quality: length(result.quality),
          network: length(result.network),
          scope: result.scope,
          duration_ms: result.duration_ms
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:fix,
    summary: "Apply fixes",
    description: """
    Apply automatic fixes to detected issues.

    Supports 5 healing levels:
    - L1: Reactive - Traditional healing in response to detected issues
    - L2: Predictive - Healing before issues manifest
    - L3: Preventive - System hardening to prevent issue categories
    - L4: Evolutionary - Continuous improvement of healing capabilities
    - L5: Autonomous - Complete self-management without intervention
    """,
    parameters: [],
    request_body: {"Fix request", "application/json",
      %Schema{
        type: :object,
        properties: %{
          level: %Schema{type: :string, example: "autonomous", description: "Healing level: reactive, predictive, preventive, evolutionary, autonomous"},
          scope: %Schema{type: :string, example: "all", description: "Fix scope: all, compilation, tests, quality, network"},
          dry_run: %Schema{type: :boolean, example: false, description: "Preview only without applying fixes"},
          verbose: %Schema{type: :boolean, example: false, description: "Enable verbose output"}
        }
      }},
    responses: [
      ok: {"Fix result", "application/json",
        %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string, example: "complete"},
            fixed_count: %Schema{type: :integer, example: 5},
            remaining: %Schema{type: :integer, example: 0},
            level: %Schema{type: :string, example: "autonomous"},
            scope: %Schema{type: :string, example: "all"},
            dry_run: %Schema{type: :boolean, example: false},
            duration_ms: %Schema{type: :integer, example: 2500}
          }
        }},
      unprocessable_entity: {"Fix failed", "application/json",
        %Schema{
          type: :object,
          properties: %{
            error: %Schema{type: :string, example: "Invalid healing level"}
          }
        }}
    ]
  )

  @doc """
  POST /api/autoheal/fix

  Apply fixes to detected issues.
  """
  @spec fix(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def fix(conn, params) do
    level = parse_level(Map.get(params, "level", "autonomous"))
    scope = parse_scope(Map.get(params, "scope", "all"))
    dry_run = Map.get(params, "dry_run", false)
    verbose = Map.get(params, "verbose", false)

    Logger.info("[AutohealAPI] Fix request: level=#{level}, scope=#{scope}, dry_run=#{dry_run}")

    case AutoHealing.fix(level: level, scope: scope, dry_run: dry_run, verbose: verbose) do
      {:ok, result} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: result.status,
          fixed_count: result.fixed_count,
          remaining: result.remaining,
          level: result.level,
          scope: result.scope,
          dry_run: result.dry_run,
          duration_ms: result.duration_ms
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:continuous,
    summary: "Run continuous healing",
    description: """
    Run multiple healing cycles until the system is healthy.

    Executes specified number of healing cycles at the given level.
    """,
    parameters: [],
    request_body: {"Continuous request", "application/json",
      %Schema{
        type: :object,
        properties: %{
          cycles: %Schema{type: :integer, example: 5, description: "Number of healing cycles"},
          level: %Schema{type: :string, example: "autonomous", description: "Healing level"},
          scope: %Schema{type: :string, example: "all", description: "Healing scope"},
          verbose: %Schema{type: :boolean, example: false, description: "Enable verbose output"}
        }
      }},
    responses: [
      ok: {"Continuous result", "application/json",
        %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string, example: "complete"},
            cycles_completed: %Schema{type: :integer, example: 5},
            total_fixed: %Schema{type: :integer, example: 12},
            level: %Schema{type: :string, example: "autonomous"},
            scope: %Schema{type: :string, example: "all"},
            duration_ms: %Schema{type: :integer, example: 15000}
          }
        }}
    ]
  )

  @doc """
  POST /api/autoheal/continuous

  Run continuous healing cycles.
  """
  @spec continuous(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def continuous(conn, params) do
    cycles = Map.get(params, "cycles", 3)
    level = parse_level(Map.get(params, "level", "autonomous"))
    scope = parse_scope(Map.get(params, "scope", "all"))
    verbose = Map.get(params, "verbose", false)

    Logger.info("[AutohealAPI] Continuous request: cycles=#{cycles}, level=#{level}")

    case AutoHealing.continuous(cycles: cycles, level: level, scope: scope, verbose: verbose) do
      {:ok, result} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: result.status,
          cycles_completed: result.cycles_completed,
          total_fixed: result.total_fixed,
          level: result.level,
          scope: result.scope,
          duration_ms: result.duration_ms
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:report,
    summary: "Generate healing report",
    description: """
    Generate a comprehensive healing report.

    Returns statistics about detected issues, fixes applied, and success rate.
    """,
    parameters: [
      verbose: [
        in: :query,
        description: "Include detailed breakdown",
        type: :boolean,
        example: false
      ]
    ],
    responses: [
      ok: {"Healing report", "application/json",
        %Schema{
          type: :object,
          properties: %{
            generated_at: %Schema{type: :string, format: "date-time"},
            total_detected: %Schema{type: :integer, example: 0},
            total_fixed: %Schema{type: :integer, example: 0},
            success_rate: %Schema{type: :integer, example: 100},
            quality_score: %Schema{type: :integer, example: 100},
            by_category: %Schema{
              type: :object,
              properties: %{
                compilation: %Schema{type: :object},
                tests: %Schema{type: :object},
                quality: %Schema{type: :object},
                network: %Schema{type: :object}
              }
            },
            path: %Schema{type: :string, example: ".claude/reports/healing/2025-12-23-autoheal-report.json"}
          }
        }}
    ]
  )

  @doc """
  GET /api/autoheal/report

  Generate healing report.
  """
  @spec report(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def report(conn, params) do
    verbose = Map.get(params, "verbose", false)

    Logger.info("[AutohealAPI] Report request: verbose=#{verbose}")

    case AutoHealing.report(verbose: verbose) do
      {:ok, report} ->
        conn
        |> put_status(:ok)
        |> json(%{
          generated_at: report.generated_at,
          total_detected: report.total_detected,
          total_fixed: report.total_fixed,
          success_rate: report.success_rate,
          quality_score: report.quality_score,
          by_category: report.by_category,
          path: report.path
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:levels,
    summary: "List healing levels",
    description: """
    List all available healing levels with descriptions.

    Returns the 5-level healing capability progression.
    """,
    parameters: [],
    responses: [
      ok: {"Healing levels", "application/json",
        %Schema{
          type: :object,
          properties: %{
            levels: %Schema{
              type: :array,
              items: %Schema{
                type: :object,
                properties: %{
                  level: %Schema{type: :string, example: "autonomous"},
                  description: %Schema{type: :string, example: "L5: Complete self-management without intervention"}
                }
              }
            }
          }
        }}
    ]
  )

  @doc """
  GET /api/autoheal/levels

  List available healing levels.
  """
  @spec levels(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def levels(conn, _params) do
    Logger.info("[AutohealAPI] Levels request")

    level_list = AutoHealing.list_levels()

    levels =
      Enum.map(level_list, fn level ->
        %{
          level: level,
          description: AutoHealing.level_description(level)
        }
      end)

    conn
    |> put_status(:ok)
    |> json(%{levels: levels})
  end

  operation(:seadf,
    summary: "Get SEADF status",
    description: """
    Get the status of SEADF (Self-Evolving Autonomous Development Framework) integration.

    Returns coordinator status, healing level, and quality preservation metrics.
    """,
    parameters: [],
    responses: [
      ok: {"SEADF status", "application/json",
        %Schema{
          type: :object,
          properties: %{
            coordinator_running: %Schema{type: :boolean, example: true},
            level: %Schema{type: :string, example: "autonomous"},
            auto_rollback: %Schema{type: :boolean, example: true},
            quality_preservation: %Schema{type: :string, example: "100/100"}
          }
        }}
    ]
  )

  @doc """
  GET /api/autoheal/seadf

  Get SEADF integration status.
  """
  @spec seadf(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def seadf(conn, _params) do
    Logger.info("[AutohealAPI] SEADF request")

    status = AutoHealing.seadf_status()

    conn
    |> put_status(:ok)
    |> json(%{
      coordinator_running: status.coordinator_running,
      level: status.level,
      auto_rollback: status.auto_rollback,
      quality_preservation: status.quality_preservation
    })
  end

  operation(:history,
    summary: "Get healing history",
    description: """
    Get healing history from the blackboard.

    Returns past healing events and operations.
    """,
    parameters: [
      limit: [
        in: :query,
        description: "Maximum number of history entries",
        type: :integer,
        example: 20
      ]
    ],
    responses: [
      ok: {"Healing history", "application/json",
        %Schema{
          type: :object,
          properties: %{
            history: %Schema{type: :array, items: %Schema{type: :object}},
            count: %Schema{type: :integer, example: 10}
          }
        }}
    ]
  )

  @doc """
  GET /api/autoheal/history

  Get healing history.
  """
  @spec history(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def history(conn, params) do
    limit = Map.get(params, "limit", 20)

    Logger.info("[AutohealAPI] History request: limit=#{limit}")

    case AutoHealing.get_history(limit: limit) do
      {:ok, history} ->
        conn
        |> put_status(:ok)
        |> json(%{
          history: history,
          count: length(history)
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:trinity,
    summary: "Get Trinity Bridge status for healing",
    description: """
    Get the status of Holy Trinity verification systems for healing operations.

    Returns status for Prolog (healing rules), Lean4 (correctness proofs), and KuzuDB (network validation).
    """,
    parameters: [],
    responses: [
      ok: {"Trinity status", "application/json",
        %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string, example: "operational"},
            prolog: %Schema{
              type: :object,
              properties: %{
                files: %Schema{type: :integer, example: 29},
                valid: %Schema{type: :boolean, example: true},
                status: %Schema{type: :string, example: "connected"}
              }
            },
            lean4: %Schema{
              type: :object,
              properties: %{
                files: %Schema{type: :integer, example: 70444},
                valid: %Schema{type: :boolean, example: true},
                status: %Schema{type: :string, example: "connected"}
              }
            },
            kuzudb: %Schema{
              type: :object,
              properties: %{
                files: %Schema{type: :integer, example: 18},
                valid: %Schema{type: :boolean, example: true},
                status: %Schema{type: :string, example: "connected"}
              }
            },
            confidence_score: %Schema{type: :number, example: 0.95},
            healing_rules_verified: %Schema{type: :boolean, example: true},
            correctness_proven: %Schema{type: :boolean, example: true},
            network_validated: %Schema{type: :boolean, example: true}
          }
        }}
    ]
  )

  @doc """
  GET /api/autoheal/trinity

  Get Trinity Bridge status for healing operations.
  """
  @spec trinity(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def trinity(conn, _params) do
    Logger.info("[AutohealAPI] Trinity request")

    case AutoHealing.get_trinity_status() do
      {:ok, trinity} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: if(trinity.overall == :verified, do: "operational", else: "degraded"),
          prolog: %{
            files: trinity.prolog.files,
            valid: trinity.prolog.valid,
            status: trinity.prolog.status
          },
          lean4: %{
            files: trinity.lean4.files,
            valid: trinity.lean4.valid,
            status: trinity.lean4.status
          },
          kuzudb: %{
            files: trinity.kuzudb.files,
            valid: trinity.kuzudb.valid,
            status: trinity.kuzudb.status
          },
          confidence_score: trinity.confidence_score,
          healing_rules_verified: trinity.healing_rules_verified,
          correctness_proven: trinity.correctness_proven,
          network_validated: trinity.network_validated,
          last_verification: trinity.last_verification
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: inspect(reason)})
    end
  end

  # Private helpers

  defp parse_scope("all"), do: :all
  defp parse_scope("compilation"), do: :compilation
  defp parse_scope("tests"), do: :tests
  defp parse_scope("quality"), do: :quality
  defp parse_scope("network"), do: :network
  defp parse_scope(_), do: :all

  defp parse_level("reactive"), do: :reactive
  defp parse_level("predictive"), do: :predictive
  defp parse_level("preventive"), do: :preventive
  defp parse_level("evolutionary"), do: :evolutionary
  defp parse_level("autonomous"), do: :autonomous
  defp parse_level(_), do: :autonomous
end
