defmodule PrismaticCer.BeneficialOwnership do
  @moduledoc """
  Multi-source beneficial ownership coordination and data merging engine.

  Orchestrates queries to 6 Czech government sources: ARES, Commercial Register, Justice.cz,
  European Business Register, Czech Tax Authority, and enhanced ISIR with deep document
  parsing to provide comprehensive beneficial ownership data with confidence scoring and
  verification.

  ## Features

  - **6-Source Integration** - Parallel queries to Czech ownership data sources
  - **Per-Source Timeouts** - Optimized timeouts for each source (30s for OR/Justice.cz, 45s for EBR)
  - **ISIR Deep Parsing** - Extract ownership from insolvency documents (+0.3% coverage)
  - **Tax Authority Integration** - VAT registry and AML compliance data (BRAVO SQUAD)
  - **Cross-Border Verification** - EBR integration for EU-wide ownership chains
  - **Commercial Register Priority** - PRIMARY legal source for beneficial ownership declarations
  - **Data Merging Logic** - Priority: Tax Authority > Justice.cz/EBR > ISIR > Commercial Register > ARES
  - **Conflict Resolution** - Handle name variations and ownership percentage conflicts
  - **Verification Status** - Verified if ≥2 sources agree OR government source confirms
  - **Confidence Scoring** - Based on source agreement and data completeness
  - **Caching** - 24-hour TTL for merged results, 48-hour for document parsing

  ## Timeout Configuration

  Each source has optimized timeout based on typical response times:

  - **Justice.cz**: 30 seconds (session handling, complex queries)
  - **Commercial Register**: 30 seconds (HTML parsing, large datasets)
  - **EBR** (cross-border): 45 seconds (EU-wide queries)
  - **Tax Authority**: 15 seconds (good infrastructure)
  - **ARES**: 10 seconds (usually fast)
  - **ISIR Deep**: 20 seconds (document parsing)

  ## Usage

      # Basic verification
      {:ok, result} = BeneficialOwnership.verify("12345678")

      # With options
      {:ok, result} = BeneficialOwnership.verify("12345678",
        timeout: 15_000,
        cache: false,
        sources: [:justice, :commercial_register, :ebr]
      )

      # Cross-border verification only
      {:ok, result} = BeneficialOwnership.verify("12345678",
        sources: [:ebr],  # Use EBR for foreign ownership
        timeout: 20_000   # Allow more time for cross-border queries
      )

  ## Result Structure

      %{
        beneficial_owners: [
          %{
            name: "Jan Novák",
            ownership_percentage: 75.0,
            role: "jednatel",
            ownership_type: :direct,  # or :indirect for multi-tier
            country: "CZ",            # Owner's country (from EBR)
            via_company: nil,         # Parent company for indirect ownership
            verified: true,
            sources: [:justice, :commercial_register, :ebr],
            confidence: :high
          }
        ],
        share_capital: #Decimal<10000000>,
        verified: true,
        verification_sources: [:justice, :commercial_register, :ares],
        confidence: :high,
        fetched_at: ~U[2025-12-05 10:00:00Z],
        cache_ttl: 86400,
        metadata: %{
          query_duration_ms: 3250,
          source_results: %{...}
        }
      }
  """

  require Logger
  alias PrismaticCer.{Cache, NomineeRisk, TaxAuthority}

  alias PrismaticOsintSources.Adapters.Czech.{
    Ares,
    CommercialRegister,
    Isir,
    Justice,
    RejstrikFirem
  }

  alias PrismaticOsintSources.Adapters.EU.EBR

  @cache_table :cer_ownership
  # 24 hours
  @cache_ttl 86_400
  # 10 seconds default
  @default_timeout 10_000

  # Per-source timeouts - Critical government sources get more time
  @source_timeouts %{
    # 30s - Justice.cz can be slow (session handling, complex queries)
    justice: 30_000,
    # 30s - OR.justice.cz can be slow (HTML parsing, large datasets)
    commercial_register: 30_000,
    # 45s - Cross-border EU queries are slowest
    ebr: 45_000,
    # 15s - Tax authority has good infrastructure
    tax_authority: 15_000,
    # 10s - ARES is usually fast
    ares: 10_000,
    # 20s - Deep document parsing takes time
    isir_deep: 20_000,
    # 15s - Commercial aggregator, usually responsive
    rejstrik_firem: 15_000
  }

  @type beneficial_owner :: %{
          name: String.t(),
          ownership_percentage: float() | nil,
          role: String.t() | nil,
          verified: boolean(),
          sources: [atom()],
          confidence: :high | :medium | :low
        }

  @type ownership_result :: %{
          beneficial_owners: [beneficial_owner()],
          share_capital: Decimal.t() | nil,
          verified: boolean(),
          verification_sources: [atom()],
          confidence: :high | :medium | :low,
          fetched_at: DateTime.t(),
          cache_ttl: integer(),
          metadata: map(),
          nominee_risk_assessment: map() | nil
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Verifies beneficial ownership for a company using multiple sources.

  ## Options

  - `:timeout` - Timeout per source in milliseconds (default: 10000)
  - `:cache` - Whether to use cache (default: true)
  - `:sources` - List of sources to query (default: all available)
  - `:assess_nominee_risk` - Whether to assess nominee risk (default: false, enabled only for comprehensive vetting)

  ## Returns

  - `{:ok, ownership_result()}` - Verified ownership data with optional nominee risk assessment
  - `{:error, term()}` - Error if all sources fail
  """
  @spec verify(String.t(), keyword()) :: {:ok, ownership_result()} | {:error, term()}
  def verify(ico, opts \\ []) when is_binary(ico) do
    start_time = System.monotonic_time(:millisecond)
    use_cache = Keyword.get(opts, :cache, true)
    assess_nominee = Keyword.get(opts, :assess_nominee_risk, false)
    cache_key = "beneficial_ownership:#{ico}"

    # Check cache first
    if use_cache do
      case Cache.get(@cache_table, cache_key) do
        {:ok, cached} ->
          Logger.info("BeneficialOwnership cache hit for #{ico}")
          # Even with cache hit, may need to add nominee assessment if not present
          maybe_add_nominee_assessment(cached, ico, assess_nominee)

        :miss ->
          Logger.info("BeneficialOwnership cache miss for #{ico}, fetching from sources")
          fetch_and_merge(ico, cache_key, start_time, opts)
      end
    else
      fetch_and_merge(ico, cache_key, start_time, opts)
    end
  end

  @doc """
  Clears cached ownership data for a company.
  """
  @spec clear_cache(String.t()) :: :ok
  def clear_cache(ico) when is_binary(ico) do
    cache_key = "beneficial_ownership:#{ico}"
    Cache.delete(@cache_table, cache_key)
  end

  @doc """
  Verifies cross-border ownership chain for a Czech company.

  Specifically designed for Czech companies with foreign ownership structures.
  Uses EBR to traverse ownership chains across EU member states.

  ## Options

  - `:max_depth` - Maximum ownership chain depth (default: 3)
  - `:threshold` - Minimum ownership percentage to follow (default: 5.0)
  - `:include_indirect` - Include indirect ownership (default: true)
  - `:cache` - Use cache (default: true)

  ## Returns

  Returns detailed ownership chain with country information:

      %{
        company: %{ico: "12345678", name: "Czech Company s.r.o.", country: "CZ"},
        ownership_chain: [
          %{
            level: 1,
            owners: [%{name: "German Parent GmbH", country: "DE", percentage: 100.0}]
          },
          %{
            level: 2,
            owners: [%{name: "Dutch Holding B.V.", country: "NL", percentage: 100.0}]
          }
        ],
        ultimate_owners: [%{name: "John Smith", country: "NL", percentage: 100.0}],
        cross_border: true,
        countries_involved: ["CZ", "DE", "NL"],
        verified: true
      }
  """
  @spec verify_cross_border_ownership(String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def verify_cross_border_ownership(ico, opts \\ []) when is_binary(ico) do
    max_depth = Keyword.get(opts, :max_depth, 3)
    threshold = Keyword.get(opts, :threshold, 5.0)
    include_indirect = Keyword.get(opts, :include_indirect, true)
    use_cache = Keyword.get(opts, :cache, true)

    cache_key = "cross_border:#{ico}"

    # Check cache
    if use_cache do
      case Cache.get(@cache_table, cache_key) do
        {:ok, cached} ->
          Logger.info("Cross-border cache hit for #{ico}")
          {:ok, cached}

        :miss ->
          fetch_cross_border_chain(ico, cache_key, max_depth, threshold, include_indirect)
      end
    else
      fetch_cross_border_chain(ico, cache_key, max_depth, threshold, include_indirect)
    end
  end

  defp fetch_cross_border_chain(ico, cache_key, max_depth, threshold, include_indirect) do
    Logger.info("Fetching cross-border ownership chain for #{ico}")

    # Start with EBR query for the Czech company
    case EBR.get_ownership_structure(ico, "CZ", depth: max_depth, threshold: threshold) do
      {:ok, ownership_info} ->
        # Get cross-border links
        case EBR.get_cross_border_links(ico, "CZ") do
          {:ok, links} ->
            result = build_cross_border_result(ico, ownership_info, links, include_indirect)

            # Cache the result
            Cache.put(@cache_table, cache_key, result, ttl: @cache_ttl)
            {:ok, result}

          {:error, reason} ->
            Logger.warning("Failed to get cross-border links: #{inspect(reason)}")
            # Still return ownership info without links
            result = build_cross_border_result(ico, ownership_info, nil, include_indirect)
            {:ok, result}
        end

      {:error, reason} ->
        Logger.error("Failed to get EBR ownership structure: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp build_cross_border_result(ico, ownership_info, links, include_indirect) do
    owners = Map.get(ownership_info, :owners) || Map.get(ownership_info, "owners") || []

    # Group owners by level (direct vs indirect)
    {direct_owners, indirect_owners} =
      Enum.split_with(owners, fn owner ->
        Map.get(owner, :ownership_type) == :direct or Map.get(owner, "ownership_type") == "direct"
      end)

    # Extract countries involved
    countries = extract_countries(owners)

    # Determine ultimate beneficial owners
    ultimate_owners = find_ultimate_owners(owners)

    result = %{
      company: %{
        ico: ico,
        name: Map.get(ownership_info, :company_name) || Map.get(ownership_info, "company_name"),
        country: "CZ"
      },
      ownership_chain: build_ownership_chain(direct_owners, indirect_owners, include_indirect),
      ultimate_owners: ultimate_owners,
      cross_border: Enum.count(countries) > 1,
      countries_involved: Enum.sort(Enum.uniq(countries)),
      share_capital:
        Map.get(ownership_info, :share_capital) || Map.get(ownership_info, "share_capital"),
      verified: true,
      fetched_at: DateTime.utc_now()
    }

    # Add cross-border links if available
    if links do
      Map.merge(result, %{
        parent_companies:
          Map.get(links, :parent_companies) || Map.get(links, "parent_companies") || [],
        subsidiaries: Map.get(links, :subsidiaries) || Map.get(links, "subsidiaries") || [],
        sister_companies:
          Map.get(links, :sister_companies) || Map.get(links, "sister_companies") || []
      })
    else
      result
    end
  end

  defp build_ownership_chain(direct_owners, indirect_owners, include_indirect) do
    chain = []

    # Level 1: Direct owners
    chain =
      if direct_owners != [] do
        [%{level: 1, owners: format_owners_for_chain(direct_owners)} | chain]
      else
        chain
      end

    # Additional levels: Indirect owners (grouped by via_company)
    if include_indirect and indirect_owners != [] do
      grouped = Enum.group_by(indirect_owners, &Map.get(&1, :via_company))

      levels =
        Enum.map(grouped, fn {via_company, owners} ->
          %{
            # Simplified - in reality would need to calculate actual level
            level: 2,
            via: via_company,
            owners: format_owners_for_chain(owners)
          }
        end)

      chain ++ levels
    else
      chain
    end
  end

  defp format_owners_for_chain(owners) do
    Enum.map(owners, fn owner ->
      %{
        name: Map.get(owner, :name) || Map.get(owner, "name"),
        country: Map.get(owner, :country) || Map.get(owner, "country"),
        percentage:
          Map.get(owner, :ownership_percentage) || Map.get(owner, "ownership_percentage"),
        type:
          if(Map.get(owner, :type) == :person or Map.get(owner, "type") == "person",
            do: :person,
            else: :company
          )
      }
    end)
  end

  defp extract_countries(owners) do
    owners
    |> Enum.map(fn owner -> Map.get(owner, :country) || Map.get(owner, "country") end)
    |> Enum.reject(&is_nil/1)
    # Always include Czech Republic
    |> Enum.concat(["CZ"])
  end

  defp find_ultimate_owners(owners) do
    # ARCHER SUPREME FIX: Ultimate beneficial owners MUST be natural persons only
    # Czech Law (Act 253/2008 Coll. § 4): UBO = natural person with >25% ownership OR ultimate control
    # Corporate shareholders (like APIPA HOLDING A.S.) are NOT ultimate beneficial owners

    ultimate_natural_persons =
      owners
      |> Enum.filter(fn owner ->
        # STRICT FILTER: Only natural persons qualify as UBOs
        owner_type = Map.get(owner, :type) || Map.get(owner, "type")

        is_natural_person =
          owner_type == :person or owner_type == "person" or
            String.contains?(to_string(owner_type || ""), ["person", "natural", "individual"])

        # Additional validation: Check ownership threshold (>25% or controlling)
        ownership_pct =
          Map.get(owner, :ownership_percentage) || Map.get(owner, "ownership_percentage") || 0

        # Must be natural person AND meet ownership/control criteria
        is_natural_person and
          (ownership_pct > 25.0 or Map.get(owner, :controlling_interest) == true)
      end)

    # If no natural persons with sufficient ownership found, return empty list
    # This correctly indicates that UBOs cannot be identified from available data
    case ultimate_natural_persons do
      [] ->
        # Log this situation for akciová společnost companies
        Logger.info(
          "No ultimate natural person beneficial owners identified - corporate shareholders only"
        )

        []

      persons ->
        format_owners_for_chain(persons)
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp fetch_and_merge(ico, cache_key, start_time, opts) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    assess_nominee = Keyword.get(opts, :assess_nominee_risk, false)

    # CNB removed - only relevant for regulated financial institutions (banks, insurance companies, investment funds)
    # For regular s.r.o. companies, CNB has no beneficial ownership data
    # rejstrik_firem added for external cross-validation
    sources =
      Keyword.get(opts, :sources, [
        :tax_authority,
        :justice,
        :commercial_register,
        :rejstrik_firem,
        :ares,
        :ebr,
        :isir_deep
      ])

    # Execute parallel queries with timeout (6 sources: Tax Authority, Justice.cz, Commercial Register, ARES, EBR, ISIR Deep)
    source_results = query_sources_parallel(ico, sources, timeout)

    case assemble_result(source_results, ico, start_time, assess_nominee_risk: assess_nominee) do
      {:ok, final_result} ->
        # Cache the result (only a result built from at least one answering source)
        Cache.put(@cache_table, cache_key, final_result, ttl: @cache_ttl)
        {:ok, final_result}

      {:error, _reason} = error ->
        error
    end
  end

  @doc false
  # Builds the verification result from the per-source results of one query
  # round. Exposed (undocumented) so the aggregation can be tested without
  # live registries.
  @spec assemble_result(
          %{optional(atom()) => {:ok, list()} | {:error, term()}},
          String.t(),
          integer(),
          keyword()
        ) :: {:ok, ownership_result()} | {:error, :all_sources_failed}
  def assemble_result(source_results, ico, start_time, opts \\ []) do
    assess_nominee = Keyword.get(opts, :assess_nominee_risk, false)

    # Check if we have at least one successful source
    successful_sources =
      Enum.reject(source_results, fn {_, result} ->
        match?({:error, _}, result)
      end)

    if Enum.empty?(successful_sources) do
      Logger.error("BeneficialOwnership: All sources failed for #{ico}")
      {:error, :all_sources_failed}
    else
      # Merge results with priority and conflict resolution
      merged_result = merge_ownership_data(source_results, ico, start_time)

      # Add nominee risk assessment if requested
      final_result =
        if assess_nominee do
          add_nominee_risk_assessment(merged_result, ico, source_results)
        else
          merged_result
        end

      {:ok, final_result}
    end
  end

  defp query_sources_parallel(ico, sources, _timeout) do
    # Use per-source timeouts defined in @source_timeouts
    # Critical sources (Justice.cz, OR) get 30s, fast sources (ARES) get 10s

    tasks =
      Enum.map(sources, fn source ->
        # Get source-specific timeout, fallback to default
        source_timeout = Map.get(@source_timeouts, source, @default_timeout)

        Task.async(fn ->
          {source, query_single_source(source, ico, source_timeout)}
        end)
      end)

    # Find maximum timeout across all sources for yield_many
    max_timeout =
      sources
      |> Enum.map(fn source -> Map.get(@source_timeouts, source, @default_timeout) end)
      |> Enum.max()

    # Wait for all with maximum timeout + buffer
    tasks
    |> Task.yield_many(max_timeout + 1_000)
    |> Enum.map(fn {task, result} ->
      case result do
        {:ok, source_result} ->
          source_result

        {:exit, reason} ->
          Logger.warning("BeneficialOwnership: Task crashed #{inspect(reason)}")
          Task.shutdown(task, :brutal_kill)
          {:unknown, {:error, :timeout}}

        nil ->
          Logger.warning("BeneficialOwnership: Task timeout")
          Task.shutdown(task, :brutal_kill)
          {:unknown, {:error, :timeout}}
      end
    end)
    |> Map.new()
  end

  defp query_single_source(:justice, ico, timeout) do
    Logger.debug("Querying Justice.cz for #{ico}")

    case apply_timeout(fn -> Justice.get_ownership_structure(ico) end, timeout) do
      {:ok, owners} ->
        {:ok, format_justice_owners(owners)}

      error ->
        Logger.warning("Justice.cz query failed for #{ico}: #{inspect(error)}")
        error
    end
  end

  defp query_single_source(:commercial_register, ico, timeout) do
    Logger.debug("Querying Commercial Register for #{ico}")

    case apply_timeout(fn -> CommercialRegister.get_beneficial_owners(ico) end, timeout) do
      {:ok, owners} ->
        {:ok, format_commercial_register_owners(owners)}

      error ->
        Logger.warning("Commercial Register query failed for #{ico}: #{inspect(error)}")
        error
    end
  end

  defp query_single_source(:ares, ico, timeout) do
    Logger.debug("Querying ARES for #{ico}")

    case apply_timeout(fn -> Ares.get_by_ico(ico) end, timeout) do
      {:ok, company_data} ->
        {:ok, extract_ares_owners(company_data)}

      error ->
        Logger.warning("ARES query failed for #{ico}: #{inspect(error)}")
        error
    end
  end

  defp query_single_source(:ebr, ico, timeout) do
    Logger.debug("Querying European Business Register for #{ico}")

    case apply_timeout(fn -> EBR.get_ownership_structure(ico, "CZ", depth: 3) end, timeout) do
      {:ok, ownership_info} ->
        {:ok, format_ebr_owners(ownership_info)}

      error ->
        Logger.warning("EBR query failed for #{ico}: #{inspect(error)}")
        error
    end
  end

  defp query_single_source(:tax_authority, ico, timeout) do
    Logger.debug("Querying Tax Authority for #{ico}")

    case apply_timeout(
           fn -> TaxAuthority.get_beneficial_owners_from_vat_registry(ico) end,
           timeout
         ) do
      {:ok, tax_data} ->
        {:ok, format_tax_authority_owners(tax_data)}

      error ->
        Logger.warning("Tax Authority query failed for #{ico}: #{inspect(error)}")
        error
    end
  end

  defp query_single_source(:isir_deep, ico, timeout) do
    Logger.debug("Querying ISIR deep document parsing for #{ico}")

    # Enhanced ISIR with document parsing for ownership extraction
    result =
      apply_timeout(fn -> Isir.extract_ownership_from_insolvency_documents(ico) end, timeout)

    case result do
      {:ok, _} -> :ok
      error -> Logger.warning("ISIR deep parsing failed for #{ico}: #{inspect(error)}")
    end

    isir_deep_source_result(result)
  end

  defp query_single_source(:rejstrik_firem, ico, timeout) do
    Logger.debug("Querying Rejstrik Firem for #{ico}")

    case apply_timeout(fn -> RejstrikFirem.get_ownership(ico) end, timeout) do
      {:ok, owners} ->
        {:ok, format_rejstrik_firem_owners(owners)}

      error ->
        Logger.warning("Rejstrik Firem query failed for #{ico}: #{inspect(error)}")
        error
    end
  end

  defp query_single_source(source, _ico, _timeout) do
    Logger.warning("Unknown source: #{source}")
    {:error, :unknown_source}
  end

  @doc false
  # Maps the ISIR deep-parsing adapter result to a source result. A failure
  # stays a failure, like every other source: `{:ok, []}` would read as "ISIR
  # answered and found no owners", count as a successful source, disarm the
  # :all_sources_failed guard and mark the result verified (and cache it 24h).
  @spec isir_deep_source_result(term()) :: {:ok, [map()]} | {:error, term()}
  def isir_deep_source_result({:ok, ownership_data}),
    do: {:ok, format_isir_deep_owners(ownership_data)}

  def isir_deep_source_result({:error, _reason} = error), do: error

  def isir_deep_source_result(other), do: {:error, {:unexpected_result, other}}

  defp apply_timeout(fun, timeout) do
    task = Task.async(fun)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} -> result
      nil -> {:error, :timeout}
      {:exit, reason} -> {:error, reason}
    end
  end

  # ============================================================================
  # Data Formatting Functions
  # ============================================================================

  defp format_justice_owners(owners) when is_list(owners) do
    Enum.map(owners, fn owner ->
      # Support both :share and :ownership_pct field names from Justice.cz
      ownership =
        Map.get(owner, :ownership_pct) ||
          Map.get(owner, "ownership_pct") ||
          parse_percentage(Map.get(owner, :share) || Map.get(owner, "share"))

      %{
        # Keep original name, don't normalize yet
        name: Map.get(owner, :name) || Map.get(owner, "name"),
        ownership_percentage: ownership,
        role: Map.get(owner, :role) || Map.get(owner, "role"),
        address: Map.get(owner, :address) || Map.get(owner, "address"),
        # Preserve share number
        share_number: Map.get(owner, :share_number) || Map.get(owner, "share_number"),
        source: :justice
      }
    end)
  end

  defp format_justice_owners(_), do: []

  defp format_commercial_register_owners(owners) when is_list(owners) do
    Enum.map(owners, fn owner ->
      # Commercial Register returns :ownership_pct directly as a float
      ownership =
        Map.get(owner, :ownership_pct) || Map.get(owner, "ownership_pct") ||
          parse_percentage(Map.get(owner, :shares) || Map.get(owner, "shares"))

      %{
        name: normalize_name(Map.get(owner, :name) || Map.get(owner, "name")),
        ownership_percentage: ownership,
        role: Map.get(owner, :role) || Map.get(owner, "role"),
        since:
          Map.get(owner, :appointment_date) || Map.get(owner, "appointment_date") ||
            Map.get(owner, :since) || Map.get(owner, "since"),
        source: :commercial_register
      }
    end)
  end

  defp format_commercial_register_owners(_), do: []

  defp extract_ares_owners(company_data) when is_map(company_data) do
    # ARES typically has statutory representatives, not beneficial owners
    # Extract what we can from statutory body
    statutory =
      Map.get(company_data, :statutory_body) || Map.get(company_data, "statutory_body") || []

    case statutory do
      members when is_list(members) ->
        Enum.map(members, fn member ->
          %{
            name: normalize_name(extract_member_name(member)),
            # ARES doesn't provide ownership
            ownership_percentage: nil,
            role: extract_member_role(member),
            since: extract_member_since(member),
            source: :ares
          }
        end)

      _ ->
        []
    end
  end

  defp extract_ares_owners(_), do: []

  defp format_ebr_owners(ownership_info) when is_map(ownership_info) do
    owners = Map.get(ownership_info, :owners) || Map.get(ownership_info, "owners") || []

    Enum.map(owners, fn owner ->
      %{
        name: normalize_name(Map.get(owner, :name) || Map.get(owner, "name")),
        ownership_percentage:
          parse_percentage(
            Map.get(owner, :ownership_percentage) || Map.get(owner, "ownership_percentage")
          ),
        role: Map.get(owner, :role) || Map.get(owner, "role"),
        ownership_type:
          Map.get(owner, :ownership_type) || Map.get(owner, "ownership_type") || :direct,
        country: Map.get(owner, :country) || Map.get(owner, "country"),
        via_company: Map.get(owner, :via_company) || Map.get(owner, "via_company"),
        # EBR data is typically verified through official registers
        verified: true,
        source: :ebr
      }
    end)
  end

  defp format_ebr_owners(_), do: []

  defp format_tax_authority_owners(tax_data) when is_map(tax_data) do
    # Extract beneficial owners from Tax Authority data (BRAVO SQUAD enhancement)
    owners = Map.get(tax_data, :beneficial_owners) || []

    # Add additional metadata from Tax Authority
    base_owners =
      Enum.map(owners, fn owner ->
        %{
          name: normalize_name(Map.get(owner, :name) || Map.get(owner, "name")),
          ownership_percentage:
            parse_percentage(Map.get(owner, :percentage) || Map.get(owner, "percentage")),
          nationality: Map.get(owner, :nationality) || "CZ",
          pep: Map.get(owner, :pep) || false,
          # Tax Authority data is government-verified
          verified_by_government: true,
          aml_compliant: Map.get(tax_data, :aml_reporting_compliant) || false,
          vat_registered: Map.get(tax_data, :has_vat_registration) || false,
          role: Map.get(owner, :role),
          source: :tax_authority
        }
      end)

    # If no beneficial owners but we have VAT/AML data, include metadata
    if Enum.empty?(base_owners) && Map.get(tax_data, :has_vat_registration) do
      # Return empty list but the metadata will be captured in merge
      []
    else
      base_owners
    end
  end

  defp format_tax_authority_owners(_), do: []

  defp format_isir_deep_owners(ownership_data) when is_map(ownership_data) do
    # Format ISIR deep document parsing results (CHARLIE SQUAD Track B)
    beneficial_owners = Map.get(ownership_data, :beneficial_owners) || []
    shareholder_creditors = Map.get(ownership_data, :shareholders_as_creditors) || []

    # Convert beneficial owners from documents
    owners_from_docs =
      Enum.map(beneficial_owners, fn owner ->
        %{
          name: normalize_name(Map.get(owner, :name) || Map.get(owner, "name")),
          ownership_percentage:
            parse_percentage(
              Map.get(owner, :ownership_percentage) || Map.get(owner, "ownership_percentage")
            ),
          role: Map.get(owner, :role),
          ownership_type: Map.get(owner, :ownership_type) || :direct,
          verified_by_court: Map.get(owner, :verified_by_court) || true,
          document_type: Map.get(owner, :document_type),
          insolvency_disclosed: true,
          confidence: Map.get(owner, :confidence) || 0.85,
          source: :isir_deep
        }
      end)

    # Convert shareholder-creditors (indirect ownership evidence)
    creditor_owners =
      Enum.map(shareholder_creditors, fn creditor ->
        %{
          name:
            normalize_name(
              Map.get(creditor, :creditor_name) || Map.get(creditor, "creditor_name")
            ),
          ownership_percentage: Map.get(creditor, :estimated_ownership),
          ownership_type: :inferred_from_debt,
          claim_amount: Map.get(creditor, :claim_amount),
          ownership_likelihood: Map.get(creditor, :ownership_likelihood) || 0.7,
          verified_by_court: true,
          source: :isir_creditor
        }
      end)

    # Combine both sources
    owners_from_docs ++ creditor_owners
  end

  defp format_isir_deep_owners(_), do: []

  defp format_rejstrik_firem_owners(owners) when is_list(owners) do
    Enum.map(owners, fn owner ->
      %{
        name: Map.get(owner, :name) || Map.get(owner, "name"),
        ownership_percentage:
          Map.get(owner, :ownership_percentage) || Map.get(owner, "ownership_percentage"),
        role: Map.get(owner, :role) || Map.get(owner, "role"),
        since: Map.get(owner, :since) || Map.get(owner, "since"),
        address: Map.get(owner, :address) || Map.get(owner, "address"),
        source: :rejstrik_firem
      }
    end)
  end

  defp format_rejstrik_firem_owners(_), do: []

  defp extract_member_name(member) when is_map(member) do
    Map.get(member, :name) || Map.get(member, "name") ||
      "#{Map.get(member, :first_name) || Map.get(member, "first_name")} #{Map.get(member, :last_name) || Map.get(member, "last_name")}"
  end

  defp extract_member_name(name) when is_binary(name), do: name
  defp extract_member_name(_), do: "Unknown"

  defp extract_member_role(member) when is_map(member) do
    Map.get(member, :function) || Map.get(member, "function") || Map.get(member, :role) ||
      Map.get(member, "role") || "jednatel"
  end

  defp extract_member_role(_), do: "jednatel"

  defp extract_member_since(member) when is_map(member) do
    Map.get(member, :since) || Map.get(member, "since") || Map.get(member, :from_date) ||
      Map.get(member, "from_date")
  end

  defp extract_member_since(_), do: nil

  # ============================================================================
  # Data Merging Logic
  # ============================================================================

  defp merge_ownership_data(source_results, ico, start_time) do
    # Extract successful results (7 sources now including rejstrik_firem)
    # source_results is a map from query_sources_parallel (converted via Map.new())
    tax_authority_data = Map.get(source_results, :tax_authority, {:error, :not_queried})
    justice_data = Map.get(source_results, :justice, {:error, :not_queried})
    commercial_data = Map.get(source_results, :commercial_register, {:error, :not_queried})
    rejstrik_firem_data = Map.get(source_results, :rejstrik_firem, {:error, :not_queried})
    ares_data = Map.get(source_results, :ares, {:error, :not_queried})
    ebr_data = Map.get(source_results, :ebr, {:error, :not_queried})
    isir_deep_data = Map.get(source_results, :isir_deep, {:error, :not_queried})

    # Collect all owners from successful sources (Tax Authority priority)
    all_owners =
      collect_all_owners(
        tax_authority_data,
        justice_data,
        commercial_data,
        rejstrik_firem_data,
        ares_data,
        ebr_data,
        isir_deep_data
      )

    # Merge owners with fuzzy matching and conflict resolution
    merged_owners = merge_owners_with_priority(all_owners)

    # Calculate verification status and confidence (Tax Authority is government-verified)
    verification_sources = get_verification_sources(source_results)

    {verified, confidence} =
      calculate_verification_and_confidence(
        merged_owners,
        verification_sources,
        justice_data,
        tax_authority_data
      )

    # Extract share capital (prioritize Tax Authority, Justice.cz, then EBR)
    share_capital =
      extract_share_capital(
        tax_authority_data,
        justice_data,
        commercial_data,
        rejstrik_firem_data,
        ares_data,
        ebr_data,
        isir_deep_data
      )

    # Build final result
    %{
      beneficial_owners: merged_owners,
      # Legacy compatibility for tests
      owners: merged_owners,
      share_capital: share_capital,
      verified: verified,
      verification_sources: verification_sources,
      confidence: confidence_to_numeric(confidence),
      fetched_at: DateTime.utc_now(),
      cache_ttl: @cache_ttl,
      # Will be added by add_nominee_risk_assessment if requested
      nominee_risk_assessment: nil,
      metadata: %{
        ico: ico,
        query_duration_ms: System.monotonic_time(:millisecond) - start_time,
        source_results: %{
          justice: result_status(justice_data),
          commercial_register: result_status(commercial_data),
          rejstrik_firem: result_status(rejstrik_firem_data),
          ares: result_status(ares_data),
          ebr: result_status(ebr_data),
          tax_authority: result_status(tax_authority_data),
          isir_deep: result_status(isir_deep_data)
        }
      }
    }
  end

  defp collect_all_owners(
         tax_authority_result,
         justice_result,
         commercial_result,
         rejstrik_firem_result,
         ares_result,
         ebr_result,
         isir_deep_result
       ) do
    owners = []

    # Tax Authority has highest priority (government-verified data) - BRAVO SQUAD
    owners =
      case tax_authority_result do
        {:ok, tax_owners} -> owners ++ Enum.map(tax_owners, &Map.put(&1, :priority, 0))
        _ -> owners
      end

    owners =
      case justice_result do
        {:ok, justice_owners} -> owners ++ Enum.map(justice_owners, &Map.put(&1, :priority, 1))
        _ -> owners
      end

    # EBR has high priority for cross-border verification
    owners =
      case ebr_result do
        {:ok, ebr_owners} -> owners ++ Enum.map(ebr_owners, &Map.put(&1, :priority, 1))
        _ -> owners
      end

    # Rejstrik Firem for cross-validation (medium-high priority as commercial aggregator)
    owners =
      case rejstrik_firem_result do
        {:ok, rejstrik_owners} -> owners ++ Enum.map(rejstrik_owners, &Map.put(&1, :priority, 2))
        _ -> owners
      end

    # ISIR deep parsing has medium-high priority (court-verified documents) - CHARLIE SQUAD
    owners =
      case isir_deep_result do
        {:ok, isir_owners} -> owners ++ Enum.map(isir_owners, &Map.put(&1, :priority, 2))
        _ -> owners
      end

    owners =
      case commercial_result do
        {:ok, commercial_owners} ->
          owners ++ Enum.map(commercial_owners, &Map.put(&1, :priority, 3))

        _ ->
          owners
      end

    owners =
      case ares_result do
        {:ok, ares_owners} -> owners ++ Enum.map(ares_owners, &Map.put(&1, :priority, 4))
        _ -> owners
      end

    owners
  end

  defp merge_owners_with_priority(all_owners) do
    merged =
      all_owners
      |> Enum.group_by(&normalize_name(&1.name))
      |> Enum.map(fn {normalized_name, owner_entries} ->
        merge_single_owner(normalized_name, owner_entries)
      end)
      # Remove nil entries
      |> Enum.filter(& &1)

    # Validate and normalize ownership percentages
    normalized = normalize_ownership_percentages(merged)

    # Sort by ownership percentage
    Enum.sort_by(normalized, &(&1.ownership_percentage || 0.0), &>=/2)
  end

  defp normalize_ownership_percentages([]) do
    []
  end

  defp normalize_ownership_percentages(owners) when is_list(owners) do
    # Get all non-nil ownership percentages
    percentages =
      owners
      |> Enum.map(& &1.ownership_percentage)
      |> Enum.reject(&is_nil/1)

    cond do
      # No percentages - can't normalize
      percentages == [] ->
        owners

      # Multiple owners all have 100% - this is impossible, reset all to nil
      # Single owner with 100% is valid for s.r.o. companies
      Enum.count(percentages) == Enum.count(owners) and Enum.count(owners) > 1 and
          Enum.all?(percentages, &(&1 == 100.0)) ->
        Logger.warning(
          "Detected impossible ownership: all #{Enum.count(owners)} owners have 100%. Setting to nil."
        )

        Enum.map(owners, fn owner ->
          %{owner | ownership_percentage: nil}
        end)

      # Sum is not approximately 100% (allow 1% tolerance for rounding)
      true ->
        total = Enum.sum(percentages)

        cond do
          # Sum is reasonable (99-101%)
          total >= 99.0 and total <= 101.0 ->
            owners

          # Sum is way off - normalize proportionally
          total > 0 ->
            Logger.info("Normalizing ownership percentages (total: #{total}% -> 100%)")

            Enum.map(owners, fn owner ->
              case owner.ownership_percentage do
                nil ->
                  owner

                pct ->
                  normalized = Float.round(pct / total * 100, 2)
                  %{owner | ownership_percentage: normalized}
              end
            end)

          # Total is 0 - set all to nil
          true ->
            Enum.map(owners, fn owner ->
              %{owner | ownership_percentage: nil}
            end)
        end
    end
  end

  defp normalize_ownership_percentages(owners), do: owners

  defp merge_single_owner(_normalized_name, owner_entries) do
    # Sort by priority (Justice.cz first)
    sorted_entries = Enum.sort_by(owner_entries, & &1.priority)

    # Take the first (highest priority) as base
    base = List.first(sorted_entries)

    # Collect all sources that have this owner
    sources =
      owner_entries
      |> Enum.map(& &1.source)
      |> Enum.uniq()

    # Special handling for same owner with multiple shares from same source
    # Group by source and sum percentages within each source
    ownership_by_source =
      owner_entries
      |> Enum.group_by(& &1.source)
      |> Enum.map(fn {source, entries} ->
        total =
          entries
          |> Enum.map(& &1.ownership_percentage)
          |> Enum.reject(&is_nil/1)
          |> Enum.sum()

        {source, total}
      end)
      |> Map.new()

    # Merge ownership percentages (if multiple sources, take average or highest)
    ownership_percentage =
      case ownership_by_source do
        empty when empty == %{} ->
          nil

        single when map_size(single) == 1 ->
          # Single source - use its total
          single |> Map.values() |> List.first()

        multi ->
          # Multiple sources - prefer Justice.cz, then take highest
          cond do
            Map.has_key?(multi, :justice) ->
              Map.get(multi, :justice)

            Map.has_key?(multi, :tax_authority) ->
              Map.get(multi, :tax_authority)

            true ->
              multi |> Map.values() |> Enum.max()
          end
      end

    # Round the percentage if not nil
    ownership_percentage =
      if ownership_percentage, do: Float.round(ownership_percentage * 1.0, 2), else: nil

    # Determine confidence based on source agreement
    confidence = determine_owner_confidence(sources, ownership_percentage)

    %{
      # Use original name from highest priority source
      name: base.name,
      ownership_percentage: ownership_percentage,
      role: base.role,
      verified: Enum.count(sources) >= 2 or :justice in sources,
      sources: sources,
      confidence: confidence
    }
  end

  defp determine_owner_confidence(sources, ownership_percentage) do
    cond do
      # High confidence: Tax Authority data (government source)
      :tax_authority in sources -> :high
      # High confidence: Justice.cz confirms OR all sources agree
      :justice in sources and Enum.count(sources) >= 2 -> :high
      # High confidence: ISIR deep parsing with court verification
      :isir_deep in sources and Enum.count(sources) >= 2 -> :high
      # High confidence: 3 sources agree
      Enum.count(sources) >= 3 -> :high
      # Medium confidence: 2 sources agree
      Enum.count(sources) == 2 -> :medium
      # Medium confidence: Justice.cz alone with ownership data
      :justice in sources and ownership_percentage != nil -> :medium
      # Medium confidence: ISIR deep alone (court documents)
      :isir_deep in sources -> :medium
      # Low confidence: Single source
      true -> :low
    end
  end

  defp calculate_verification_and_confidence(
         merged_owners,
         verification_sources,
         _justice_data,
         _tax_authority_data
       ) do
    has_tax_authority = :tax_authority in verification_sources
    has_justice = :justice in verification_sources
    has_isir_deep = :isir_deep in verification_sources
    source_count = Enum.count(verification_sources)

    # Check if we have ownership percentages
    has_percentages = Enum.any?(merged_owners, &(&1.ownership_percentage != nil))

    # Verified if Tax Authority/Justice.cz confirms OR 2+ sources agree
    verified = has_tax_authority or has_justice or has_isir_deep or source_count >= 2

    # Overall confidence calculation (Government sources = highest confidence)
    confidence =
      cond do
        # High: Tax Authority data (government-verified)
        has_tax_authority -> :high
        # High: Justice + another source with percentages
        has_justice and source_count >= 2 and has_percentages -> :high
        # High: ISIR deep parsing + another source (court-verified documents)
        has_isir_deep and source_count >= 2 -> :high
        # High: All 3+ sources agree
        source_count >= 3 -> :high
        # Medium: Justice alone OR 2 sources
        has_justice or source_count >= 2 -> :medium
        # Medium: ISIR deep alone (court documents)
        has_isir_deep -> :medium
        # Low: Single source
        true -> :low
      end

    {verified, confidence}
  end

  defp extract_share_capital(
         tax_authority_result,
         justice_result,
         commercial_result,
         rejstrik_firem_result,
         ares_result,
         ebr_result,
         isir_deep_result
       ) do
    # Priority: Tax Authority > Justice > Rejstrik Firem > EBR > ISIR > Commercial Register > ARES
    cond do
      match?({:ok, _}, tax_authority_result) ->
        extract_capital_from_result(elem(tax_authority_result, 1))

      match?({:ok, _}, justice_result) ->
        extract_capital_from_result(elem(justice_result, 1))

      match?({:ok, _}, rejstrik_firem_result) ->
        extract_capital_from_result(elem(rejstrik_firem_result, 1))

      match?({:ok, _}, ebr_result) ->
        extract_capital_from_result(elem(ebr_result, 1))

      match?({:ok, _}, isir_deep_result) ->
        extract_capital_from_result(elem(isir_deep_result, 1))

      match?({:ok, _}, commercial_result) ->
        extract_capital_from_result(elem(commercial_result, 1))

      match?({:ok, _}, ares_result) ->
        extract_capital_from_result(elem(ares_result, 1))

      true ->
        nil
    end
  end

  defp extract_capital_from_result(data) do
    # Try to find share capital in the data structure
    case data do
      %{share_capital: capital} when capital != nil -> parse_capital(capital)
      %{"share_capital" => capital} when capital != nil -> parse_capital(capital)
      _ -> nil
    end
  end

  defp parse_capital(capital) when is_binary(capital) do
    capital
    |> String.replace(~r/[^\d,.]/, "")
    |> String.replace(",", ".")
    |> Decimal.new()
  rescue
    _ -> nil
  end

  defp parse_capital(%Decimal{} = capital), do: capital
  defp parse_capital(capital) when is_number(capital), do: Decimal.new(capital)
  defp parse_capital(_), do: nil

  defp get_verification_sources(source_results) do
    source_results
    |> Enum.filter(fn {_source, result} -> match?({:ok, _}, result) end)
    |> Enum.map(fn {source, _} -> source end)
  end

  defp result_status({:ok, _}), do: :success
  defp result_status({:error, :timeout}), do: :timeout
  defp result_status({:error, _}), do: :failed
  defp result_status(_), do: :not_queried

  # ============================================================================
  # Name Normalization and Fuzzy Matching
  # ============================================================================

  @doc false
  def normalize_name(name) when is_binary(name) do
    name
    |> String.trim()
    |> String.downcase()
    |> remove_titles()
    |> normalize_czech_characters()
    |> String.replace(~r/\s+/, " ")
  end

  def normalize_name(_), do: ""

  defp remove_titles(name) do
    # Remove common Czech titles and academic degrees
    name
    # Remove titles with dots (e.g., Ing., Bc., Mgr.)
    |> String.replace(~r/\b(ing|bc|mgr|mudr|judr|phdr|rndr|doc|prof)\./i, "")
    # Remove titles without dots
    |> String.replace(~r/\b(ing|bc|mgr|mudr|judr|phdr|rndr|doc|prof)\b/i, "")
    # Remove academic degrees with various formats including trailing dots
    |> String.replace(~r/\b(ph\.?d\.?|csc\.?|mba|dis\.?|ba|ma|bba)\.?\b/i, "")
    # Remove commas and periods that were used to separate titles
    |> String.replace(~r/[,.]/, "")
    # Clean up multiple spaces
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp normalize_czech_characters(name) do
    # Normalize Czech diacritics for comparison
    name
    |> String.replace("á", "a")
    |> String.replace("č", "c")
    |> String.replace("ď", "d")
    |> String.replace("é", "e")
    |> String.replace("ě", "e")
    |> String.replace("í", "i")
    |> String.replace("ň", "n")
    |> String.replace("ó", "o")
    |> String.replace("ř", "r")
    |> String.replace("š", "s")
    |> String.replace("ť", "t")
    |> String.replace("ú", "u")
    |> String.replace("ů", "u")
    |> String.replace("ý", "y")
    |> String.replace("ž", "z")
  end

  defp parse_percentage(value) when is_number(value), do: Float.round(value * 1.0, 2)

  defp parse_percentage(value) when is_binary(value) do
    value
    |> String.replace(~r/[^\d,.]/, "")
    |> String.replace(",", ".")
    |> Float.parse()
    |> case do
      {percentage, _} -> Float.round(percentage, 2)
      :error -> nil
    end
  end

  defp parse_percentage(_), do: nil

  # ============================================================================
  # Nominee Risk Assessment Functions
  # ============================================================================

  defp add_nominee_risk_assessment(ownership_result, ico, source_results) do
    # Only assess if we have beneficial owners
    case Map.get(ownership_result, :beneficial_owners) do
      [_ | _] = owners ->
        # Get company data for assessment
        company_data = build_company_data_for_assessment(ico, source_results)

        # Assess each owner
        owner_assessments = assess_owners_for_nominee_risk(owners, company_data)

        # Add assessment to result
        Map.put(ownership_result, :nominee_risk_assessment, owner_assessments)

      _ ->
        # No owners to assess
        Map.put(ownership_result, :nominee_risk_assessment, %{
          status: :no_owners_found,
          message: "No beneficial owners identified for nominee risk assessment"
        })
    end
  end

  defp maybe_add_nominee_assessment(cached_result, ico, assess_nominee) do
    if assess_nominee and not Map.has_key?(cached_result, :nominee_risk_assessment) do
      # Need to add nominee assessment to cached result
      case add_nominee_risk_assessment_to_cached(cached_result, ico) do
        {:ok, updated} -> {:ok, updated}
        # Return cached even if assessment fails
        _ -> {:ok, cached_result}
      end
    else
      {:ok, cached_result}
    end
  end

  defp add_nominee_risk_assessment_to_cached(cached_result, ico) do
    # Build minimal company data from cached result
    metadata = Map.get(cached_result, :metadata, %{})

    company_data = %{
      ico: ico,
      name: Map.get(metadata, :company_name, "Unknown"),
      # Would need to query for this
      founded: nil,
      revenue: nil,
      employees: nil,
      business_activities: []
    }

    owners = Map.get(cached_result, :beneficial_owners, [])
    owner_assessments = assess_owners_for_nominee_risk(owners, company_data)

    updated = Map.put(cached_result, :nominee_risk_assessment, owner_assessments)
    {:ok, updated}
  end

  defp build_company_data_for_assessment(ico, source_results) do
    # Extract company information from source results for nominee assessment
    ares_data =
      case Map.get(source_results, :ares) do
        {:ok, data} when is_map(data) -> data
        _ -> %{}
      end

    commercial_data =
      case Map.get(source_results, :commercial_register) do
        {:ok, data} when is_list(data) -> List.first(data) || %{}
        {:ok, data} -> data
        _ -> %{}
      end

    %{
      ico: ico,
      name: extract_company_name(ares_data, commercial_data),
      founded: extract_founding_date(ares_data, commercial_data),
      revenue: extract_revenue(ares_data),
      employees: extract_employee_count(ares_data),
      business_activities: extract_business_activities(ares_data, commercial_data)
    }
  end

  defp assess_owners_for_nominee_risk(owners, company_data) when is_list(owners) do
    # Convert owners to format expected by NomineeRisk module
    owner_data_list =
      Enum.map(owners, fn owner ->
        %{
          name: Map.get(owner, :name) || Map.get(owner, "name"),
          ownership_percentage:
            Map.get(owner, :ownership_percentage) || Map.get(owner, "ownership_percentage"),
          role: Map.get(owner, :role) || Map.get(owner, "role"),
          since: extract_owner_since(owner)
        }
      end)

    # Assess all owners
    case NomineeRisk.assess_multiple(owner_data_list, company_data) do
      {:ok, assessment} ->
        assessment

      {:error, reason} ->
        Logger.warning("Failed to assess nominee risk: #{inspect(reason)}")

        %{
          status: :assessment_failed,
          error: reason,
          message: "Could not complete nominee risk assessment"
        }
    end
  end

  defp extract_company_name(ares_data, commercial_data) do
    Map.get(ares_data, :name) || Map.get(ares_data, "name") ||
      Map.get(commercial_data, :name) || Map.get(commercial_data, "name") ||
      "Unknown Company"
  end

  defp extract_founding_date(ares_data, commercial_data) do
    Map.get(ares_data, :founded) || Map.get(ares_data, "founded") ||
      Map.get(ares_data, :established) || Map.get(ares_data, "established") ||
      Map.get(commercial_data, :founded) || Map.get(commercial_data, "founded") ||
      Map.get(commercial_data, :registered) || Map.get(commercial_data, "registered")
  end

  defp extract_revenue(ares_data) do
    # ARES typically doesn't have revenue, but check anyway
    Map.get(ares_data, :revenue) || Map.get(ares_data, "revenue") ||
      Map.get(ares_data, :turnover) || Map.get(ares_data, "turnover")
  end

  defp extract_employee_count(ares_data) do
    # ARES sometimes has employee range
    case Map.get(ares_data, :employees) || Map.get(ares_data, "employees") ||
           Map.get(ares_data, :employee_count) || Map.get(ares_data, "employee_count") do
      nil ->
        nil

      count when is_integer(count) ->
        count

      range when is_binary(range) ->
        # Parse ranges like "10-49" to take midpoint
        case String.split(range, "-") do
          [min, max] ->
            {min_val, _} = Integer.parse(String.trim(min))
            {max_val, _} = Integer.parse(String.trim(max))
            div(min_val + max_val, 2)

          _ ->
            nil
        end

      _ ->
        nil
    end
  end

  defp extract_business_activities(ares_data, commercial_data) do
    activities = []

    # From ARES
    activities =
      case Map.get(ares_data, :business_activities) || Map.get(ares_data, "business_activities") ||
             Map.get(ares_data, :nace) || Map.get(ares_data, "nace") do
        nil -> activities
        acts when is_list(acts) -> activities ++ acts
        act when is_binary(act) -> activities ++ [act]
        _ -> activities
      end

    # From Commercial Register
    activities =
      case Map.get(commercial_data, :activities) || Map.get(commercial_data, "activities") ||
             Map.get(commercial_data, :scope) || Map.get(commercial_data, "scope") do
        nil -> activities
        acts when is_list(acts) -> activities ++ acts
        act when is_binary(act) -> activities ++ [act]
        _ -> activities
      end

    Enum.uniq(activities)
  end

  defp extract_owner_since(owner) do
    Map.get(owner, :since) || Map.get(owner, "since") ||
      Map.get(owner, :from_date) || Map.get(owner, "from_date") ||
      Map.get(owner, :appointed) || Map.get(owner, "appointed")
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp confidence_to_numeric(confidence) do
    case confidence do
      :high -> 0.9
      :medium -> 0.7
      :low -> 0.3
      val when is_number(val) -> val
      _ -> 0.0
    end
  end
end
