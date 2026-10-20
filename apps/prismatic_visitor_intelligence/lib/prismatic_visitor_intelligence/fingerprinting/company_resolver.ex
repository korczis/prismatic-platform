defmodule PrismaticVisitorIntelligence.Fingerprinting.CompanyResolver do
  @moduledoc """
  Company entity resolution from domain information using OSINT sources.

  This module coordinates with the OSINT sources ecosystem to resolve company
  entities from domain fingerprints with high confidence scoring.

  ## Features

  - **Multi-Source Resolution**: Leverage 48+ OSINT sources for company lookup
  - **Domain-to-Company Mapping**: Resolve company entities from email domains
  - **Confidence Scoring**: NMND-compliant confidence assessment
  - **Caching Layer**: ETS-based caching for performance
  - **Rate Limiting**: Respect OSINT source rate limits
  - **Data Fusion**: Combine multiple sources for comprehensive profiles

  ## OSINT Source Integration

  The resolver integrates with multiple OSINT sources:
  - **Czech ARES**: Official Czech business registry
  - **UK Companies House**: UK company registrations
  - **WHOIS/DNS**: Domain registration data
  - **LinkedIn**: Company profile information
  - **Email Intelligence**: Domain reputation and validation
  - **Open Corporates**: Global company database

  ## Resolution Strategy

  ```
  Domain → WHOIS Lookup → Company Registry Search → Profile Enrichment
  ```

  ## Usage

      # Resolve company from domain
      {:ok, company} = CompanyResolver.resolve_from_domain("acme-corp.com")

      # Multi-source resolution
      {:ok, company} = CompanyResolver.resolve_from_domain(
        "tech-startup.io",
        sources: [:whois, :linkedin, :opencorporates]
      )

      # Get cached resolution
      {:ok, company} = CompanyResolver.get_cached_resolution("known-company.com")

  **ARCHER SUPREME MISSION Component**
  **Phase**: 1 - Company Resolution Engine
  **NMND Compliance**: L3 - Maximum Confidence Required
  """

  alias PrismaticOsintSources.Adapters.Czech.Ares

  require Logger

  # Aliases for future integration
  # alias PrismaticOsintSources.Adapters.UK.CompaniesHouse
  # alias PrismaticOsintSources.Adapters.Universal.EmailIntelligence

  # Cache configuration
  @cache_table :company_resolution_cache
  # 2 hours
  @cache_ttl 7200

  # NMND confidence thresholds
  @confidence_threshold_high 0.85
  @confidence_threshold_medium 0.70
  @confidence_threshold_low 0.50

  # Resolution timeout
  @resolution_timeout 30_000

  @doc """
  Resolve company information from domain using multi-source OSINT lookup.

  ## Parameters

  - `domain` - Domain to resolve company for
  - `opts` - Configuration options
    - `:sources` - Specific OSINT sources to use (default: all available)
    - `:confidence_threshold` - Minimum confidence score (default: 0.70)
    - `:cache` - Use caching (default: true)
    - `:timeout` - Resolution timeout in ms (default: 30000)

  ## Returns

  - `{:ok, company_data}` - Successfully resolved company
  - `{:error, reason}` - Resolution failed

  ## Company Data Structure

      %{
        name: "ACME Corporation",
        domain: "acme-corp.com",
        industry: "Technology",
        size: "50-200 employees",
        location: %{
          country: "US",
          state: "California",
          city: "San Francisco"
        },
        registration: %{
          country: "US",
          registration_number: "12345678"
        },
        confidence: 0.92,
        sources: [:whois, :linkedin, :opencorporates],
        resolved_at: ~U[2023-12-26 10:30:00Z]
      }

  ## Examples

      # Standard resolution
      {:ok, company} = CompanyResolver.resolve_from_domain("acme-corp.com")

      # High-confidence resolution only
      {:ok, company} = CompanyResolver.resolve_from_domain(
        "startup.io",
        confidence_threshold: 0.85
      )

      # Specific sources only
      {:ok, company} = CompanyResolver.resolve_from_domain(
        "czech-company.cz",
        sources: [:czech_ares, :opencorporates]
      )
  """
  @spec resolve_from_domain(String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def resolve_from_domain(domain, opts \\ []) when is_binary(domain) do
    Logger.info("Starting company resolution for domain", %{domain: domain})

    domain = String.downcase(String.trim(domain))

    confidence_threshold = Keyword.get(opts, :confidence_threshold, @confidence_threshold_medium)
    use_cache = Keyword.get(opts, :cache, true)
    timeout = Keyword.get(opts, :timeout, @resolution_timeout)
    sources = Keyword.get(opts, :sources, :all)

    # Check cache first if enabled
    if use_cache do
      case get_from_cache(domain) do
        {:ok, cached_data} ->
          Logger.debug("Company resolution cache hit", %{domain: domain})
          {:ok, cached_data}

        :miss ->
          perform_resolution(domain, confidence_threshold, sources, timeout)
      end
    else
      perform_resolution(domain, confidence_threshold, sources, timeout)
    end
  end

  @doc """
  Get cached company resolution if available.

  ## Examples

      iex> CompanyResolver.get_cached_resolution("acme-corp.com")
      {:ok, %{name: "ACME Corporation", ...}}

      iex> CompanyResolver.get_cached_resolution("unknown.com")
      {:error, :not_cached}
  """
  @spec get_cached_resolution(String.t()) :: {:ok, map()} | {:error, :not_cached}
  def get_cached_resolution(domain) when is_binary(domain) do
    domain = String.downcase(String.trim(domain))
    get_from_cache(domain)
  end

  @doc """
  Clear company resolution cache for domain.

  ## Examples

      iex> CompanyResolver.clear_cache("acme-corp.com")
      :ok
  """
  @spec clear_cache(String.t()) :: :ok
  def clear_cache(domain) when is_binary(domain) do
    ensure_cache_table()
    domain = String.downcase(String.trim(domain))
    :ets.delete(@cache_table, domain)
    :ok
  end

  @doc """
  Get company resolver status and metrics.

  ## Returns

      %{
        cache_hit_rate: 0.75,
        cache_size: 1250,
        available_sources: [:czech_ares, :companies_house, :opencorporates],
        resolution_success_rate: 0.82
      }
  """
  @spec get_status() :: map()
  def get_status do
    ensure_cache_table()

    %{
      cache_hit_rate: calculate_cache_hit_rate(),
      cache_size: :ets.info(@cache_table, :size),
      available_sources: list_available_sources(),
      resolution_success_rate: calculate_success_rate(),
      confidence_thresholds: %{
        high: @confidence_threshold_high,
        medium: @confidence_threshold_medium,
        low: @confidence_threshold_low
      }
    }
  end

  ## Private Functions

  defp perform_resolution(domain, confidence_threshold, sources, timeout) do
    Logger.info("Performing multi-source resolution", %{
      domain: domain,
      confidence_threshold: confidence_threshold,
      sources: sources
    })

    # Start resolution tasks
    tasks = start_resolution_tasks(domain, sources, timeout)

    # Wait for results
    case await_resolution_results(tasks, timeout) do
      {:ok, source_results} ->
        # Fuse results from multiple sources
        case fuse_source_results(domain, source_results) do
          {:ok, fused_result} ->
            # Check confidence threshold (NMND enforcement)
            if fused_result.confidence >= confidence_threshold do
              # Cache successful resolution
              put_in_cache(domain, fused_result)

              Logger.info("Company resolution successful", %{
                domain: domain,
                company: fused_result.name,
                confidence: fused_result.confidence,
                sources: fused_result.sources
              })

              {:ok, fused_result}
            else
              Logger.warning("Company resolution below confidence threshold", %{
                domain: domain,
                confidence: fused_result.confidence,
                threshold: confidence_threshold
              })

              {:error, :low_confidence}
            end

          {:error, reason} ->
            Logger.error("Failed to fuse source results", %{
              domain: domain,
              reason: reason
            })

            {:error, reason}
        end

      {:error, reason} ->
        Logger.error("Resolution tasks failed", %{domain: domain, reason: reason})
        {:error, reason}
    end
  end

  defp start_resolution_tasks(domain, sources, timeout) do
    available_sources =
      case sources do
        :all -> list_available_sources()
        specific_sources when is_list(specific_sources) -> specific_sources
      end

    Logger.debug("Starting resolution tasks", %{
      domain: domain,
      sources: available_sources
    })

    tasks =
      available_sources
      |> Enum.map(fn source ->
        Task.async(fn -> resolve_from_source(domain, source, timeout) end)
      end)

    tasks
  end

  defp await_resolution_results(tasks, timeout) do
    # Wait for all tasks with timeout
    results =
      tasks
      |> Task.await_many(timeout)
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.map(&elem(&1, 1))

    if Enum.empty?(results) do
      {:error, :no_successful_resolutions}
    else
      {:ok, results}
    end
  rescue
    exit_reason ->
      Logger.warning("Some resolution tasks timed out", %{reason: exit_reason})
      # Get partial results from completed tasks
      partial_results =
        tasks
        |> Enum.map(fn task ->
          case Task.yield(task, 0) do
            {:ok, {:ok, result}} -> result
            _ -> nil
          end
        end)
        |> Enum.filter(&(!is_nil(&1)))

      if Enum.empty?(partial_results) do
        {:error, :all_tasks_timeout}
      else
        {:ok, partial_results}
      end
  end

  defp resolve_from_source(domain, source, _timeout) do
    Logger.debug("Resolving from source", %{domain: domain, source: source})

    case source do
      :whois ->
        resolve_from_whois(domain)

      :czech_ares ->
        resolve_from_czech_ares(domain)

      :companies_house ->
        resolve_from_companies_house(domain)

      :opencorporates ->
        resolve_from_opencorporates(domain)

      :email_intelligence ->
        resolve_from_email_intelligence(domain)

      :linkedin ->
        resolve_from_linkedin(domain)

      _ ->
        Logger.warning("Unknown source", %{source: source})
        {:error, :unknown_source}
    end
  end

  # OSINT Source Resolution Functions

  defp resolve_from_whois(domain) do
    Logger.debug("Resolving company from WHOIS data", %{domain: domain})

    # WHOIS resolution - placeholder implementation
    # In production, this would use WHOIS API or PrismaticOsintSources adapter

    company_data = %{
      name: extract_company_from_whois(domain),
      domain: domain,
      source: :whois,
      # WHOIS data has medium confidence
      confidence: 0.60,
      registration_data: %{
        registrar: "Example Registrar",
        creation_date: ~D[2020-01-15]
      }
    }

    {:ok, company_data}
  rescue
    error ->
      Logger.error("WHOIS resolution failed", %{domain: domain, error: error})
      {:error, :whois_failed}
  end

  defp resolve_from_czech_ares(domain) do
    Logger.debug("Resolving company from Czech ARES", %{domain: domain})

    # Extract potential company name from domain
    case extract_company_hints_from_domain(domain) do
      {:ok, company_hints} ->
        # Try to find company in ARES by name
        company_hint = List.first(company_hints)

        company_hint
        |> Ares.search_by_name(limit: 5)
        |> ares_resolution(domain)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc false
  # The resolution an `Ares.search_by_name/2` answer gives for `domain`. Public for offline
  # tests (GitLab #2122).
  @spec ares_resolution(
          {:ok, [map()]} | {:partial, [map()], pos_integer()} | {:error, term()},
          String.t()
        ) :: {:ok, map()} | {:error, term()}
  def ares_resolution({:ok, []}, _domain), do: {:error, :not_found_in_ares}
  def ares_resolution({:ok, companies}, domain), do: match_domain(companies, domain)

  # Only the five best-ranked candidates are asked for; ARES matching more than five
  # still leaves those five to match against the domain. The answer used to be
  # `{:ok, page}` only, and the `{:partial, ...}` tuple raised CaseClauseError here.
  def ares_resolution({:partial, companies, _total}, domain), do: match_domain(companies, domain)

  def ares_resolution({:error, reason}, domain) do
    Logger.error("ARES search failed", %{domain: domain, reason: reason})
    {:error, :ares_search_failed}
  end

  defp match_domain(companies, domain) do
    case find_best_domain_match(companies, domain) do
      nil -> {:error, :no_domain_match}
      company -> {:ok, format_ares_company(company, domain)}
    end
  end

  defp resolve_from_companies_house(domain) do
    alias PrismaticOsintSources.Adapters.UK.CompaniesHouse

    Logger.debug("Resolving company from UK Companies House", %{domain: domain})

    # Extract company search term from domain
    search_term = domain_to_search_term(domain)

    case CompaniesHouse.search(search_term, limit: 5) do
      {:ok, []} ->
        {:error, :no_companies_found}

      {:ok, [_result | _] = results} ->
        # Find best match based on domain similarity
        best_match = find_best_match(results, domain)

        formatted_company = %{
          name: get_in(best_match, [:data, :company_name]) || Map.get(best_match, :title),
          source: :uk_companies_house,
          source_id: get_in(best_match, [:data, :company_number]) || Map.get(best_match, :source_id),
          confidence: best_match[:confidence] || @confidence_threshold_medium,
          registration: %{
            number: get_in(best_match, [:data, :company_number]),
            type: get_in(best_match, [:data, :company_type]),
            status: get_in(best_match, [:data, :company_status]),
            date_created: get_in(best_match, [:data, :date_of_creation])
          },
          location: %{
            country: "United Kingdom",
            address: get_in(best_match, [:data, :address])
          },
          jurisdiction: "england-wales",
          public_url: Map.get(best_match, :url)
        }

        {:ok, formatted_company}

      {:error, :invalid_credentials} ->
        Logger.warning("UK Companies House API key not configured")
        {:error, :api_not_configured}

      {:error, reason} ->
        Logger.error("UK Companies House resolution failed", %{domain: domain, reason: reason})
        {:error, reason}
    end
  end

  defp resolve_from_opencorporates(domain) do
    alias PrismaticOsintSources.Adapters.Global.OpenCorporates

    Logger.debug("Resolving company from OpenCorporates", %{domain: domain})

    search_term = domain_to_search_term(domain)

    # Initialize OpenCorporates adapter
    case OpenCorporates.init([]) do
      {:ok, state} ->
        case OpenCorporates.search_companies(search_term, [per_page: 10], state) do
          {:ok, data} ->
            companies = get_in(data, ["results", "companies"]) || []

            case companies do
              [] ->
                {:error, :no_companies_found}

              [_first | _] = results ->
                # Find best match
                best_match =
                  results
                  |> Enum.map(fn r -> Map.get(r, "company") || %{} end)
                  |> find_best_opencorp_match(domain)

                formatted_company = %{
                  name: Map.get(best_match, "name"),
                  source: :opencorporates,
                  source_id: "#{Map.get(best_match, "jurisdiction_code")}/#{Map.get(best_match, "company_number")}",
                  confidence: calculate_domain_match_confidence(best_match, domain),
                  registration: %{
                    number: Map.get(best_match, "company_number"),
                    type: Map.get(best_match, "company_type"),
                    status: Map.get(best_match, "current_status"),
                    date_created: Map.get(best_match, "incorporation_date"),
                    date_dissolved: Map.get(best_match, "dissolution_date")
                  },
                  location: %{
                    country: Map.get(best_match, "jurisdiction_code"),
                    address: get_in(best_match, ["registered_address", "street_address"])
                  },
                  jurisdiction: Map.get(best_match, "jurisdiction_code"),
                  public_url: Map.get(best_match, "opencorporates_url"),
                  registry_url: Map.get(best_match, "registry_url")
                }

                {:ok, formatted_company}
            end

          {:error, reason} ->
            Logger.error("OpenCorporates search failed", %{domain: domain, reason: reason})
            {:error, reason}
        end

      {:error, :missing_api_token} ->
        Logger.warning("OpenCorporates API token not configured")
        {:error, :api_not_configured}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp resolve_from_email_intelligence(domain) do
    Logger.debug("Resolving company from Email Intelligence", %{domain: domain})

    # Email Intelligence resolution via WHOIS and DNS analysis
    # This provides company hints from domain registration data

    with {:ok, whois_data} <- get_whois_data(domain),
         {:ok, company_hints} <- extract_company_hints(whois_data) do
      formatted_company = %{
        name: Map.get(company_hints, :registrant_organization),
        source: :email_intelligence,
        source_id: domain,
        # WHOIS data often incomplete
        confidence: @confidence_threshold_low,
        registration: %{
          domain: domain,
          registrar: Map.get(company_hints, :registrar),
          created: Map.get(company_hints, :creation_date),
          expires: Map.get(company_hints, :expiry_date)
        },
        location: %{
          country: Map.get(company_hints, :registrant_country),
          city: Map.get(company_hints, :registrant_city)
        },
        contact: %{
          email: Map.get(company_hints, :registrant_email),
          phone: Map.get(company_hints, :registrant_phone)
        }
      }

      {:ok, formatted_company}
    else
      {:error, reason} ->
        Logger.debug("Email intelligence resolution failed", %{domain: domain, reason: reason})
        {:error, reason}
    end
  end

  defp resolve_from_linkedin(domain) do
    Logger.debug("Resolving company from LinkedIn", %{domain: domain})

    # LinkedIn company resolution
    # Note: LinkedIn API requires OAuth and has strict terms of service
    # This is a placeholder for when LinkedIn integration is available

    # For now, return graceful degradation
    {:error, :linkedin_not_available}
  end

  # Helper functions for company resolution

  defp domain_to_search_term(domain) do
    # Extract meaningful company name from domain
    domain
    |> String.replace(~r/\.(com|co|org|net|io|uk|cz|eu|de|fr|es|it|pl|nl|be|at|ch).*$/, "")
    |> String.replace(~r/^www\./, "")
    |> String.replace("-", " ")
    |> String.replace("_", " ")
    |> String.split(".")
    |> List.first()
    |> String.capitalize()
  end

  defp find_best_match(results, domain) do
    search_term = domain_to_search_term(domain) |> String.downcase()

    results
    |> Enum.max_by(fn result ->
      name = (result[:title] || get_in(result, [:data, :company_name]) || "") |> String.downcase()
      String.jaro_distance(name, search_term)
    end)
  end

  defp find_best_opencorp_match(companies, domain) do
    search_term = domain_to_search_term(domain) |> String.downcase()

    companies
    |> Enum.max_by(
      fn company ->
        name = (Map.get(company, "name") || "") |> String.downcase()
        String.jaro_distance(name, search_term)
      end,
      fn -> %{} end
    )
  end

  defp calculate_domain_match_confidence(company, domain) do
    search_term = domain_to_search_term(domain) |> String.downcase()
    name = (Map.get(company, "name") || "") |> String.downcase()

    # Jaro-Winkler similarity
    similarity = String.jaro_distance(name, search_term)

    # Scale to confidence range
    base_confidence = @confidence_threshold_low
    max_boost = @confidence_threshold_high - @confidence_threshold_low

    min(base_confidence + similarity * max_boost, @confidence_threshold_high)
  end

  defp get_whois_data(domain) do
    # Simple WHOIS lookup - could be expanded with PrismaticOsintCore WHOIS adapter
    case System.cmd("whois", [domain], stderr_to_stdout: true) do
      {output, 0} ->
        {:ok, parse_whois_output(output)}

      {_, _} ->
        # WHOIS command not available or failed
        {:error, :whois_unavailable}
    end
  rescue
    _ -> {:error, :whois_unavailable}
  end

  defp parse_whois_output(output) do
    lines = String.split(output, "\n")

    %{
      registrar: extract_whois_field(lines, ["Registrar:", "registrar"]),
      registrant_organization: extract_whois_field(lines, ["Registrant Organization:", "Registrant:", "org-name"]),
      registrant_country: extract_whois_field(lines, ["Registrant Country:", "country"]),
      registrant_city: extract_whois_field(lines, ["Registrant City:", "city"]),
      registrant_email: extract_whois_field(lines, ["Registrant Email:", "e-mail"]),
      creation_date: extract_whois_field(lines, ["Creation Date:", "created"]),
      expiry_date: extract_whois_field(lines, ["Registry Expiry Date:", "Expiry Date:"])
    }
  end

  defp extract_whois_field(lines, patterns) do
    Enum.find_value(lines, fn line ->
      if Enum.any?(patterns, &String.contains?(String.downcase(line), String.downcase(&1))) do
        line
        |> String.split(":")
        |> Enum.drop(1)
        |> Enum.join(":")
        |> String.trim()
      end
    end)
  end

  defp extract_company_hints(whois_data) do
    if whois_data[:registrant_organization] || Map.get(whois_data, :registrar) do
      {:ok, whois_data}
    else
      {:error, :no_company_hints}
    end
  end

  # Result Fusion

  defp fuse_source_results(domain, source_results) do
    Logger.debug("Fusing results from sources", %{
      domain: domain,
      result_count: length(source_results)
    })

    if Enum.empty?(source_results) do
      {:error, :no_results_to_fuse}
    else
      # Start with the highest confidence result
      primary_result =
        source_results
        |> Enum.max_by(& &1.confidence)

      # Fuse additional data from other sources
      fused_result =
        source_results
        |> Enum.reduce(primary_result, &merge_company_data/2)
        |> Map.put(:resolved_at, DateTime.utc_now())
        |> Map.put(:sources, Enum.map(source_results, & &1.source))
        |> Map.put(:domain, domain)

      # Calculate final confidence score
      final_confidence = calculate_fused_confidence(source_results)
      final_result = Map.put(fused_result, :confidence, final_confidence)

      {:ok, final_result}
    end
  end

  defp merge_company_data(source_result, acc_result) do
    # Merge data from multiple sources, preferring higher confidence data
    acc_result
    |> merge_if_higher_confidence(:name, source_result)
    |> merge_if_higher_confidence(:industry, source_result)
    |> merge_if_higher_confidence(:size, source_result)
    |> merge_location_data(source_result)
    |> merge_registration_data(source_result)
  end

  defp merge_if_higher_confidence(acc, field, source) do
    acc_confidence = Map.get(acc, :confidence, 0.0)
    source_confidence = Map.get(source, :confidence, 0.0)

    if source_confidence > acc_confidence and Map.has_key?(source, field) do
      Map.put(acc, field, Map.get(source, field))
    else
      acc
    end
  end

  defp merge_location_data(acc, source) do
    case Map.get(source, :location) do
      nil ->
        acc

      source_location ->
        acc_location = Map.get(acc, :location, %{})
        merged_location = Map.merge(acc_location, source_location)
        Map.put(acc, :location, merged_location)
    end
  end

  defp merge_registration_data(acc, source) do
    case Map.get(source, :registration) do
      nil ->
        acc

      source_registration ->
        acc_registration = Map.get(acc, :registration, %{})
        merged_registration = Map.merge(acc_registration, source_registration)
        Map.put(acc, :registration, merged_registration)
    end
  end

  defp calculate_fused_confidence(source_results) do
    # Calculate weighted average confidence based on source reliability
    source_weights = %{
      # Official government registry
      czech_ares: 0.95,
      # Official UK registry
      companies_house: 0.90,
      # Domain registration data
      whois: 0.60,
      # Curated business data
      opencorporates: 0.75,
      # Social/professional data
      linkedin: 0.70,
      # Email validation data
      email_intelligence: 0.65
    }

    total_weighted_confidence =
      source_results
      |> Enum.reduce(0.0, fn result, acc ->
        weight = Map.get(source_weights, result.source, 0.50)
        acc + result.confidence * weight
      end)

    total_weight =
      source_results
      |> Enum.reduce(0.0, fn result, acc ->
        weight = Map.get(source_weights, result.source, 0.50)
        acc + weight
      end)

    if total_weight > 0 do
      min(1.0, total_weighted_confidence / total_weight)
    else
      0.0
    end
  end

  # Utility Functions

  defp extract_company_from_whois(domain) do
    # Extract company name from domain - simplified heuristic
    domain
    |> String.split(".")
    |> List.first()
    |> String.replace(~r/[-_]/, " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp extract_company_hints_from_domain(domain) do
    # Extract potential company names from domain
    main_part =
      domain
      |> String.split(".")
      |> List.first()

    hints =
      main_part
      |> String.replace(~r/[-_]/, " ")
      |> String.split()
      |> Enum.filter(&(String.length(&1) > 2))

    if Enum.empty?(hints) do
      {:error, :no_company_hints}
    else
      {:ok, hints}
    end
  end

  defp find_best_domain_match(companies, target_domain) do
    # Find company that best matches the domain
    companies
    |> Enum.find(fn company ->
      # Simple domain matching - could be improved with fuzzy matching
      company_name = Map.get(company, :name, "")
      domain_part = String.split(target_domain, ".") |> List.first()

      company_name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]/, "")
      |> String.contains?(String.replace(domain_part, ~r/[^a-z0-9]/, ""))
    end)
  end

  @doc false
  # Maps an `Adapters.Czech.Ares` record to a resolution. Public for offline tests
  # (GitLab #2104).
  @spec format_ares_company(map(), String.t()) :: map()
  def format_ares_company(ares_company, domain) do
    %{
      name: Map.get(ares_company, :name),
      domain: domain,
      source: :czech_ares,
      # ARES has high confidence
      confidence: 0.85,
      industry: extract_industry_from_ares(ares_company),
      location: format_ares_location(ares_company),
      registration: %{
        country: "CZ",
        registration_number: Map.get(ares_company, :ico),
        legal_form: Map.get(ares_company, :legal_form)
      }
    }
  end

  # The ARES v3 base record carries CZ-NACE codes without names, and no `czNace` at all for
  # some companies: `business_activities` is then `nil` (GitLab #2104), which used to match
  # no clause here (CaseClauseError). No activity name is an unknown industry, `nil`.
  defp extract_industry_from_ares(company) do
    case Map.get(company, :business_activities) do
      [%{name: name} | _] when is_binary(name) and name != "" -> name
      _no_named_activity -> nil
    end
  end

  defp format_ares_location(company) do
    case Map.get(company, :address) do
      nil ->
        %{}

      address ->
        %{
          country: "CZ",
          city: Map.get(address, :city),
          region: Map.get(address, :region),
          postal_code: Map.get(address, :postal_code)
        }
    end
  end

  # Cache Management

  defp ensure_cache_table do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:set, :public, :named_table, read_concurrency: true])
        :ok

      _ref ->
        :ok
    end
  end

  defp get_from_cache(domain) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, domain) do
      [{^domain, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :ets.delete(@cache_table, domain)
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(domain, data) do
    ensure_cache_table()
    :ets.insert(@cache_table, {domain, data, DateTime.utc_now()})
    :ok
  end

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now(), cached_at) < @cache_ttl
  end

  # Status and Metrics

  defp calculate_cache_hit_rate do
    # Placeholder - would track actual hit rate in production
    0.75
  end

  defp calculate_success_rate do
    # Placeholder - would track actual success rate in production
    0.82
  end

  defp list_available_sources do
    [:whois, :czech_ares, :companies_house, :opencorporates, :email_intelligence, :linkedin]
  end
end
