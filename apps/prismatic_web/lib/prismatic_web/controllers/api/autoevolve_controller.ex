defmodule PrismaticWeb.API.AutoevolveController do
  @moduledoc """
  REST API controller for autonomous self-evolving development.

  Provides HTTP endpoints for:
  - Evolution cycle execution
  - Genetic algorithm operations (Mendelize)
  - Mycelial network propagation
  - MEGA-EVOLVE unified cycles
  - Status and health monitoring

  ## Endpoints

  - `GET /api/autoevolve/status` - Get evolution status
  - `POST /api/autoevolve/evolve` - Run evolution cycle
  - `POST /api/autoevolve/analyze` - Run analysis
  - `POST /api/autoevolve/mendelize` - Run genetic evolution
  - `POST /api/autoevolve/mycelialize` - Run mycelial propagation
  - `POST /api/autoevolve/mega` - Run MEGA-EVOLVE cycle
  - `GET /api/autoevolve/agents` - Get agent statistics
  - `GET /api/autoevolve/trinity` - Get Trinity Bridge status

  ## OpenAPI Documentation

  All endpoints are documented with OpenApiSpex schemas for automatic
  OpenAPI/Swagger documentation generation.

  Authority: SUPREME | Classification: EVOLUTIONARY API
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias Prismatic.AutoEvolution

  require Logger

  # OpenAPI operation specifications

  operation(:status,
    summary: "Get evolution status",
    description: """
    Get the current status of the autonomous evolution system.

    Returns quality score, transcendence metrics, and system health indicators.
    """,
    parameters: [],
    responses: [
      ok: {"Evolution status", "application/json",
        %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string, example: "operational"},
            quality_score: %Schema{type: :integer, example: 100},
            transcendence_score: %Schema{type: :integer, example: 85},
            amplification_factor: %Schema{type: :number, example: 2.5},
            success_rate: %Schema{type: :integer, example: 100}
          }
        }}
    ]
  )

  @doc """
  GET /api/autoevolve/status

  Get the current evolution status.
  """
  @spec status(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def status(conn, _params) do
    Logger.info("[AutoevolveAPI] Status request")

    case AutoEvolution.get_status() do
      {:ok, status} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: "operational",
          quality_score: status.quality_score,
          transcendence_score: status.transcendence_score,
          amplification_factor: status.amplification_factor,
          success_rate: status.success_rate
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:evolve,
    summary: "Run evolution cycle",
    description: """
    Execute an evolution cycle with specified parameters.

    Runs autonomous evolution across specified scopes with quality preservation.
    """,
    parameters: [],
    request_body: {"Evolution request", "application/json",
      %Schema{
        type: :object,
        properties: %{
          cycles: %Schema{type: :integer, example: 5, description: "Number of evolution cycles"},
          scope: %Schema{type: :string, example: "all", description: "Evolution scope: all, agents, commands, workflows"}
        }
      }},
    responses: [
      ok: {"Evolution result", "application/json",
        %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string, example: "complete"},
            improvements: %Schema{type: :integer, example: 12},
            cycles_completed: %Schema{type: :integer, example: 5},
            quality_score: %Schema{type: :integer, example: 100}
          }
        }},
      unprocessable_entity: {"Evolution failed", "application/json",
        %Schema{
          type: :object,
          properties: %{
            error: %Schema{type: :string, example: "Evolution failed"}
          }
        }}
    ]
  )

  @doc """
  POST /api/autoevolve/evolve

  Run an evolution cycle.
  """
  @spec evolve(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def evolve(conn, params) do
    cycles = Map.get(params, "cycles", 5)
    scope = parse_scope(Map.get(params, "scope", "all"))

    Logger.info("[AutoevolveAPI] Evolve request: cycles=#{cycles}, scope=#{scope}")

    case AutoEvolution.evolve(cycles: cycles, scope: scope) do
      {:ok, result} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: result.status,
          improvements: result.improvements,
          cycles_completed: result.cycles_completed,
          quality_score: result.quality_score
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:analyze,
    summary: "Run analysis",
    description: """
    Analyze the current state of the AIAD ecosystem without making changes.

    Returns detailed metrics about agents, commands, workflows, and quality.
    """,
    parameters: [],
    request_body: {"Analysis request", "application/json",
      %Schema{
        type: :object,
        properties: %{
          verbose: %Schema{type: :boolean, example: false, description: "Enable verbose output"}
        }
      }},
    responses: [
      ok: {"Analysis result", "application/json",
        %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string, example: "complete"},
            total_agents: %Schema{type: :integer, example: 344},
            total_commands: %Schema{type: :integer, example: 177},
            quality_score: %Schema{type: :integer, example: 100}
          }
        }}
    ]
  )

  @doc """
  POST /api/autoevolve/analyze

  Run ecosystem analysis.
  """
  @spec analyze(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def analyze(conn, params) do
    verbose = Map.get(params, "verbose", false)

    Logger.info("[AutoevolveAPI] Analyze request: verbose=#{verbose}")

    case AutoEvolution.analyze(verbose: verbose) do
      {:ok, result} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: "complete",
          total_agents: result.total_agents,
          total_commands: result.total_commands,
          quality_score: result.quality_score,
          network_coverage: result.network_coverage
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:mendelize,
    summary: "Run genetic evolution",
    description: """
    Execute genetic algorithm evolution on agent population.

    Uses selection, crossover, and mutation to evolve agents across generations.
    """,
    parameters: [],
    request_body: {"Mendelize request", "application/json",
      %Schema{
        type: :object,
        properties: %{
          generations: %Schema{type: :integer, example: 3, description: "Number of generations"}
        }
      }},
    responses: [
      ok: {"Mendelize result", "application/json",
        %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string, example: "complete"},
            improvement: %Schema{type: :number, example: 15.5},
            elite_count: %Schema{type: :integer, example: 17},
            generations_completed: %Schema{type: :integer, example: 3}
          }
        }}
    ]
  )

  @doc """
  POST /api/autoevolve/mendelize

  Run genetic evolution.
  """
  @spec mendelize(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def mendelize(conn, params) do
    generations = Map.get(params, "generations", 3)

    Logger.info("[AutoevolveAPI] Mendelize request: generations=#{generations}")

    case AutoEvolution.mendelize(generations: generations) do
      {:ok, result} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: result.status,
          improvement: result.improvement,
          elite_count: result.elite_count,
          generations_completed: result.generations_completed
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:mycelialize,
    summary: "Run mycelial propagation",
    description: """
    Execute mycelial network propagation to connect agents.

    Strengthens cross-domain connections in the agent network.
    """,
    parameters: [],
    request_body: {"Mycelialize request", "application/json",
      %Schema{
        type: :object,
        properties: %{
          cycles: %Schema{type: :integer, example: 5, description: "Number of propagation cycles"}
        }
      }},
    responses: [
      ok: {"Mycelialize result", "application/json",
        %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string, example: "complete"},
            coverage: %Schema{type: :number, example: 97.8},
            connected_count: %Schema{type: :integer, example: 337},
            cycles_completed: %Schema{type: :integer, example: 5}
          }
        }}
    ]
  )

  @doc """
  POST /api/autoevolve/mycelialize

  Run mycelial propagation.
  """
  @spec mycelialize(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def mycelialize(conn, params) do
    cycles = Map.get(params, "cycles", 5)

    Logger.info("[AutoevolveAPI] Mycelialize request: cycles=#{cycles}")

    case AutoEvolution.mycelialize(cycles: cycles) do
      {:ok, result} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: result.status,
          coverage: result.coverage,
          connected_count: result.connected_count,
          cycles_completed: result.cycles_completed
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:mega_evolve,
    summary: "Run MEGA-EVOLVE unified cycle",
    description: """
    Execute complete unified evolution cycle.

    Phases: GATHER -> ANALYZE -> MENDELIZE -> MYCELIALIZE -> META-EVOLVE -> EXECUTE
    """,
    parameters: [],
    responses: [
      ok: {"MEGA-EVOLVE result", "application/json",
        %Schema{
          type: :object,
          properties: %{
            status: %Schema{type: :string, example: "complete"},
            improvements: %Schema{type: :integer, example: 25},
            quality_score: %Schema{type: :integer, example: 100},
            phases_completed: %Schema{type: :array, items: %Schema{type: :string}}
          }
        }}
    ]
  )

  @doc """
  POST /api/autoevolve/mega

  Run MEGA-EVOLVE unified cycle.
  """
  @spec mega_evolve(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def mega_evolve(conn, _params) do
    Logger.info("[AutoevolveAPI] MEGA-EVOLVE request")

    case AutoEvolution.mega_evolve() do
      {:ok, result} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: result.status,
          improvements: result.improvements,
          quality_score: result.quality_score,
          phases_completed: result.phases_completed
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: inspect(reason)})
    end
  end

  operation(:agents,
    summary: "Get agent statistics",
    description: """
    Get statistics about the AIAD agent population.

    Returns counts by tier (elite, strategic, tactical, domain) and network metrics.
    """,
    parameters: [],
    responses: [
      ok: {"Agent statistics", "application/json",
        %Schema{
          type: :object,
          properties: %{
            total: %Schema{type: :integer, example: 344},
            elite: %Schema{type: :integer, example: 17},
            strategic: %Schema{type: :integer, example: 69},
            tactical: %Schema{type: :integer, example: 172},
            domain: %Schema{type: :integer, example: 86},
            connected: %Schema{type: :integer, example: 337},
            unconnected: %Schema{type: :integer, example: 7},
            coverage: %Schema{type: :number, example: 97.8}
          }
        }}
    ]
  )

  @doc """
  GET /api/autoevolve/agents

  Get agent population statistics.
  """
  @spec agents(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def agents(conn, _params) do
    Logger.info("[AutoevolveAPI] Agents request")

    stats = AutoEvolution.get_agent_stats()

    conn
    |> put_status(:ok)
    |> json(stats)
  end

  operation(:trinity,
    summary: "Get Trinity Bridge status",
    description: """
    Get the status of Holy Trinity verification systems.

    Returns status for Prolog, Lean4, and KuzuDB validation engines.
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
                valid: %Schema{type: :boolean, example: true}
              }
            },
            lean4: %Schema{
              type: :object,
              properties: %{
                files: %Schema{type: :integer, example: 70444},
                valid: %Schema{type: :boolean, example: true}
              }
            },
            kuzudb: %Schema{
              type: :object,
              properties: %{
                files: %Schema{type: :integer, example: 18},
                valid: %Schema{type: :boolean, example: true}
              }
            }
          }
        }}
    ]
  )

  @doc """
  GET /api/autoevolve/trinity

  Get Trinity Bridge status.
  """
  @spec trinity(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def trinity(conn, _params) do
    Logger.info("[AutoevolveAPI] Trinity request")

    case AutoEvolution.get_trinity_status() do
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
  defp parse_scope("agents"), do: :agents
  defp parse_scope("commands"), do: :commands
  defp parse_scope("workflows"), do: :workflows
  defp parse_scope("mcp"), do: :mcp
  defp parse_scope(_), do: :all
end
