defmodule PrismaticCer.Storage.SearchIntelligence do
  @moduledoc """
  Search intelligence operations using Meilisearch for CER vetting data.

  This module provides sophisticated full-text search capabilities for CER
  compliance data, leveraging Meilisearch's typo tolerance, faceted filtering,
  and instant search capabilities for comprehensive vetting intelligence.

  ## Features

  - Instant full-text search with typo tolerance
  - Faceted search and filtering
  - Search result highlighting and snippets
  - Advanced query routing and optimization
  - Real-time search analytics
  - Multi-language search support
  - Search suggestion and autocomplete

  ## Search Categories

  - **Company Search** - ICO, company name, legal form
  - **Risk Search** - Risk levels, compliance status, scores
  - **Owner Search** - Beneficial owners, directors, PEP status
  - **Legal Search** - Legal issues, court cases, proceedings
  - **Intelligence Search** - Investigation IDs, source tracking

  ## Usage

      # Basic text search
      {:ok, results} = SearchIntelligence.search_vetting_data(adapter, "high risk")

      # Advanced filtered search
      {:ok, results} = SearchIntelligence.search_vetting_data(adapter, "liquidation",
        filters: [risk_level: "critical"], facets: ["compliant", "verification_sources"])

      # Entity-specific intelligence
      {:ok, intel} = SearchIntelligence.get_entity_intelligence(adapter, "12345678")
  """

  require Logger
  alias PrismaticStorageMeilisearch

  # ============================================================================
  # Core Search Operations
  # ============================================================================

  @doc """
  Searches CER vetting data with full-text search capabilities.

  Provides intelligent search across all vetting data with typo tolerance,
  faceted filtering, and result highlighting for comprehensive intelligence discovery.

  ## Options

  - `:limit` - Maximum number of results (default: 20)
  - `:offset` - Result pagination offset (default: 0)
  - `:filters` - Filter conditions as keyword list
  - `:facets` - Facet fields to include in response
  - `:highlight` - Enable search term highlighting (default: true)
  - `:sort` - Sort order specification
  """
  @spec search_vetting_data(PrismaticStorageMeilisearch.t(), String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def search_vetting_data(meilisearch_adapter, query_text, opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    offset = Keyword.get(opts, :offset, 0)
    filters = Keyword.get(opts, :filters, [])
    facets = Keyword.get(opts, :facets, [])
    highlight = Keyword.get(opts, :highlight, true)
    sort = Keyword.get(opts, :sort, [])

    search_params = %{
      q: query_text,
      limit: limit,
      offset: offset,
      attributesToRetrieve: ["*"],
      attributesToCrop: ["company_name:20", "legal_issues.description:50"],
      cropLength: 20,
      cropMarker: "..."
    }

    # Add highlighting if enabled
    search_params = if highlight do
      Map.merge(search_params, %{
        attributesToHighlight: ["company_name", "beneficial_owners.name", "legal_issues.description"],
        highlightPreTag: "<mark>",
        highlightPostTag: "</mark>"
      })
    else
      search_params
    end

    # Add facets if specified
    search_params = case facets do
      [] -> search_params
      [_ | _] -> Map.put(search_params, :facets, facets)
    end

    # Add filters if specified
    search_params = case filters do
      [] -> search_params
      [_ | _] ->
        filter_string = build_advanced_filter(filters)
        Map.put(search_params, :filter, filter_string)
    end

    # Add sorting if specified (stored in search_params for future use)
    _search_params =
      case sort do
        [] -> search_params
        [_ | _] -> Map.put(search_params, :sort, sort)
      end

    Logger.info("Executing CER vetting search: '#{query_text}' with #{length(filters)} filters")

    # Build search options, including sort if specified
    search_opts =
      [limit: limit, offset: offset, filters: filters, facets: facets, highlight: highlight]
      |> then(fn opts ->
        case sort do
          [] -> opts
          [_ | _] -> Keyword.put(opts, :sort, sort)
        end
      end)

    case PrismaticStorageMeilisearch.search(meilisearch_adapter, query_text, search_opts) do
      {:ok, response} ->
        enhanced_results = enhance_search_results(response, query_text)
        {:ok, enhanced_results}

      {:error, reason} ->
        Logger.error("CER vetting search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Performs advanced search with intelligent query routing.

  Automatically routes queries based on content analysis:
  - ICO queries → Company-specific search
  - Risk terms → Risk-focused search
  - Names → Owner/director search
  - Legal terms → Legal issue search
  """
  @spec intelligent_search(PrismaticStorageMeilisearch.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def intelligent_search(meilisearch_adapter, query_text, opts \\ []) do
    query_type = analyze_query_type(query_text)

    Logger.info("Intelligent search detected query type: #{query_type} for '#{query_text}'")

    case query_type do
      :ico_search ->
        search_by_ico(meilisearch_adapter, query_text, opts)

      :risk_search ->
        search_by_risk_criteria(meilisearch_adapter, query_text, opts)

      :owner_search ->
        search_by_owners(meilisearch_adapter, query_text, opts)

      :legal_search ->
        search_by_legal_issues(meilisearch_adapter, query_text, opts)

      :investigation_search ->
        search_by_investigation(meilisearch_adapter, query_text, opts)

      :general_search ->
        search_vetting_data(meilisearch_adapter, query_text, opts)
    end
  end

  @doc """
  Gets comprehensive entity intelligence from search data.
  """
  @spec get_entity_intelligence(PrismaticStorageMeilisearch.t(), String.t()) :: map()
  def get_entity_intelligence(meilisearch_adapter, ico) do
    # Search for all vetting records for this ICO
    case search_vetting_data(meilisearch_adapter, ico, filters: [ico: ico], limit: 50) do
      {:ok, %{"hits" => hits}} when is_list(hits) ->
        %{
          entity_found: hits != [],
          vetting_records: hits,
          latest_vetting: get_latest_vetting(hits),
          risk_history: extract_risk_history(hits),
          compliance_timeline: extract_compliance_timeline(hits),
          search_source: :meilisearch,
          retrieved_at: DateTime.utc_now()
        }

      {:ok, hits} when is_list(hits) ->
        %{
          entity_found: hits != [],
          vetting_records: hits,
          latest_vetting: get_latest_vetting(hits),
          risk_history: extract_risk_history(hits),
          compliance_timeline: extract_compliance_timeline(hits),
          search_source: :meilisearch,
          retrieved_at: DateTime.utc_now()
        }

      {:error, reason} ->
        Logger.warning("Entity intelligence search failed for ICO #{ico}: #{inspect(reason)}")
        %{
          entity_found: false,
          error: reason,
          search_source: :meilisearch,
          retrieved_at: DateTime.utc_now()
        }
    end
  end

  @doc """
  Performs faceted search for analytics and filtering.
  """
  @spec faceted_search(PrismaticStorageMeilisearch.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def faceted_search(meilisearch_adapter, opts \\ []) do
    facets = Keyword.get(opts, :facets, [
      "risk_level",
      "compliant",
      "verification_sources",
      "epistemic_status"
    ])

    query_text = Keyword.get(opts, :query, "")
    filters = Keyword.get(opts, :filters, [])

    case PrismaticStorageMeilisearch.search(meilisearch_adapter, query_text, [
      limit: 0,  # We only want facet data
      facets: facets,
      filters: filters
    ]) do
      {:ok, response} ->
        facet_data = extract_facet_data(response)
        {:ok, facet_data}

      {:error, reason} ->
        Logger.error("Faceted search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Searches for similar entities based on risk profile.
  """
  @spec find_similar_entities(PrismaticStorageMeilisearch.t(), String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def find_similar_entities(meilisearch_adapter, ico, opts \\ []) do
    similarity_threshold = Keyword.get(opts, :similarity_threshold, 0.7)
    limit = Keyword.get(opts, :limit, 10)

    # First, get the reference entity
    case get_entity_intelligence(meilisearch_adapter, ico) do
      %{entity_found: true, latest_vetting: reference_vetting} when not is_nil(reference_vetting) ->
        similarity_filters = build_similarity_filters(reference_vetting, similarity_threshold)

        search_vetting_data(meilisearch_adapter, "", [
          filters: similarity_filters,
          limit: limit,
          sort: ["risk_score:desc", "vetted_at:desc"]
        ])

      _ ->
        {:error, :reference_entity_not_found}
    end
  end

  @doc """
  Generates search suggestions and autocomplete.
  """
  @spec get_search_suggestions(PrismaticStorageMeilisearch.t(), String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def get_search_suggestions(meilisearch_adapter, partial_query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)
    suggestion_type = Keyword.get(opts, :type, :all)

    suggestions = case suggestion_type do
      :companies ->
        get_company_suggestions(meilisearch_adapter, partial_query, limit)

      :owners ->
        get_owner_suggestions(meilisearch_adapter, partial_query, limit)

      :legal_issues ->
        get_legal_issue_suggestions(meilisearch_adapter, partial_query, limit)

      :all ->
        get_all_suggestions(meilisearch_adapter, partial_query, limit)
    end

    {:ok, suggestions}
  end

  # ============================================================================
  # Specialized Search Functions
  # ============================================================================

  defp search_by_ico(meilisearch_adapter, ico_query, opts) do
    # Extract potential ICO from query
    ico = extract_ico_from_query(ico_query)

    search_vetting_data(meilisearch_adapter, ico, Keyword.merge(opts, [
      filters: [ico: ico],
      facets: ["risk_level", "compliant", "verification_sources"]
    ]))
  end

  defp search_by_risk_criteria(meilisearch_adapter, risk_query, opts) do
    risk_filters = analyze_risk_query(risk_query)

    search_vetting_data(meilisearch_adapter, risk_query, Keyword.merge(opts, [
      filters: risk_filters,
      sort: ["risk_score:desc", "vetted_at:desc"],
      facets: ["risk_level", "compliant"]
    ]))
  end

  defp search_by_owners(meilisearch_adapter, owner_query, opts) do
    search_vetting_data(meilisearch_adapter, owner_query, Keyword.merge(opts, [
      attributesToSearchOn: ["beneficial_owners.name", "company_name"],
      facets: ["beneficial_owners.epistemic_state", "beneficial_owners.verified"]
    ]))
  end

  defp search_by_legal_issues(meilisearch_adapter, legal_query, opts) do
    search_vetting_data(meilisearch_adapter, legal_query, Keyword.merge(opts, [
      attributesToSearchOn: ["legal_issues.description", "legal_issues.type"],
      facets: ["legal_issues.type", "legal_issues.status"]
    ]))
  end

  defp search_by_investigation(meilisearch_adapter, investigation_query, opts) do
    investigation_id = extract_investigation_id(investigation_query)

    search_vetting_data(meilisearch_adapter, investigation_id, Keyword.merge(opts, [
      filters: [{"metadata.investigation_id", investigation_id}],
      sort: ["vetted_at:desc"]
    ]))
  end

  # ============================================================================
  # Query Analysis and Enhancement
  # ============================================================================

  defp analyze_query_type(query_text) do
    query_lower = String.downcase(query_text)

    cond do
      # ICO pattern (8 digits)
      Regex.match?(~r/^\d{8}$/, String.replace(query_text, ~r/\s/, "")) ->
        :ico_search

      # Risk-related terms
      String.contains?(query_lower, ["risk", "critical", "high", "medium", "low", "compliant", "violation"]) ->
        :risk_search

      # Owner/director terms
      String.contains?(query_lower, ["owner", "director", "beneficial", "pep", "person", "individual"]) ->
        :owner_search

      # Legal terms
      String.contains?(query_lower, ["legal", "court", "case", "insolvency", "execution", "liquidation", "sanctions"]) ->
        :legal_search

      # Investigation IDs
      String.contains?(query_lower, ["investigation", "inv-", "crawler", "registry"]) ->
        :investigation_search

      # Default to general search
      true ->
        :general_search
    end
  end

  defp extract_ico_from_query(query) do
    # Extract 8-digit ICO from query
    case Regex.run(~r/\b(\d{8})\b/, query) do
      [_, ico] -> ico
      _ -> query
    end
  end

  defp extract_investigation_id(query) do
    # Extract investigation ID patterns
    case Regex.run(~r/inv[a-zA-Z0-9-]+/i, query) do
      [investigation_id] -> investigation_id
      _ -> query
    end
  end

  defp analyze_risk_query(risk_query) do
    query_lower = String.downcase(risk_query)
    filters = []

    filters = if String.contains?(query_lower, ["critical", "vysoké", "kritické"]) do
      [risk_level: "critical"] ++ filters
    else
      filters
    end

    filters = if String.contains?(query_lower, ["high", "vysoké"]) do
      [risk_level: "high"] ++ filters
    else
      filters
    end

    filters = if String.contains?(query_lower, ["non-compliant", "nekompliant", "violation"]) do
      [compliant: false] ++ filters
    else
      filters
    end

    filters = if String.contains?(query_lower, ["compliant", "compliant"]) do
      [compliant: true] ++ filters
    else
      filters
    end

    filters
  end

  defp build_advanced_filter(filters) when is_list(filters) do
    filters
    |> Enum.map(fn
      {field, value} when is_binary(value) ->
        "#{field} = \"#{value}\""
      {field, value} when is_boolean(value) ->
        "#{field} = #{value}"
      {field, value} when is_number(value) ->
        "#{field} = #{value}"
      {field, {:range, min, max}} ->
        "#{field} >= #{min} AND #{field} <= #{max}"
      {field, {:in, values}} when is_list(values) ->
        value_list = values
        |> Enum.map(fn v -> "\"#{v}\"" end)
        |> Enum.join(", ")
        "#{field} IN [#{value_list}]"
      condition when is_binary(condition) ->
        condition
    end)
    |> Enum.join(" AND ")
  end

  defp enhance_search_results(%{"hits" => hits} = response, query_text) do
    enhanced_hits = Enum.map(hits, fn hit ->
      hit
      |> add_relevance_score(query_text)
      |> add_search_insights()
      |> add_epistemic_transparency()
    end)

    Map.put(response, "hits", enhanced_hits)
  end

  defp enhance_search_results(results, _query_text) when is_list(results) do
    results
  end

  defp enhance_search_results(response, _query_text) do
    response
  end

  defp add_relevance_score(hit, query_text) do
    # Calculate relevance based on query match strength
    query_terms = String.split(String.downcase(query_text), ~r/\s+/)

    relevance_factors = [
      calculate_name_relevance(hit, query_terms),
      calculate_content_relevance(hit, query_terms),
      calculate_risk_relevance(hit, query_terms)
    ]

    relevance_score = Enum.sum(relevance_factors) / length(relevance_factors)

    Map.put(hit, "_relevance_score", relevance_score)
  end

  defp add_search_insights(hit) do
    insights = %{
      risk_indicators: extract_risk_indicators(hit),
      compliance_status: extract_compliance_status(hit),
      data_freshness: calculate_data_freshness(hit),
      verification_level: determine_verification_level(hit)
    }

    Map.put(hit, "_search_insights", insights)
  end

  defp add_epistemic_transparency(hit) do
    epistemic_info = %{
      data_sources: Map.get(hit, "verification_sources", []),
      epistemic_status: Map.get(hit, "epistemic_status", "unknown"),
      data_limitations: extract_data_limitations(hit),
      confidence_level: calculate_search_confidence(hit)
    }

    Map.put(hit, "_epistemic_transparency", epistemic_info)
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  defp get_latest_vetting(vetting_records) do
    vetting_records
    |> Enum.sort_by(fn record ->
      vetted_at = Map.get(record, "vetted_at") || Map.get(record, :vetted_at)
      DateTime.from_iso8601(vetted_at || "1970-01-01T00:00:00Z")
    end, :desc)
    |> List.first()
  end

  defp extract_risk_history(vetting_records) do
    vetting_records
    |> Enum.map(fn record ->
      %{
        vetted_at: Map.get(record, "vetted_at") || Map.get(record, :vetted_at),
        risk_level: Map.get(record, "risk_level") || Map.get(record, :risk_level),
        risk_score: Map.get(record, "risk_score") || Map.get(record, :risk_score)
      }
    end)
    |> Enum.sort_by(& &1.vetted_at, :asc)
  end

  defp extract_compliance_timeline(vetting_records) do
    vetting_records
    |> Enum.map(fn record ->
      %{
        vetted_at: Map.get(record, "vetted_at") || Map.get(record, :vetted_at),
        compliant: Map.get(record, "compliant") || Map.get(record, :compliant),
        legal_issues_count: length(Map.get(record, "legal_issues", []))
      }
    end)
    |> Enum.sort_by(& &1.vetted_at, :asc)
  end

  defp extract_facet_data(%{"facetDistribution" => facets}) do
    facets
  end

  defp extract_facet_data(_response) do
    %{}
  end

  defp build_similarity_filters(reference_vetting, _similarity_threshold) do
    # Build filter list with consistent tuple syntax (cannot mix keyword and tuple forms)
    [
      {:risk_level, Map.get(reference_vetting, "risk_level")},
      {"risk_score", {:range,
        max(Map.get(reference_vetting, "risk_score", 0) - 0.2, 0),
        min(Map.get(reference_vetting, "risk_score", 1) + 0.2, 1)
      }}
    ]
  end

  defp get_company_suggestions(meilisearch_adapter, partial_query, limit) do
    case search_vetting_data(meilisearch_adapter, partial_query, [
      limit: limit,
      attributesToSearchOn: ["company_name", "ico"]
    ]) do
      {:ok, %{"hits" => hits}} ->
        Enum.map(hits, fn hit ->
          %{
            type: :company,
            text: Map.get(hit, "company_name"),
            ico: Map.get(hit, "ico"),
            risk_level: Map.get(hit, "risk_level")
          }
        end)
      _ ->
        []
    end
  end

  defp get_owner_suggestions(meilisearch_adapter, partial_query, limit) do
    case search_vetting_data(meilisearch_adapter, partial_query, [
      limit: limit,
      attributesToSearchOn: ["beneficial_owners.name"]
    ]) do
      {:ok, %{"hits" => hits}} ->
        hits
        |> Enum.flat_map(fn hit ->
          beneficial_owners = Map.get(hit, "beneficial_owners", [])
          Enum.map(beneficial_owners, fn owner ->
            %{
              type: :owner,
              text: Map.get(owner, "name"),
              role: Map.get(owner, "role"),
              company: Map.get(hit, "company_name")
            }
          end)
        end)
        |> Enum.take(limit)
      _ ->
        []
    end
  end

  defp get_legal_issue_suggestions(meilisearch_adapter, partial_query, limit) do
    case search_vetting_data(meilisearch_adapter, partial_query, [
      limit: limit,
      attributesToSearchOn: ["legal_issues.description", "legal_issues.type"]
    ]) do
      {:ok, %{"hits" => hits}} ->
        hits
        |> Enum.flat_map(fn hit ->
          legal_issues = Map.get(hit, "legal_issues", [])
          Enum.map(legal_issues, fn issue ->
            %{
              type: :legal_issue,
              text: Map.get(issue, "description"),
              issue_type: Map.get(issue, "type"),
              company: Map.get(hit, "company_name")
            }
          end)
        end)
        |> Enum.take(limit)
      _ ->
        []
    end
  end

  defp get_all_suggestions(meilisearch_adapter, partial_query, limit) do
    company_suggestions = get_company_suggestions(meilisearch_adapter, partial_query, div(limit, 3))
    owner_suggestions = get_owner_suggestions(meilisearch_adapter, partial_query, div(limit, 3))
    legal_suggestions = get_legal_issue_suggestions(meilisearch_adapter, partial_query, div(limit, 3))

    (company_suggestions ++ owner_suggestions ++ legal_suggestions)
    |> Enum.take(limit)
  end

  # Search enhancement functions

  defp calculate_name_relevance(hit, query_terms) do
    company_name = String.downcase(Map.get(hit, "company_name", ""))

    matches = Enum.count(query_terms, fn term ->
      String.contains?(company_name, term)
    end)

    case query_terms do
      [] -> 0.0
      [_ | _] -> matches / length(query_terms)
    end
  end

  defp calculate_content_relevance(hit, query_terms) do
    content_fields = [
      Map.get(hit, "legal_issues", []) |> Enum.map(&Map.get(&1, "description", "")),
      Map.get(hit, "beneficial_owners", []) |> Enum.map(&Map.get(&1, "name", ""))
    ]
    |> List.flatten()
    |> Enum.join(" ")
    |> String.downcase()

    matches = Enum.count(query_terms, fn term ->
      String.contains?(content_fields, term)
    end)

    case query_terms do
      [] -> 0.0
      [_ | _] -> matches / length(query_terms) * 0.5
    end
  end

  defp calculate_risk_relevance(hit, query_terms) do
    risk_level = String.downcase(Map.get(hit, "risk_level", ""))

    risk_match = Enum.any?(query_terms, fn term ->
      term in ["risk", "critical", "high", "medium", "low"] and String.contains?(risk_level, term)
    end)

    if risk_match, do: 0.3, else: 0.0
  end

  defp extract_risk_indicators(hit) do
    legal_issues = Map.get(hit, "legal_issues", [])
    [
      Map.get(hit, "risk_level"),
      if(Map.get(hit, "compliant") == false, do: "non_compliant", else: nil),
      if(match?([_ | _], legal_issues), do: "has_legal_issues", else: nil)
    ]
    |> Enum.filter(&(!is_nil(&1)))
  end

  defp extract_compliance_status(hit) do
    %{
      compliant: Map.get(hit, "compliant"),
      risk_level: Map.get(hit, "risk_level"),
      legal_issues_count: length(Map.get(hit, "legal_issues", []))
    }
  end

  defp calculate_data_freshness(hit) do
    case Map.get(hit, "vetted_at") do
      nil -> :unknown
      vetted_at_str ->
        case DateTime.from_iso8601(vetted_at_str) do
          {:ok, vetted_at} ->
            days_old = DateTime.diff(DateTime.utc_now(), vetted_at, :day)
            cond do
              days_old <= 7 -> :fresh
              days_old <= 30 -> :recent
              days_old <= 90 -> :moderate
              true -> :stale
            end
          _ -> :unknown
        end
    end
  end

  defp determine_verification_level(hit) do
    verification_sources = Map.get(hit, "verification_sources", [])
    epistemic_status = Map.get(hit, "epistemic_status", "unknown")

    source_count = length(verification_sources)

    cond do
      epistemic_status == "verified_high_confidence" and source_count >= 3 -> :high
      epistemic_status in ["verified_medium_confidence", "verified_multi_source"] -> :medium
      epistemic_status in ["verified_single_source", "verified_low_confidence"] -> :low
      true -> :unknown
    end
  end

  defp extract_data_limitations(hit) do
    metadata = Map.get(hit, "metadata", %{})
    Map.get(metadata, "data_limitations", [])
  end

  defp calculate_search_confidence(hit) do
    verification_level = determine_verification_level(hit)
    data_freshness = calculate_data_freshness(hit)
    source_count = length(Map.get(hit, "verification_sources", []))

    verification_score = case verification_level do
      :high -> 0.4
      :medium -> 0.3
      :low -> 0.2
      :unknown -> 0.0
    end

    freshness_score = case data_freshness do
      :fresh -> 0.3
      :recent -> 0.25
      :moderate -> 0.15
      :stale -> 0.05
      :unknown -> 0.0
    end

    source_score = min(source_count / 5, 0.3)

    verification_score + freshness_score + source_score
  end
end
