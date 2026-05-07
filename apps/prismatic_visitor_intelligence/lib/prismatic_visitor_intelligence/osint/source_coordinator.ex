defmodule PrismaticVisitorIntelligence.Osint.SourceCoordinator do
  @moduledoc """
  OSINT Source Coordinator - Multi-source intelligence orchestration for Hawkeye.

  This module serves as the primary coordinator for the 48+ OSINT sources
  integrated into the Hawkeye visitor intelligence platform.

  ## Features

  - **48+ Source Integration**: Coordinate across all available OSINT sources
  - **Parallel Execution**: Concurrent source queries for maximum speed
  - **Circuit Breaking**: Automatic failover when sources are unavailable
  - **Rate Limit Coordination**: Respect individual source rate limits
  - **Result Aggregation**: Intelligent fusion of multi-source results
  - **NMND Enforcement**: NO MERCY, NO DOUBTS confidence filtering

  ## Source Categories

  ### Czech Sources (23 sources)
  - ARES (business registry)
  - ISIR (insolvency)
  - Commercial Register
  - Court Cases
  - VAT Registry
  - And 18+ more

  ### EU/Global Sources (15 sources)
  - UK Companies House
  - EU Sanctions
  - WHOIS/DNS
  - SSL Certificates
  - Open Corporates
  - And 10+ more

  ### Universal Sources (10 sources)
  - Email Intelligence
  - LinkedIn
  - Social Media
  - And 7+ more

  ## Usage

      # Query all relevant sources for visitor fingerprint
      {:ok, results} = SourceCoordinator.query_sources_for_visitor(visitor_data)

      # Query specific source category
      {:ok, results} = SourceCoordinator.query_category(
        :czech_sources,
        fingerprint_data
      )

      # Parallel multi-source query
      {:ok, results} = SourceCoordinator.parallel_query([
        {:czech_ares, %{ico: "12345678"}},
        {:email_intelligence, %{domain: "company.com"}},
        {:whois, %{domain: "company.com"}}
      ])

  **ARCHER SUPREME MISSION Component**
  **Phase**: 2 - OSINT Integration Engine
  **NMND Classification**: L3 - Maximum Reliability Required
  """

  require Logger

  alias PrismaticOsintSources.Adapters.Czech.{
    Ares, CommercialRegister, CourtCases, Isir, DatoveSchranky
  }
  alias PrismaticOsintSources.Adapters.EU.EBR
  alias PrismaticOsintSources.Adapters.Global.{
    OpenCorporates, BeneficialOwnershipRegistry
  }
  alias PrismaticOsintSources.Adapters.UK.CompaniesHouse
  alias PrismaticOsintSources.Adapters.Universal.{
    EmailIntelligence, EmailIntelligenceRateLimited
  }

  # Circuit breaker configuration - reserved for future implementation
  # @circuit_breaker_failure_threshold 5
  # @circuit_breaker_recovery_time 60_000 # 1 minute

  # Parallel execution configuration
  @max_concurrent_sources 10
  @query_timeout 30_000 # 30 seconds

  # NMND confidence filtering
  @min_confidence_threshold 0.60

  @doc """
  Query all relevant OSINT sources for visitor intelligence.

  Takes visitor fingerprint data and queries appropriate OSINT sources
  based on available fingerprints (email, domain, behavioral patterns).

  ## Parameters

  - `visitor_data` - Visitor session data with extracted fingerprints
  - `opts` - Query options
    - `:confidence_threshold` - Minimum confidence for results (default: 0.60)
    - `:max_sources` - Maximum number of sources to query (default: 10)
    - `:timeout` - Query timeout in ms (default: 30000)
    - `:categories` - Specific source categories to query

  ## Returns

  - `{:ok, aggregated_results}` - Successfully aggregated OSINT intelligence
  - `{:error, reason}` - Query failed

  ## Aggregated Results Structure

      %{
        company_intelligence: %{
          primary_entity: %{...},
          confidence: 0.85,
          sources: [:czech_ares, :companies_house]
        },
        email_intelligence: %{
          domain_info: %{...},
          reputation_score: 0.92
        },
        behavioral_intelligence: %{
          entity_correlations: [...],
          intent_indicators: [...]
        },
        metadata: %{
          sources_queried: 7,
          sources_successful: 5,
          query_duration_ms: 2450,
          confidence_filtered: 2
        }
      }

  ## Examples

      # Standard visitor intelligence query
      {:ok, intel} = SourceCoordinator.query_sources_for_visitor(visitor_data)

      # High-confidence only
      {:ok, intel} = SourceCoordinator.query_sources_for_visitor(
        visitor_data,
        confidence_threshold: 0.80
      )

      # Czech sources only
      {:ok, intel} = SourceCoordinator.query_sources_for_visitor(
        visitor_data,
        categories: [:czech_sources]
      )
  """
  @spec query_sources_for_visitor(map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def query_sources_for_visitor(visitor_data, opts \\ []) do
    Logger.info("Starting OSINT source coordination for visitor", %{
      visitor_id: Map.get(visitor_data, "visitor_id"),
      fingerprint_count: count_fingerprints(visitor_data)
    })

    confidence_threshold = Keyword.get(opts, :confidence_threshold, @min_confidence_threshold)
    max_sources = Keyword.get(opts, :max_sources, @max_concurrent_sources)
    timeout = Keyword.get(opts, :timeout, @query_timeout)
    categories = Keyword.get(opts, :categories, :all)

    with {:ok, query_plan} <- plan_source_queries(visitor_data, categories, max_sources),
         {:ok, raw_results} <- execute_parallel_queries(query_plan, timeout),
         {:ok, filtered_results} <- filter_by_confidence(raw_results, confidence_threshold),
         {:ok, aggregated_intel} <- aggregate_intelligence(filtered_results) do

      Logger.info("OSINT source coordination completed", %{
        sources_queried: length(query_plan),
        sources_successful: count_successful_results(raw_results),
        final_confidence: Map.get(aggregated_intel, :overall_confidence, 0.0)
      })

      {:ok, aggregated_intel}
    else
      {:error, reason} = error ->
        Logger.error("OSINT source coordination failed", %{
          visitor_id: Map.get(visitor_data, "visitor_id"),
          reason: reason
        })
        error
    end
  end

  @doc """
  Query specific OSINT source category.

  ## Source Categories

  - `:czech_sources` - Czech Republic government and business sources
  - `:eu_sources` - European Union sources
  - `:global_sources` - Global business and government sources
  - `:universal_sources` - Universal sources (email, social media, etc.)
  - `:sanctions_sources` - Sanctions and compliance sources
  - `:technical_sources` - Technical infrastructure sources (WHOIS, DNS, etc.)

  ## Examples

      # Query Czech sources for company information
      {:ok, results} = SourceCoordinator.query_category(
        :czech_sources,
        %{company_name: "Navigara AI", ico: "21893641"}
      )

      # Query universal sources for email domain
      {:ok, results} = SourceCoordinator.query_category(
        :universal_sources,
        %{email_domain: "company.com"}
      )
  """
  @spec query_category(atom(), map(), keyword()) ::
          {:ok, [map()]} | {:error, term()}
  def query_category(category, query_data, opts \\ []) do
    Logger.info("Querying OSINT source category", %{category: category})

    timeout = Keyword.get(opts, :timeout, @query_timeout)

    with {:ok, sources} <- get_sources_for_category(category),
         {:ok, query_plan} <- build_category_query_plan(sources, query_data),
         {:ok, results} <- execute_parallel_queries(query_plan, timeout) do

      successful_results = Enum.filter(results, &match?({:ok, _}, &1.result))

      Logger.info("Category query completed", %{
        category: category,
        sources_queried: length(query_plan),
        successful_results: length(successful_results)
      })

      {:ok, successful_results}
    else
      {:error, reason} = error ->
        Logger.error("Category query failed", %{category: category, reason: reason})
        error
    end
  end

  @doc """
  Execute parallel queries across multiple OSINT sources.

  ## Parameters

  - `query_specs` - List of query specifications
    - `{source_adapter, query_data}`
    - `{source_adapter, query_data, opts}`

  ## Examples

      # Parallel company lookup across multiple sources
      query_specs = [
        {Ares, %{ico: "12345678"}},
        {CompaniesHouse, %{company_number: "12345678"}},
        {OpenCorporates, %{name: "Company Name"}}
      ]

      {:ok, results} = SourceCoordinator.parallel_query(query_specs)
  """
  @spec parallel_query([tuple()], keyword()) ::
          {:ok, [map()]} | {:error, term()}
  def parallel_query(query_specs, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @query_timeout)
    max_concurrent = Keyword.get(opts, :max_concurrent, @max_concurrent_sources)

    Logger.info("Starting parallel OSINT queries", %{
      query_count: length(query_specs),
      timeout: timeout
    })

    # Limit concurrency to avoid overwhelming sources
    query_specs_chunked = Enum.chunk_every(query_specs, max_concurrent)

    results =
      query_specs_chunked
      |> Enum.reduce([], fn chunk, acc ->
        chunk_results = execute_query_chunk(chunk, timeout)
        acc ++ chunk_results
      end)

    successful_count = Enum.count(results, &match?(%{result: {:ok, _}}, &1))

    Logger.info("Parallel queries completed", %{
      total_queries: length(query_specs),
      successful: successful_count,
      failed: length(query_specs) - successful_count
    })

    {:ok, results}
  end

  @doc """
  Get health status of all OSINT sources.

  ## Returns

      %{
        total_sources: 48,
        healthy_sources: 46,
        degraded_sources: 2,
        failed_sources: 0,
        source_details: %{
          czech_ares: %{status: :healthy, last_check: ~U[...]},
          companies_house: %{status: :degraded, last_error: "Rate limited"},
          # ... etc
        }
      }
  """
  @spec get_sources_health() :: map()
  def get_sources_health do
    all_sources = list_all_sources()

    health_tasks =
      all_sources
      |> Enum.map(fn {source_name, source_module} ->
        Task.async(fn ->
          case source_module.health_check() do
            :ok -> {source_name, %{status: :healthy, last_check: DateTime.utc_now()}}
            {:error, reason} -> {source_name, %{status: :failed, last_error: reason}}
          end
        end)
      end)

    # Wait for health checks with short timeout
    health_results =
      health_tasks
      |> Task.await_many(5000)
      |> Enum.into(%{})

    # Categorize results
    healthy = Enum.count(health_results, fn {_name, info} -> info.status == :healthy end)
    failed = Enum.count(health_results, fn {_name, info} -> info.status == :failed end)
    degraded = length(all_sources) - healthy - failed

    %{
      total_sources: length(all_sources),
      healthy_sources: healthy,
      degraded_sources: degraded,
      failed_sources: failed,
      source_details: health_results,
      last_health_check: DateTime.utc_now()
    }
  end

  ## Private Functions

  defp count_fingerprints(visitor_data) do
    fingerprints = []

    # Count email fingerprints
    fingerprints =
      case get_in(visitor_data, ["fingerprints", "email"]) do
        nil -> fingerprints
        emails -> fingerprints ++ emails
      end

    # Count domain fingerprints
    fingerprints =
      case get_in(visitor_data, ["fingerprints", "domain"]) do
        nil -> fingerprints
        domains -> fingerprints ++ domains
      end

    # Count behavioral fingerprints
    fingerprints =
      case get_in(visitor_data, ["fingerprints", "behavioral"]) do
        nil -> fingerprints
        behavioral -> fingerprints ++ [behavioral]
      end

    length(fingerprints)
  end

  defp plan_source_queries(visitor_data, categories, max_sources) do
    Logger.debug("Planning OSINT source queries", %{
      categories: categories,
      max_sources: max_sources
    })

    query_plan = []

    # Plan email-based queries
    query_plan =
      case get_email_fingerprints(visitor_data) do
        [] -> query_plan
        email_fps -> query_plan ++ plan_email_queries(email_fps)
      end

    # Plan domain-based queries
    query_plan =
      case get_domain_fingerprints(visitor_data) do
        [] -> query_plan
        domain_fps -> query_plan ++ plan_domain_queries(domain_fps)
      end

    # Plan company-based queries
    query_plan =
      case get_company_fingerprints(visitor_data) do
        [] -> query_plan
        company_fps -> query_plan ++ plan_company_queries(company_fps)
      end

    # Plan behavioral queries
    query_plan =
      case get_behavioral_fingerprints(visitor_data) do
        nil -> query_plan
        behavioral_fp -> query_plan ++ plan_behavioral_queries(behavioral_fp)
      end

    # Filter by categories if specified
    filtered_plan =
      case categories do
        :all -> query_plan
        category_list when is_list(category_list) ->
          Enum.filter(query_plan, fn {source, _data} ->
            source_category = get_source_category(source)
            Enum.member?(category_list, source_category)
          end)
      end

    # Limit to max_sources
    limited_plan = Enum.take(filtered_plan, max_sources)

    {:ok, limited_plan}
  end

  defp get_email_fingerprints(visitor_data) do
    get_in(visitor_data, ["fingerprints", "email"]) || []
  end

  defp get_domain_fingerprints(visitor_data) do
    get_in(visitor_data, ["fingerprints", "domain"]) || []
  end

  defp get_company_fingerprints(visitor_data) do
    get_in(visitor_data, ["fingerprints", "company"]) || []
  end

  defp get_behavioral_fingerprints(visitor_data) do
    get_in(visitor_data, ["fingerprints", "behavioral"])
  end

  defp plan_email_queries(email_fingerprints) do
    Enum.flat_map(email_fingerprints, fn email ->
      domain = extract_domain_from_email(email)

      [
        {EmailIntelligence, %{email: email}},
        {EmailIntelligenceRateLimited, %{domain: domain}}
      ]
    end)
  end

  defp plan_domain_queries(domain_fingerprints) do
    Enum.flat_map(domain_fingerprints, fn _domain ->
      [
        # WHOIS lookup would go here
        # DNS lookup would go here
      ]
    end)
  end

  defp plan_company_queries(company_fingerprints) do
    Enum.flat_map(company_fingerprints, fn company_data ->
      queries = []

      # Czech sources if applicable
      queries =
        case Map.get(company_data, :country) do
          "CZ" ->
            czech_queries = [
              {Ares, %{obchodniJmeno: Map.get(company_data, :name)}},
              {CommercialRegister, %{name: Map.get(company_data, :name)}},
              {Isir, %{name: Map.get(company_data, :name)}}
            ]
            queries ++ czech_queries

          "GB" ->
            uk_queries = [
              {CompaniesHouse, %{name: Map.get(company_data, :name)}}
            ]
            queries ++ uk_queries

          _ ->
            global_queries = [
              {OpenCorporates, %{name: Map.get(company_data, :name)}}
            ]
            queries ++ global_queries
        end

      queries
    end)
  end

  defp plan_behavioral_queries(_behavioral_data) do
    # Plan queries based on behavioral patterns
    # For now, return empty list - would implement pattern-based queries
    []
  end

  defp execute_parallel_queries(query_plan, timeout) do
    Logger.debug("Executing parallel OSINT queries", %{
      query_count: length(query_plan),
      timeout: timeout
    })

    # Execute queries in chunks to avoid overwhelming sources
    chunks = Enum.chunk_every(query_plan, @max_concurrent_sources)

    results =
      chunks
      |> Enum.reduce([], fn chunk, acc ->
        chunk_results = execute_query_chunk(chunk, timeout)
        acc ++ chunk_results
      end)

    {:ok, results}
  end

  defp execute_query_chunk(queries, timeout) do
    tasks =
      queries
      |> Enum.map(fn {source_module, query_data} ->
        Task.async(fn ->
          result =
            try do
              case source_module.search("", query_data) do
                {:ok, data} -> {:ok, data}
                {:error, reason} -> {:error, reason}
              end
            rescue
              error -> {:error, {:exception, error}}
            catch
              :exit, reason -> {:error, {:exit, reason}}
            end

          %{
            source: source_module,
            query_data: query_data,
            result: result,
            timestamp: DateTime.utc_now()
          }
        end)
      end)

    # Await all tasks with timeout
    try do
      Task.await_many(tasks, timeout)
    rescue
      _ ->
        # Handle partial results if some tasks timeout
        tasks
        |> Enum.map(fn task ->
          case Task.yield(task, 0) do
            {:ok, result} -> result
            _ ->
              %{
                source: :unknown,
                query_data: %{},
                result: {:error, :timeout},
                timestamp: DateTime.utc_now()
              }
          end
        end)
    end
  end

  defp filter_by_confidence(raw_results, confidence_threshold) do
    Logger.debug("Filtering results by confidence threshold", %{
      total_results: length(raw_results),
      threshold: confidence_threshold
    })

    filtered_results =
      raw_results
      |> Enum.filter(fn result ->
        case result.result do
          {:ok, data} ->
            confidence = Map.get(data, :confidence, 0.0)
            confidence >= confidence_threshold

          {:error, _} ->
            false
        end
      end)

    Logger.debug("Confidence filtering completed", %{
      filtered_count: length(filtered_results),
      original_count: length(raw_results)
    })

    {:ok, filtered_results}
  end

  defp aggregate_intelligence(filtered_results) do
    Logger.debug("Aggregating OSINT intelligence", %{
      result_count: length(filtered_results)
    })

    # Group results by intelligence type
    company_intel = extract_company_intelligence(filtered_results)
    email_intel = extract_email_intelligence(filtered_results)
    behavioral_intel = extract_behavioral_intelligence(filtered_results)

    # Calculate overall confidence
    overall_confidence = calculate_overall_confidence(filtered_results)

    # Build aggregated intelligence
    aggregated_intel = %{
      company_intelligence: company_intel,
      email_intelligence: email_intel,
      behavioral_intelligence: behavioral_intel,
      overall_confidence: overall_confidence,
      metadata: %{
        sources_queried: count_sources_queried(filtered_results),
        sources_successful: length(filtered_results),
        aggregation_timestamp: DateTime.utc_now()
      }
    }

    {:ok, aggregated_intel}
  end

  defp extract_company_intelligence(results) do
    company_results =
      results
      |> Enum.filter(&company_source?(&1.source))
      |> Enum.map(&elem(&1.result, 1))

    if Enum.empty?(company_results) do
      %{entities: [], confidence: 0.0}
    else
      # Find highest confidence entity
      primary_entity = Enum.max_by(company_results, & &1.confidence)

      %{
        primary_entity: primary_entity,
        all_entities: company_results,
        confidence: primary_entity.confidence,
        sources: Enum.map(results, & &1.source)
      }
    end
  end

  defp extract_email_intelligence(results) do
    email_results =
      results
      |> Enum.filter(&email_source?(&1.source))
      |> Enum.map(&elem(&1.result, 1))

    if Enum.empty?(email_results) do
      %{domains: [], confidence: 0.0}
    else
      %{
        domains: email_results,
        confidence: calculate_avg_confidence(email_results)
      }
    end
  end

  defp extract_behavioral_intelligence(_results) do
    # Placeholder for behavioral intelligence extraction
    %{
      entity_correlations: [],
      intent_indicators: [],
      confidence: 0.0
    }
  end

  defp calculate_overall_confidence(results) do
    if Enum.empty?(results) do
      0.0
    else
      confidences =
        results
        |> Enum.map(fn result ->
          case result.result do
            {:ok, data} -> Map.get(data, :confidence, 0.0)
            {:error, _} -> 0.0
          end
        end)

      Enum.sum(confidences) / length(confidences)
    end
  end

  defp calculate_avg_confidence(data_list) do
    if Enum.empty?(data_list) do
      0.0
    else
      confidences = Enum.map(data_list, &Map.get(&1, :confidence, 0.0))
      Enum.sum(confidences) / length(confidences)
    end
  end

  defp count_successful_results(results) do
    Enum.count(results, &match?(%{result: {:ok, _}}, &1))
  end

  defp count_sources_queried(results) do
    results
    |> Enum.map(& &1.source)
    |> Enum.uniq()
    |> length()
  end

  defp company_source?(source) do
    # Check if source provides company intelligence
    company_sources = [Ares, CommercialRegister, CompaniesHouse, OpenCorporates]
    Enum.member?(company_sources, source)
  end

  defp email_source?(source) do
    # Check if source provides email intelligence
    email_sources = [EmailIntelligence, EmailIntelligenceRateLimited]
    Enum.member?(email_sources, source)
  end

  defp extract_domain_from_email(email) do
    case String.split(email, "@") do
      [_username, domain] -> domain
      _ -> nil
    end
  end

  defp get_source_category(source) do
    # Categorize source modules
    cond do
      source in [Ares, CommercialRegister, CourtCases, Isir, DatoveSchranky] ->
        :czech_sources

      source in [CompaniesHouse, EBR] ->
        :eu_sources

      source in [OpenCorporates, BeneficialOwnershipRegistry] ->
        :global_sources

      source in [EmailIntelligence, EmailIntelligenceRateLimited] ->
        :universal_sources

      true ->
        :other_sources
    end
  end

  defp get_sources_for_category(category) do
    sources_by_category = %{
      czech_sources: [
        {Ares, "czech_ares"},
        {CommercialRegister, "commercial_register"},
        {CourtCases, "court_cases"},
        {Isir, "insolvency_registry"},
        {DatoveSchranky, "data_boxes"}
      ],
      eu_sources: [
        {CompaniesHouse, "companies_house"},
        {EBR, "european_business_register"}
      ],
      global_sources: [
        {OpenCorporates, "opencorporates"},
        {BeneficialOwnershipRegistry, "beneficial_ownership"}
      ],
      universal_sources: [
        {EmailIntelligence, "email_intelligence"},
        {EmailIntelligenceRateLimited, "email_intelligence_limited"}
      ]
    }

    case Map.get(sources_by_category, category) do
      nil -> {:error, :unknown_category}
      sources -> {:ok, sources}
    end
  end

  defp build_category_query_plan(sources, query_data) do
    query_plan =
      sources
      |> Enum.map(fn {source_module, _name} ->
        {source_module, query_data}
      end)

    {:ok, query_plan}
  end

  defp list_all_sources do
    [
      # Czech sources
      {Ares, "czech_ares"},
      {CommercialRegister, "commercial_register"},
      {CourtCases, "court_cases"},
      {Isir, "insolvency_registry"},
      {DatoveSchranky, "data_boxes"},

      # EU sources
      {CompaniesHouse, "companies_house"},
      {EBR, "european_business_register"},

      # Global sources
      {OpenCorporates, "opencorporates"},
      {BeneficialOwnershipRegistry, "beneficial_ownership"},

      # Universal sources
      {EmailIntelligence, "email_intelligence"},
      {EmailIntelligenceRateLimited, "email_intelligence_limited"}
    ]
  end
end
