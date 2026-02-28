defmodule PrismaticWeb.API.EvoStatsController do
  @moduledoc """
  API Controller for EvoStats - Monte Carlo + Genetics Evolutionary Optimization

  Provides REST endpoints for evolutionary optimization operations including:
  - Starting and stopping evolution runs
  - Retrieving real-time evolution status
  - Accessing fitness landscapes and populations
  - Multi-objective Pareto frontier analysis
  - Bayesian genetics configuration
  - Convergence diagnostics and AIAD recommendations

  Authority: COSMIC CLEARANCE | Classification: EVOLUTIONARY OPTIMIZATION API
  """

  use PrismaticWeb, :controller

  alias Prismatic.EvoStats
  alias PrismaticWeb.ErrorView

  action_fallback PrismaticWeb.FallbackController

  @doc """
  Start a new evolution run

  POST /api/evo_stats/evolve
  {
    "objective": "osint_quality",
    "generations": 100,
    "population_size": 50,
    "parameters": {
      "search_depth": {"type": "uniform", "min": 1, "max": 10},
      "timeout_ms": {"type": "normal", "mean": 5000, "std": 1000}
    },
    "options": {
      "multi_objective": true,
      "bayesian_genetics": true,
      "aiad_guidance": true
    }
  }
  """
  def evolve(conn, params) do
    objective = parse_objective(params["objective"] || "performance")
    generations = max(1, min(1000, params["generations"] || 50))
    population_size = max(10, min(200, params["population_size"] || 30))
    parameters = parse_parameters(params["parameters"] || %{})
    options = parse_options(params["options"] || %{})

    evolution_config = %{
      objective: objective,
      generations: generations,
      population_size: population_size,
      parameters: parameters,
      options: options
    }

    case EvoStats.start_evolution(evolution_config) do
      {:ok, session_id} ->
        conn
        |> put_status(:created)
        |> json(%{
          session_id: session_id,
          status: "started",
          message: "Evolution run initiated successfully"
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> put_view(ErrorView)
        |> render("error.json", error: reason)
    end
  end

  @doc """
  Get evolution run status

  GET /api/evo_stats/status/:session_id
  """
  def status(conn, %{"session_id" => session_id}) do
    case EvoStats.get_status(session_id) do
      {:ok, status} ->
        conn
        |> put_status(:ok)
        |> json(%{
          session_id: session_id,
          status: status.state,
          generation: status.generation,
          best_fitness: status.best_fitness,
          avg_fitness: status.avg_fitness,
          diversity: status.diversity,
          convergence: status.convergence,
          aiad_recommendations: status.aiad_recommendations,
          timestamp: status.timestamp
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Evolution session not found"})
    end
  end

  @doc """
  Stop an evolution run

  POST /api/evo_stats/stop/:session_id
  """
  def stop(conn, %{"session_id" => session_id}) do
    case EvoStats.stop_evolution(session_id) do
      {:ok, final_status} ->
        conn
        |> put_status(:ok)
        |> json(%{
          session_id: session_id,
          status: "stopped",
          final_generation: final_status.generation,
          best_fitness: final_status.best_fitness,
          message: "Evolution run stopped successfully"
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Evolution session not found"})

      {:error, :already_stopped} ->
        conn
        |> put_status(:conflict)
        |> json(%{error: "Evolution session already stopped"})
    end
  end

  @doc """
  Get fitness landscape data

  GET /api/evo_stats/landscape/:session_id
  """
  def landscape(conn, %{"session_id" => session_id} = params) do
    limit = min(1000, String.to_integer(params["limit"] || "100"))
    include_history = params["include_history"] == "true"

    case EvoStats.get_fitness_landscape(session_id, limit: limit, include_history: include_history) do
      {:ok, landscape} ->
        conn
        |> put_status(:ok)
        |> json(%{
          session_id: session_id,
          evaluated_points: length(landscape.points),
          best_point: landscape.best,
          pareto_front: landscape.pareto_front,
          objectives: landscape.objectives,
          confidence_intervals: landscape.confidence_intervals,
          hypervolume: landscape.hypervolume
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Evolution session not found"})
    end
  end

  @doc """
  Get current population

  GET /api/evo_stats/population/:session_id
  """
  def population(conn, %{"session_id" => session_id}) do
    case EvoStats.get_population(session_id) do
      {:ok, population} ->
        conn
        |> put_status(:ok)
        |> json(%{
          session_id: session_id,
          generation: population.generation,
          size: length(population.individuals),
          individuals: Enum.map(population.individuals, &format_individual/1),
          diversity_metrics: population.diversity,
          elite_count: length(population.elite)
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Evolution session not found"})
    end
  end

  @doc """
  Get convergence diagnostics

  GET /api/evo_stats/convergence/:session_id
  """
  def convergence(conn, %{"session_id" => session_id}) do
    case EvoStats.get_convergence_diagnostics(session_id) do
      {:ok, diagnostics} ->
        conn
        |> put_status(:ok)
        |> json(%{
          session_id: diagnostics.session_id,
          converged: diagnostics.converged,
          geweke_test: diagnostics.geweke_test,
          gelman_rubin_test: diagnostics.gelman_rubin_test,
          effective_sample_size: diagnostics.effective_sample_size,
          adaptive_recommendations: diagnostics.adaptive_recommendations,
          stagnation_detected: diagnostics.stagnation_detected,
          confidence_level: diagnostics.confidence_level
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Evolution session not found"})
    end
  end

  @doc """
  Get AIAD recommendations

  GET /api/evo_stats/aiad/:session_id
  """
  def aiad_recommendations(conn, %{"session_id" => session_id}) do
    case EvoStats.get_aiad_recommendations(session_id) do
      {:ok, recommendations} ->
        conn
        |> put_status(:ok)
        |> json(%{
          session_id: session_id,
          agents:
            Enum.map(recommendations.agents, fn {agent_type, recommendation} ->
              %{
                agent: agent_type,
                recommendation: recommendation.suggestion,
                confidence: recommendation.confidence,
                evidence: recommendation.evidence,
                performance_score: recommendation.performance_score
              }
            end),
          summary: recommendations.summary,
          performance_metrics: recommendations.performance_metrics
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Evolution session not found"})
    end
  end

  @doc """
  Configure Bayesian genetics parameters

  PUT /api/evo_stats/bayesian/:session_id
  {
    "distributions": {
      "search_depth": {"type": "truncated_normal", "mean": 5, "std": 2, "bounds": [1, 10]},
      "timeout_ms": {"type": "log_normal", "mu": 8.5, "sigma": 0.5}
    },
    "uncertainty_quantification": true,
    "confidence_level": 0.95
  }
  """
  def update_bayesian_config(conn, %{"session_id" => session_id} = params) do
    distributions = parse_distributions(params["distributions"] || %{})
    uncertainty_quantification = params["uncertainty_quantification"] || true
    confidence_level = max(0.8, min(0.99, params["confidence_level"] || 0.95))

    config = %{
      distributions: distributions,
      uncertainty_quantification: uncertainty_quantification,
      confidence_level: confidence_level
    }

    case EvoStats.update_bayesian_config(session_id, config) do
      {:ok, updated_config} ->
        conn
        |> put_status(:ok)
        |> json(%{
          session_id: session_id,
          message: "Bayesian genetics configuration updated",
          config: updated_config
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Evolution session not found"})

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: reason})
    end
  end

  @doc """
  Export evolution results

  GET /api/evo_stats/export/:session_id?format=json|csv
  """
  def export(conn, %{"session_id" => session_id} = params) do
    format = params["format"] || "json"

    case EvoStats.export_results(session_id, format: format) do
      {:ok, data, content_type} ->
        filename = "evo_stats_#{session_id}.#{format}"

        conn
        |> put_resp_content_type(content_type)
        |> put_resp_header("content-disposition", "attachment; filename=\"#{filename}\"")
        |> send_resp(200, data)

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Evolution session not found"})

      {:error, :unsupported_format} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Unsupported export format. Use 'json' or 'csv'"})
    end
  end

  @doc """
  List evolution sessions

  GET /api/evo_stats/sessions
  """
  def list_sessions(conn, params) do
    limit = min(100, String.to_integer(params["limit"] || "20"))
    offset = String.to_integer(params["offset"] || "0")
    status_filter = params["status"]

    case EvoStats.list_sessions(limit: limit, offset: offset, status: status_filter) do
      {:ok, sessions} ->
        conn
        |> put_status(:ok)
        |> json(%{
          sessions: Enum.map(sessions, &format_session_summary/1),
          total: length(sessions)
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: reason})
    end
  end

  @doc """
  Health check for EvoStats system

  GET /api/evo_stats/health
  """
  def health(conn, _params) do
    case EvoStats.health_check() do
      {:ok, health_status} ->
        conn
        |> put_status(:ok)
        |> json(%{
          status: "healthy",
          coordinator: health_status.coordinator,
          fitness_landscape: health_status.fitness_landscape,
          telemetry_bridge: health_status.telemetry_bridge,
          active_sessions: health_status.active_sessions,
          system_resources: health_status.system_resources,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          status: "unhealthy",
          error: reason,
          timestamp: DateTime.utc_now()
        })
    end
  end

  ## Private Functions

  defp parse_objective(objective_string) do
    case objective_string do
      "osint_quality" -> :osint_quality
      "risk_optimization" -> :risk_optimization
      "performance" -> :performance
      "multi_objective" -> :multi_objective
      _ -> :performance
    end
  end

  defp parse_parameters(parameters_map) when is_map(parameters_map) do
    # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
    Map.new(parameters_map, fn {name, config} ->
      atom_name = PrismaticSafety.AtomSafety.safe_to_atom!(name, :evo_parameter_names, :unknown_parameter)
      {atom_name, parse_parameter_config(config)}
    end)
  end

  defp parse_parameter_config(%{"type" => "uniform", "min" => min, "max" => max}) do
    {:uniform, %{min: min, max: max}}
  end

  defp parse_parameter_config(%{"type" => "normal", "mean" => mean, "std" => std}) do
    {:normal, %{mean: mean, std: std}}
  end

  defp parse_parameter_config(%{"type" => "log_normal", "mu" => mu, "sigma" => sigma}) do
    {:log_normal, %{mu: mu, sigma: sigma}}
  end

  defp parse_parameter_config(%{"type" => "beta", "alpha" => alpha, "beta" => beta}) do
    {:beta, %{alpha: alpha, beta: beta}}
  end

  defp parse_parameter_config(_), do: {:uniform, %{min: 0, max: 1}}

  defp parse_options(options_map) do
    %{
      multi_objective: Map.get(options_map, "multi_objective", false),
      bayesian_genetics: Map.get(options_map, "bayesian_genetics", true),
      aiad_guidance: Map.get(options_map, "aiad_guidance", true),
      convergence_detection: Map.get(options_map, "convergence_detection", true),
      elite_preservation: Map.get(options_map, "elite_preservation", true),
      diversity_injection: Map.get(options_map, "diversity_injection", false)
    }
  end

  defp parse_distributions(distributions_map) when is_map(distributions_map) do
    # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
    Map.new(distributions_map, fn {name, config} ->
      atom_name = PrismaticSafety.AtomSafety.safe_to_atom!(name, :evo_parameter_names, :unknown_parameter)
      {atom_name, parse_distribution_config(config)}
    end)
  end

  defp parse_distribution_config(%{"type" => "truncated_normal", "mean" => mean, "std" => std, "bounds" => [min, max]}) do
    {:truncated_normal, %{mean: mean, std: std, bounds: {min, max}}}
  end

  defp parse_distribution_config(config), do: parse_parameter_config(config)

  defp format_individual(individual) do
    %{
      id: individual.id,
      fitness: individual.fitness,
      parameters: individual.parameters,
      age: individual.age,
      is_elite: individual.elite?
    }
  end

  defp format_session_summary(session) do
    %{
      session_id: session.id,
      objective: session.objective,
      status: session.status,
      generation: session.current_generation,
      best_fitness: session.best_fitness,
      started_at: session.started_at,
      updated_at: session.updated_at,
      converged: session.converged?
    }
  end
end
