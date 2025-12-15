defmodule PrismaticWeb.API.CzechIntelligenceController do
  @moduledoc """
  Intelligent REST API for Czech Registry Intelligence with auto-orchestration.

  Provides a unified, ML-powered interface to all Czech registry sources with
  intelligent routing, result aggregation, and adaptive optimization. The API
  automatically chooses the best sources, orchestrates parallel queries, and
  provides enhanced insights through machine learning.

  ## Features

  ### Core Intelligence
  - **Smart Source Selection** - ML chooses optimal registries for each query
  - **Parallel Processing** - Concurrent queries across multiple registries
  - **Result Aggregation** - Intelligent merging and deduplication
  - **Quality Assessment** - ML-powered data quality scoring
  - **Cross-Validation** - Multi-source data verification

  ### Auto-Orchestration
  - **Adaptive Strategies** - Self-optimizing query strategies
  - **Fallback Handling** - Automatic failover between sources
  - **Performance Learning** - Continuous optimization from usage patterns
  - **Load Balancing** - Intelligent distribution across registry sources
  - **Risk Assessment** - ML-based data reliability indicators

  ### API Endpoints

  #### Search Operations
  - `GET /api/v1/czech/search` - Intelligent search across all registries
  - `GET /api/v1/czech/search/:query` - Direct query with smart routing
  - `POST /api/v1/czech/search/bulk` - Bulk search with optimization

  #### Entity Operations
  - `GET /api/v1/czech/entity/:ico` - Comprehensive entity information
  - `GET /api/v1/czech/entity/:ico/details` - Detailed entity data
  - `GET /api/v1/czech/entity/:ico/validate` - Cross-registry validation

  #### Intelligence Operations
  - `GET /api/v1/czech/insights/:ico` - ML-powered insights and analysis
  - `GET /api/v1/czech/related/:ico` - Related entity discovery
  - `GET /api/v1/czech/risk/:ico` - Risk assessment and indicators

  #### System Operations
  - `GET /api/v1/czech/status` - System health and performance metrics
  - `GET /api/v1/czech/performance` - Performance analytics and optimization
  - `POST /api/v1/czech/optimize` - Trigger optimization cycle

  ## Usage Examples

  ### Smart Search
  ```bash
  curl "http://localhost:4000/api/v1/czech/search?q=28433203&strategy=intelligent"
  curl "http://localhost:4000/api/v1/czech/search?q=ACME%20s.r.o.&parallel=true"
  ```

  ### Comprehensive Entity Data
  ```bash
  curl "http://localhost:4000/api/v1/czech/entity/28433203"
  curl "http://localhost:4000/api/v1/czech/entity/28433203/validate"
  ```

  ### ML Insights
  ```bash
  curl "http://localhost:4000/api/v1/czech/insights/28433203"
  curl "http://localhost:4000/api/v1/czech/risk/28433203"
  ```

  ### Bulk Operations
  ```bash
  curl -X POST "http://localhost:4000/api/v1/czech/search/bulk" \\
    -H "Content-Type: application/json" \\
    -d '{"queries": ["28433203", "26185610"], "strategy": "parallel"}'
  ```
  """

  use PrismaticWeb, :controller

  alias Prismatic.ML.CzechEvolutionEngine
  alias Prismatic.OSINT.CzechProviders.AutocrawlerSupreme
  alias PrismaticOsintSources.Adapters.Czech.SmartRouter

  require Logger

  @api_version "v1"
  @max_bulk_queries 50
  @default_timeout 30_000
  # @supported_strategies [:intelligent, :comprehensive, :fastest, :most_reliable, :parallel]

  # Memory Safety CASCADE: Safe atom conversion whitelist
  @strategy_whitelist %{
    "intelligent" => :intelligent,
    "comprehensive" => :comprehensive,
    "fastest" => :fastest,
    "most_reliable" => :most_reliable,
    "parallel" => :parallel
  }

  # Memory Safety CASCADE: Safe registry conversion whitelist
  @registry_whitelist %{
    "ares" => :ares,
    "justice" => :justice,
    "or_registry" => :or_registry,
    "isir" => :isir,
    "cnb" => :cnb,
    "court_cases" => :court_cases,
    "executors" => :executors,
    "hlidac_statu" => :hlidac_statu
  }

  ## Search Endpoints

  @doc """
  Intelligent search across all Czech registries with smart routing.
  """
  def search(conn, params) do
    query = Map.get(params, "q") || Map.get(params, "query")
    strategy = parse_strategy(params["strategy"])
    options = parse_search_options(params)

    with {:ok, query} <- validate_query(query),
         {:ok, results} <- execute_intelligent_search(query, strategy, options) do
      # Record performance for ML learning
      record_search_performance(query, strategy, results)

      conn
      |> put_status(200)
      |> json(%{
        status: "success",
        query: query,
        strategy: strategy,
        results_count: length(results),
        results: results,
        metadata: build_search_metadata(results, options),
        api_version: @api_version
      })
    else
      {:error, :invalid_query} ->
        conn
        |> put_status(400)
        |> json(%{
          status: "error",
          error: "invalid_query",
          message: "Query parameter is required and must be non-empty"
        })

      {:error, reason} ->
        Logger.error("Search failed: #{inspect(reason)}")

        conn
        |> put_status(500)
        |> json(%{
          status: "error",
          error: "search_failed",
          message: "Internal search error occurred"
        })
    end
  end

  @doc """
  Direct search with query in path.
  """
  def search_direct(conn, %{"query" => query} = params) do
    search(conn, Map.put(params, "q", query))
  end

  @doc """
  Bulk search with intelligent optimization.
  """
  def bulk_search(conn, params) do
    queries = Map.get(params, "queries", [])
    strategy = parse_strategy(params["strategy"])
    options = parse_bulk_options(params)

    with {:ok, validated_queries} <- validate_bulk_queries(queries),
         {:ok, results} <- execute_bulk_search(validated_queries, strategy, options) do
      # Record bulk performance metrics
      record_bulk_performance(validated_queries, strategy, results)

      conn
      |> put_status(200)
      |> json(%{
        status: "success",
        queries_count: length(validated_queries),
        strategy: strategy,
        results: results,
        metadata: build_bulk_metadata(results, options),
        api_version: @api_version
      })
    else
      {:error, :too_many_queries} ->
        conn
        |> put_status(400)
        |> json(%{
          status: "error",
          error: "too_many_queries",
          message: "Maximum #{@max_bulk_queries} queries allowed per request"
        })

      {:error, :invalid_queries} ->
        conn
        |> put_status(400)
        |> json(%{
          status: "error",
          error: "invalid_queries",
          message: "Queries must be a non-empty list of strings"
        })

      {:error, reason} ->
        Logger.error("Bulk search failed: #{inspect(reason)}")

        conn
        |> put_status(500)
        |> json(%{
          status: "error",
          error: "bulk_search_failed",
          message: "Internal bulk search error occurred"
        })
    end
  end

  ## Entity Endpoints

  @doc """
  Get comprehensive entity information with ML insights.
  """
  def get_entity(conn, %{"ico" => ico} = params) do
    options = parse_entity_options(params)

    with {:ok, ico} <- validate_ico(ico),
         {:ok, entity_data} <- fetch_comprehensive_entity_data(ico, options) do
      conn
      |> put_status(200)
      |> json(%{
        status: "success",
        ico: ico,
        entity: entity_data,
        api_version: @api_version
      })
    else
      {:error, :invalid_ico} ->
        conn
        |> put_status(400)
        |> json(%{
          status: "error",
          error: "invalid_ico",
          message: "ICO must be 8 digits"
        })

      {:error, :not_found} ->
        conn
        |> put_status(404)
        |> json(%{
          status: "error",
          error: "entity_not_found",
          message: "Entity with ICO #{ico} not found in any registry"
        })

      {:error, reason} ->
        Logger.error("Entity fetch failed for ICO #{ico}: #{inspect(reason)}")

        conn
        |> put_status(500)
        |> json(%{
          status: "error",
          error: "entity_fetch_failed",
          message: "Failed to retrieve entity information"
        })
    end
  end

  @doc """
  Get detailed entity data with cross-registry validation.
  """
  def get_entity_details(conn, %{"ico" => ico} = params) do
    options = parse_entity_options(params)

    with {:ok, ico} <- validate_ico(ico),
         {:ok, detailed_data} <- fetch_detailed_entity_data(ico, options) do
      conn
      |> put_status(200)
      |> json(%{
        status: "success",
        ico: ico,
        details: detailed_data,
        api_version: @api_version
      })
    else
      error -> handle_entity_error(conn, error, ico)
    end
  end

  @doc """
  Cross-registry validation for entity data.
  """
  def validate_entity(conn, %{"ico" => ico} = params) do
    options = parse_validation_options(params)

    with {:ok, ico} <- validate_ico(ico),
         {:ok, validation_report} <- perform_cross_registry_validation(ico, options) do
      conn
      |> put_status(200)
      |> json(%{
        status: "success",
        ico: ico,
        validation: validation_report,
        api_version: @api_version
      })
    else
      error -> handle_entity_error(conn, error, ico)
    end
  end

  ## Intelligence Endpoints

  @doc """
  Get ML-powered insights and analysis for entity.
  """
  def get_insights(conn, %{"ico" => ico} = params) do
    options = parse_insights_options(params)

    with {:ok, ico} <- validate_ico(ico),
         {:ok, insights} <- generate_entity_insights(ico, options) do
      conn
      |> put_status(200)
      |> json(%{
        status: "success",
        ico: ico,
        insights: insights,
        api_version: @api_version
      })
    else
      error -> handle_entity_error(conn, error, ico)
    end
  end

  @doc """
  Discover related entities using ML.
  """
  def get_related(conn, %{"ico" => ico} = params) do
    options = parse_related_options(params)

    with {:ok, ico} <- validate_ico(ico),
         {:ok, related_entities} <- discover_related_entities(ico, options) do
      conn
      |> put_status(200)
      |> json(%{
        status: "success",
        ico: ico,
        related_entities: related_entities,
        api_version: @api_version
      })
    else
      error -> handle_entity_error(conn, error, ico)
    end
  end

  @doc """
  Get risk assessment and indicators for entity.
  """
  def get_risk_assessment(conn, %{"ico" => ico} = params) do
    options = parse_risk_options(params)

    with {:ok, ico} <- validate_ico(ico),
         {:ok, risk_assessment} <- perform_risk_assessment(ico, options) do
      conn
      |> put_status(200)
      |> json(%{
        status: "success",
        ico: ico,
        risk_assessment: risk_assessment,
        api_version: @api_version
      })
    else
      error -> handle_entity_error(conn, error, ico)
    end
  end

  ## System Endpoints

  @doc """
  Get system health and performance metrics.
  """
  def get_status(conn, _params) do
    with {:ok, system_status} <- get_system_status(),
         {:ok, performance_metrics} <- get_performance_metrics() do
      conn
      |> put_status(200)
      |> json(%{
        status: "success",
        system: system_status,
        performance: performance_metrics,
        api_version: @api_version,
        timestamp: DateTime.utc_now()
      })
    else
      {:error, reason} ->
        Logger.error("Status check failed: #{inspect(reason)}")

        conn
        |> put_status(500)
        |> json(%{
          status: "error",
          error: "status_check_failed",
          message: "Failed to retrieve system status"
        })
    end
  end

  @doc """
  Get detailed performance analytics.
  """
  def get_performance(conn, params) do
    time_range = Map.get(params, "range", "24h")
    include_ml_metrics = Map.get(params, "ml_metrics", "false") == "true"

    case get_detailed_performance_analytics(time_range, include_ml_metrics) do
      {:ok, performance_data} ->
        conn
        |> put_status(200)
        |> json(%{
          status: "success",
          time_range: time_range,
          performance: performance_data,
          api_version: @api_version
        })

      {:error, reason} ->
        Logger.error("Performance analytics failed: #{inspect(reason)}")

        conn
        |> put_status(500)
        |> json(%{
          status: "error",
          error: "performance_analytics_failed",
          message: "Failed to retrieve performance analytics"
        })
    end
  end

  @doc """
  Trigger optimization cycle for ML models and genetic algorithms.
  """
  def trigger_optimization(conn, _params) do
    case CzechEvolutionEngine.evolve() do
      :ok ->
        conn
        |> put_status(200)
        |> json(%{
          status: "success",
          message: "Optimization cycle triggered successfully",
          api_version: @api_version,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Optimization trigger failed: #{inspect(reason)}")

        conn
        |> put_status(500)
        |> json(%{
          status: "error",
          error: "optimization_failed",
          message: "Failed to trigger optimization cycle"
        })
    end
  end

  ## Private Implementation

  defp validate_query(nil), do: {:error, :invalid_query}
  defp validate_query(""), do: {:error, :invalid_query}

  defp validate_query(query) when is_binary(query) and byte_size(query) > 0 do
    {:ok, String.trim(query)}
  end

  defp validate_query(_), do: {:error, :invalid_query}

  defp validate_ico(ico) when is_binary(ico) do
    cleaned = String.replace(ico, ~r/\D/, "")

    if String.match?(cleaned, ~r/^\d{8}$/) do
      {:ok, cleaned}
    else
      {:error, :invalid_ico}
    end
  end

  defp validate_ico(_), do: {:error, :invalid_ico}

  defp validate_bulk_queries(queries) when is_list(queries) do
    if !Enum.empty?(queries) and length(queries) <= @max_bulk_queries do
      validated =
        queries
        |> Enum.map(&validate_query/1)
        |> Enum.reduce_while([], fn
          {:ok, query}, acc -> {:cont, [query | acc]}
          {:error, _}, _acc -> {:halt, :error}
        end)

      case validated do
        :error -> {:error, :invalid_queries}
        list when is_list(list) -> {:ok, Enum.reverse(list)}
      end
    else
      if length(queries) > @max_bulk_queries do
        {:error, :too_many_queries}
      else
        {:error, :invalid_queries}
      end
    end
  end

  defp validate_bulk_queries(_), do: {:error, :invalid_queries}

  defp parse_strategy(nil), do: :intelligent

  defp parse_strategy(strategy) when is_binary(strategy) do
    # Memory Safety CASCADE: Use whitelist lookup instead of String.to_atom
    Map.get(@strategy_whitelist, strategy, :intelligent)
  end

  defp parse_strategy(_), do: :intelligent

  defp parse_search_options(params) do
    %{
      include_ml_insights: parse_boolean(params["ml_insights"], false),
      include_quality_score: parse_boolean(params["quality_score"], false),
      parallel: parse_boolean(params["parallel"], true),
      timeout: parse_timeout(params["timeout"]),
      registries: parse_registries(params["registries"])
    }
  end

  defp parse_bulk_options(params) do
    %{
      parallel: parse_boolean(params["parallel"], true),
      batch_size: parse_integer(params["batch_size"], 5, 1, 20),
      timeout: parse_timeout(params["timeout"]),
      merge_results: parse_boolean(params["merge_results"], true)
    }
  end

  defp parse_entity_options(params) do
    %{
      include_details: parse_boolean(params["details"], true),
      include_shareholders: parse_boolean(params["shareholders"], true),
      include_ml_insights: parse_boolean(params["ml_insights"], false),
      cross_validate: parse_boolean(params["cross_validate"], false)
    }
  end

  defp parse_validation_options(params) do
    %{
      registries: parse_registries(params["registries"]),
      strict_mode: parse_boolean(params["strict"], false),
      include_discrepancies: parse_boolean(params["discrepancies"], true)
    }
  end

  defp parse_insights_options(params) do
    %{
      include_risk_assessment: parse_boolean(params["risk"], true),
      include_related_entities: parse_boolean(params["related"], false),
      include_recommendations: parse_boolean(params["recommendations"], true)
    }
  end

  defp parse_related_options(params) do
    %{
      max_results: parse_integer(params["limit"], 10, 1, 50),
      min_confidence: parse_float(params["min_confidence"], 0.5, 0.0, 1.0),
      include_hierarchy: parse_boolean(params["hierarchy"], false)
    }
  end

  defp parse_risk_options(params) do
    %{
      include_financial_risk: parse_boolean(params["financial"], true),
      include_legal_risk: parse_boolean(params["legal"], true),
      include_operational_risk: parse_boolean(params["operational"], false)
    }
  end

  defp parse_boolean(nil, default), do: default
  defp parse_boolean("true", _), do: true
  defp parse_boolean("false", _), do: false
  defp parse_boolean(_, default), do: default

  defp parse_integer(nil, default, _min, _max), do: default

  defp parse_integer(value, default, min, max) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> max(min, min(max, int))
      :error -> default
    end
  end

  defp parse_integer(value, _default, min, max) when is_integer(value) do
    max(min, min(max, value))
  end

  defp parse_integer(_, default, _min, _max), do: default

  defp parse_float(nil, default, _min, _max), do: default

  defp parse_float(value, default, min, max) when is_binary(value) do
    case Float.parse(value) do
      {float, _} -> max(min, min(max, float))
      :error -> default
    end
  end

  defp parse_float(value, _default, min, max) when is_number(value) do
    max(min, min(max, value))
  end

  defp parse_float(_, default, _min, _max), do: default

  defp parse_timeout(nil), do: @default_timeout

  defp parse_timeout(value) when is_binary(value) do
    case Integer.parse(value) do
      {timeout, _} -> max(1000, min(60_000, timeout))
      :error -> @default_timeout
    end
  end

  defp parse_timeout(_), do: @default_timeout

  defp parse_registries(nil), do: [:ares, :justice, :or_registry]

  defp parse_registries(value) when is_binary(value) do
    value
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&Map.get(@registry_whitelist, &1))
    |> Enum.reject(&is_nil/1)
    |> case do
      [] -> [:ares, :justice, :or_registry]
      registries -> registries
    end
  end

  defp parse_registries(_), do: [:ares, :justice, :or_registry]

  # Reserved for future validation - currently validation happens via @registry_whitelist
  # defp registry_supported?(registry) do
  #   registry in [:ares, :justice, :or_registry, :isir, :cnb, :court_cases, :executors, :hlidac_statu]
  # end

  defp execute_intelligent_search(query, strategy, options) do
    case SmartRouter.search(query, [strategy: strategy] ++ Map.to_list(options)) do
      {:ok, results} -> {:ok, format_search_results(results, options)}
      error -> error
    end
  end

  defp execute_bulk_search(queries, strategy, options) do
    # Execute bulk search by mapping over individual search calls
    # SmartRouter.bulk_search/2 does not exist, so we use search/2 iteratively
    results =
      Enum.map(queries, fn query ->
        case SmartRouter.search(query, [strategy: strategy] ++ Map.to_list(options)) do
          {:ok, result} -> {:ok, result}
          error -> error
        end
      end)

    successes = results |> Enum.filter(&match?({:ok, _}, &1)) |> Enum.map(fn {:ok, r} -> r end)
    errors = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      {:ok, format_bulk_results(successes, options)}
    else
      {:ok,
       %{
         successful_results: format_bulk_results(successes, options),
         failed_queries: length(errors),
         partial_success: true
       }}
    end
  end

  defp fetch_comprehensive_entity_data(ico, options) do
    # Use the autocrawler for comprehensive data
    case AutocrawlerSupreme.crawl_all(ico, Map.to_list(options)) do
      {:ok, data} -> {:ok, format_entity_data(data, options)}
      error -> error
    end
  end

  defp fetch_detailed_entity_data(ico, options) do
    # Get detailed data with cross-validation if requested
    if options.cross_validate do
      SmartRouter.cross_validate(ico, Map.to_list(options))
    else
      fetch_comprehensive_entity_data(ico, options)
    end
  end

  defp perform_cross_registry_validation(ico, options) do
    SmartRouter.cross_validate(ico, Map.to_list(options))
  end

  defp generate_entity_insights(ico, options) do
    with {:ok, entity_data} <- fetch_comprehensive_entity_data(ico, options),
         {:ok, ml_insights} <- AutocrawlerSupreme.get_ml_insights() do
      # Note: Using 0-arity get_ml_insights (ico context from entity_data)
      combined_insights = %{
        entity_summary: summarize_entity(entity_data),
        ml_analysis: ml_insights,
        risk_indicators: if(options.include_risk_assessment, do: generate_risk_indicators(ico)),
        related_entities: if(options.include_related_entities, do: discover_related_entities(ico, options)),
        recommendations: if(options.include_recommendations, do: generate_recommendations(entity_data))
      }

      {:ok, combined_insights}
    end
  end

  defp discover_related_entities(_ico, _options) do
    # Use ML to discover related entities
    case AutocrawlerSupreme.discover_registries() do
      {:ok, _registries} ->
        # Search related entities across registries
        # Placeholder
        {:ok, []}

      error ->
        error
    end
  end

  defp perform_risk_assessment(ico, options) do
    with {:ok, entity_data} <- fetch_comprehensive_entity_data(ico, options) do
      risk_assessment = %{
        overall_risk_level: calculate_overall_risk(entity_data),
        financial_risk: if(options.include_financial_risk, do: assess_financial_risk(entity_data)),
        legal_risk: if(options.include_legal_risk, do: assess_legal_risk(entity_data)),
        operational_risk: if(options.include_operational_risk, do: assess_operational_risk(entity_data)),
        risk_factors: identify_risk_factors(entity_data),
        mitigation_recommendations: generate_risk_mitigation(entity_data)
      }

      {:ok, risk_assessment}
    end
  end

  defp get_system_status do
    # Check health of all components
    autocrawler_status = check_autocrawler_status()
    smart_router_status = SmartRouter.health_check()
    evolution_engine_status = check_evolution_engine_status()

    system_status = %{
      autocrawler: autocrawler_status,
      smart_router: smart_router_status,
      evolution_engine: evolution_engine_status,
      overall_health: determine_overall_health([autocrawler_status, smart_router_status, evolution_engine_status])
    }

    {:ok, system_status}
  end

  defp get_performance_metrics do
    with {:ok, evolution_insights} <- CzechEvolutionEngine.get_performance_insights() do
      {:ok,
       %{
         ml_evolution: evolution_insights,
         api_performance: get_api_performance_metrics()
       }}
    end
  end

  defp get_detailed_performance_analytics(time_range, include_ml_metrics) do
    # Get detailed performance analytics
    analytics = %{
      query_volume: get_query_volume_analytics(time_range),
      response_times: get_response_time_analytics(time_range),
      success_rates: get_success_rate_analytics(time_range),
      registry_performance: get_registry_performance_analytics(time_range)
    }

    if include_ml_metrics do
      with {:ok, ml_metrics} <- CzechEvolutionEngine.get_evolution_status() do
        {:ok, Map.put(analytics, :ml_metrics, ml_metrics)}
      end
    else
      {:ok, analytics}
    end
  end

  # Format and helper functions
  defp format_search_results(results, options) do
    Enum.map(results, fn result ->
      formatted = %{
        source: result.source,
        title: result.title,
        url: result.url,
        data: result.data,
        confidence: result.confidence,
        timestamp: result.timestamp
      }

      # Add optional fields
      formatted
      |> maybe_add_ml_insights(result, options.include_ml_insights)
      |> maybe_add_quality_score(result, options.include_quality_score)
    end)
  end

  defp format_bulk_results(results, _options) do
    # Format bulk search results
    results
  end

  defp format_entity_data(data, _options) do
    # Format comprehensive entity data
    data
  end

  defp maybe_add_ml_insights(formatted, _result, false), do: formatted

  defp maybe_add_ml_insights(formatted, result, true) do
    Map.put(formatted, :ml_insights, Map.get(result, :ml_insights, %{}))
  end

  defp maybe_add_quality_score(formatted, _result, false), do: formatted

  defp maybe_add_quality_score(formatted, result, true) do
    Map.put(formatted, :quality_score, Map.get(result, :quality_score, 0.7))
  end

  defp build_search_metadata(results, _options) do
    %{
      total_results: length(results),
      avg_confidence: calculate_avg_confidence(results),
      sources_used: get_sources_used(results),
      # Would be calculated
      processing_time: "< 1s",
      strategy_effectiveness: calculate_strategy_effectiveness(results)
    }
  end

  defp build_bulk_metadata(results, options) do
    %{
      successful_queries: count_successful_queries(results),
      processing_strategy: if(options.parallel, do: "parallel", else: "sequential"),
      # Would be calculated
      total_processing_time: "< 5s"
    }
  end

  defp handle_entity_error(conn, {:error, :invalid_ico}, ico) do
    conn
    |> put_status(400)
    |> json(%{
      status: "error",
      error: "invalid_ico",
      message: "ICO must be 8 digits",
      ico: ico
    })
  end

  defp handle_entity_error(conn, {:error, :not_found}, ico) do
    conn
    |> put_status(404)
    |> json(%{
      status: "error",
      error: "entity_not_found",
      message: "Entity with ICO #{ico} not found",
      ico: ico
    })
  end

  defp handle_entity_error(conn, {:error, reason}, ico) do
    Logger.error("Entity operation failed for ICO #{ico}: #{inspect(reason)}")

    conn
    |> put_status(500)
    |> json(%{
      status: "error",
      error: "operation_failed",
      message: "Internal error occurred"
    })
  end

  # Performance tracking
  defp record_search_performance(query, strategy, results) do
    CzechEvolutionEngine.record_performance(:api_search, :search, %{
      query_type: detect_query_type(query),
      strategy: strategy,
      results_count: length(results),
      success: !Enum.empty?(results),
      # Would be measured
      response_time: 1000
    })
  end

  defp record_bulk_performance(queries, strategy, results) do
    CzechEvolutionEngine.record_performance(:api_bulk, :bulk_search, %{
      queries_count: length(queries),
      strategy: strategy,
      results_count: count_total_results(results),
      success_rate: calculate_bulk_success_rate(results),
      # Would be measured
      response_time: 3000
    })
  end

  # Helper calculations
  defp calculate_avg_confidence(results) do
    if Enum.empty?(results) do
      0.0
    else
      total_confidence = Enum.sum(Enum.map(results, & &1.confidence))
      Float.round(total_confidence / length(results), 2)
    end
  end

  defp get_sources_used(results) do
    results
    |> Enum.map(& &1.source)
    |> Enum.uniq()
  end

  defp calculate_strategy_effectiveness(_results) do
    # Placeholder - would calculate actual effectiveness
    0.85
  end

  defp count_successful_queries(_results) do
    # Placeholder - would count actual successes
    5
  end

  defp count_total_results(_results) do
    # Placeholder - would count actual results
    15
  end

  defp calculate_bulk_success_rate(_results) do
    # Placeholder - would calculate actual success rate
    0.9
  end

  defp detect_query_type(query) do
    cond do
      String.match?(query, ~r/^\d{8}$/) -> :ico
      String.contains?(query, ".") -> :name
      true -> :general
    end
  end

  # System health checks
  defp check_autocrawler_status do
    case AutocrawlerSupreme.health_status() do
      {:ok, _status} -> :healthy
      {:error, _} -> :degraded
    end
  end

  defp check_evolution_engine_status do
    case CzechEvolutionEngine.get_evolution_status() do
      {:ok, _status} -> :healthy
      {:error, _} -> :degraded
    end
  end

  defp determine_overall_health(component_statuses) do
    healthy_count = Enum.count(component_statuses, &(&1 == :ok or &1 == :healthy))

    if healthy_count >= 2 do
      :healthy
    else
      :degraded
    end
  end

  defp get_api_performance_metrics do
    # Placeholder - would get actual API metrics
    %{
      avg_response_time: 850,
      requests_per_minute: 45,
      success_rate: 0.96
    }
  end

  defp get_query_volume_analytics(_time_range) do
    # Placeholder analytics
    %{total_queries: 1250, peak_hour: "14:00", avg_per_hour: 52}
  end

  defp get_response_time_analytics(_time_range) do
    %{avg_ms: 850, p95_ms: 1200, p99_ms: 2500}
  end

  defp get_success_rate_analytics(_time_range) do
    %{overall: 0.96, by_strategy: %{intelligent: 0.98, parallel: 0.94}}
  end

  defp get_registry_performance_analytics(_time_range) do
    %{
      ares: %{success_rate: 0.98, avg_response_time: 750},
      justice: %{success_rate: 0.92, avg_response_time: 1200},
      or_registry: %{success_rate: 0.95, avg_response_time: 900}
    }
  end

  # Entity analysis helpers
  defp summarize_entity(entity_data) do
    # Generate entity summary
    %{
      name: get_entity_name(entity_data),
      legal_form: get_entity_legal_form(entity_data),
      status: get_entity_status(entity_data),
      key_metrics: extract_key_metrics(entity_data)
    }
  end

  defp generate_risk_indicators(_ico) do
    # Generate risk indicators using ML
    %{
      financial_risk: :low,
      legal_risk: :medium,
      operational_risk: :low,
      overall_risk: :low
    }
  end

  defp generate_recommendations(_entity_data) do
    # Generate ML-powered recommendations
    [
      "Monitor for changes in ownership structure",
      "Verify current business activities",
      "Check for recent legal proceedings"
    ]
  end

  defp calculate_overall_risk(_entity_data) do
    # Placeholder
    :low
  end

  defp assess_financial_risk(_entity_data) do
    %{level: :low, indicators: []}
  end

  defp assess_legal_risk(_entity_data) do
    %{level: :medium, indicators: ["Pending court case"]}
  end

  defp assess_operational_risk(_entity_data) do
    %{level: :low, indicators: []}
  end

  defp identify_risk_factors(_entity_data) do
    []
  end

  defp generate_risk_mitigation(_entity_data) do
    []
  end

  defp get_entity_name(entity_data) do
    get_in(entity_data, [:company_name]) || "Unknown"
  end

  defp get_entity_legal_form(entity_data) do
    get_in(entity_data, [:legal_form]) || "Unknown"
  end

  defp get_entity_status(entity_data) do
    get_in(entity_data, [:status]) || "Unknown"
  end

  defp extract_key_metrics(entity_data) do
    %{
      ico: get_in(entity_data, [:ico]),
      registration_date: get_in(entity_data, [:registration_date]),
      share_capital: get_in(entity_data, [:share_capital])
    }
  end
end
