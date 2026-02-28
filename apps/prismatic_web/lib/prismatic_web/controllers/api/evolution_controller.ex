defmodule PrismaticWeb.API.EvolutionController do
  @moduledoc """
  API Controller for AIAD Ecosystem Evolution System

  Provides REST endpoints for evolution operations including:
  - Full evolution cycles
  - Individual phase execution
  - Mycelial propagation
  - Genetic operations
  - Ecosystem health monitoring

  Authority: SUPREME | Classification: EVOLUTIONARY API
  """

  use PrismaticWeb, :controller

  alias Prismatic.Evolution
  alias PrismaticWeb.ErrorView

  action_fallback PrismaticWeb.FallbackController

  @doc """
  Execute full evolution cycle

  POST /api/evolution/execute
  {
    "scope": "all",
    "intensity": "moderate",
    "options": {
      "mycelial": true,
      "genetic": true,
      "staged": true
    }
  }
  """
  def execute(conn, params) do
    scope = parse_scope(params["scope"] || "all")
    intensity = parse_intensity(params["intensity"] || "moderate")
    options = parse_options(params["options"] || %{})

    case Evolution.execute_full_cycle(scope, intensity, options) do
      {:ok, result} ->
        conn
        |> put_status(:ok)
        |> render("evolution_result.json", result: result)

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> put_view(ErrorView)
        |> render("error.json", error: reason)
    end
  end

  @doc """
  Execute specific evolution phase

  POST /api/evolution/phase/:phase
  {
    "scope": "agents",
    "intensity": "conservative"
  }
  """
  def execute_phase(conn, %{"phase" => phase} = params) do
    phase_atom = parse_phase(phase)
    scope = parse_scope(params["scope"] || "all")
    intensity = parse_intensity(params["intensity"] || "moderate")
    options = parse_options(params["options"] || %{})

    case Evolution.execute_phase(phase_atom, scope, intensity, options) do
      {:ok, result} ->
        conn
        |> put_status(:ok)
        |> render("phase_result.json", result: result)

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> put_view(ErrorView)
        |> render("error.json", error: reason)
    end
  end

  @doc """
  Execute mycelial propagation

  POST /api/evolution/propagate
  {
    "pattern": "enhanced_coordination_protocol",
    "source_domain": "societies",
    "target_domains": ["osint", "nabla", "catch"]
  }
  """
  def propagate(conn, params) do
    pattern = params["pattern"]
    source_domain = params["source_domain"]
    target_domains = params["target_domains"] || []

    with {:ok, pattern} <- validate_required(pattern, "pattern"),
         {:ok, source_domain} <- validate_required(source_domain, "source_domain"),
         {:ok, target_domains} <- validate_target_domains(target_domains) do
      {:ok, result} = Evolution.propagate_pattern(pattern, source_domain, target_domains)

      conn
      |> put_status(:ok)
      |> render("propagation_result.json", result: result)
    else
      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> put_view(ErrorView)
        |> render("error.json", error: reason)
    end
  end

  @doc """
  Execute genetic operations

  POST /api/evolution/genetic
  {
    "operation": "mutation",
    "args": {
      "agent": "intelligence-fusion-coordinator",
      "fitness_threshold": 95
    }
  }
  """
  def genetic(conn, params) do
    operation = parse_genetic_operation(params["operation"])
    args = params["args"] || %{}

    {:ok, result} = Evolution.genetic_operation(operation, args)

    conn
    |> put_status(:ok)
    |> render("genetic_result.json", result: result)
  end

  @doc """
  Get ecosystem health status

  GET /api/evolution/health
  """
  def health(conn, _params) do
    case Evolution.get_ecosystem_health() do
      {:ok, health_status} ->
        conn
        |> put_status(:ok)
        |> render("health.json", health: health_status)

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> put_view(ErrorView)
        |> render("error.json", error: reason)
    end
  end

  @doc """
  Get evolution session status

  GET /api/evolution/sessions/:session_id
  """
  def session_status(conn, %{"session_id" => session_id}) do
    # Simulate session status retrieval
    session_status = %{
      session_id: session_id,
      status: :in_progress,
      current_phase: :apply,
      progress: 67.3,
      estimated_completion: DateTime.add(DateTime.utc_now(), 15, :minute),
      phases_completed: [:plan, :validate],
      phases_remaining: [:apply, :verify, :report]
    }

    conn
    |> put_status(:ok)
    |> render("session_status.json", session: session_status)
  end

  @doc """
  Get evolution history

  GET /api/evolution/history?limit=10&offset=0
  """
  def history(conn, params) do
    limit = min(100, String.to_integer(params["limit"] || "10"))
    offset = String.to_integer(params["offset"] || "0")

    # Simulate evolution history
    sessions = generate_mock_sessions(limit, offset)

    conn
    |> put_status(:ok)
    |> render("history.json", sessions: sessions)
  end

  ## Private Functions

  defp parse_scope(scope_string) do
    case scope_string do
      "all" -> :all
      "commands" -> :commands
      "agents" -> :agents
      "workflows" -> :workflows
      "mcp" -> :mcp
      "docs" -> :docs
      "ui" -> :ui
      "tests" -> :tests
      "osint" -> :osint
      "nabla" -> :nabla
      "catch" -> :catch
      "societies" -> :societies
      "mycelial" -> :mycelial
      "genetic" -> :genetic
      "emergence" -> :emergence
      _ -> :all
    end
  end

  defp parse_intensity(intensity_string) do
    case intensity_string do
      "conservative" -> :conservative
      "moderate" -> :moderate
      "aggressive" -> :aggressive
      _ -> :moderate
    end
  end

  defp parse_phase(phase_string) do
    case phase_string do
      "plan" -> :plan
      "validate" -> :validate
      "apply" -> :apply
      "verify" -> :verify
      "report" -> :report
      _ -> :plan
    end
  end

  defp parse_genetic_operation(operation_string) do
    case operation_string do
      "mutation" -> :mutation
      "crossover" -> :crossover
      "selection" -> :selection
      _ -> :mutation
    end
  end

  defp parse_options(options_map) do
    %{
      mycelial: Map.get(options_map, "mycelial", false),
      genetic: Map.get(options_map, "genetic", false),
      staged: Map.get(options_map, "staged", true),
      rollback_ready: Map.get(options_map, "rollback_ready", true),
      evidence: Map.get(options_map, "evidence", false),
      compliance: Map.get(options_map, "compliance", false),
      session_id: Map.get(options_map, "session_id")
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp validate_required(nil, field), do: {:error, "Missing required field: #{field}"}
  defp validate_required("", field), do: {:error, "Empty required field: #{field}"}
  defp validate_required(value, _field), do: {:ok, value}

  defp validate_target_domains([]), do: {:error, "Target domains cannot be empty"}
  defp validate_target_domains(domains) when is_list(domains), do: {:ok, domains}
  defp validate_target_domains(_), do: {:error, "Target domains must be a list"}

  defp generate_mock_sessions(limit, _offset) do
    base_time = DateTime.add(DateTime.utc_now(), -24 * 3600, :second)

    Enum.map(0..(limit - 1), fn i ->
      session_time = DateTime.add(base_time, -i * 3600, :second)

      %{
        session_id: "evolution_#{DateTime.to_unix(session_time)}",
        timestamp: session_time,
        scope: Enum.random([:all, :agents, :commands, :workflows]),
        intensity: Enum.random([:conservative, :moderate, :aggressive]),
        status: Enum.random([:success, :error, :in_progress]),
        duration_ms: 30_000 + :rand.uniform(120_000),
        improvements_count: :rand.uniform(25),
        phases_completed: [:plan, :validate, :apply, :verify, :report]
      }
    end)
  end
end
