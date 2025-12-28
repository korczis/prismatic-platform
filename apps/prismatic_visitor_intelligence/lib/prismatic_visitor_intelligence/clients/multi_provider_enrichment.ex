defmodule PrismaticVisitorIntelligence.Clients.MultiProviderEnrichment do
  @moduledoc """
  Multi-provider enrichment orchestrator combining PeopleDataLabs, Lusha, and Hunter.io.

  ## Features

  - Intelligent provider selection based on data needs
  - Fallback strategies for maximum coverage
  - Data fusion from multiple sources
  - Global coverage optimization
  - Cost-optimized routing
  - Quality scoring and confidence metrics
  - GDPR/CCPA compliance checking
  - Unified data model

  ## Strategy

  1. **Primary Provider Selection**: Choose best provider based on request type
  2. **Fallback Chain**: Automatic fallback to secondary providers
  3. **Data Fusion**: Merge and deduplicate data from multiple sources
  4. **Quality Scoring**: Evaluate and score enriched data
  5. **Caching**: Unified cache across all providers
  """

  use GenServer
  require Logger

  alias PrismaticVisitorIntelligence.Clients.{PeopleDataLabs, Lusha}
  alias PrismaticVisitorIntelligence.Cache

  @cache_table :multi_provider_cache
  @cache_ttl :timer.hours(72)

  defstruct [
    :providers,
    :strategy,
    :metrics,
    :cache_stats
  ]

  @type enriched_person :: %{
          # Core Identity
          id: String.t() | nil,
          full_name: String.t(),
          first_name: String.t(),
          last_name: String.t(),

          # Contact Information
          emails: [%{address: String.t(), type: String.t(), verified: boolean()}],
          phones: [%{number: String.t(), type: String.t(), verified: boolean()}],
          primary_email: String.t() | nil,
          primary_phone: String.t() | nil,

          # Professional Information
          job_title: String.t() | nil,
          seniority: String.t() | nil,
          department: String.t() | nil,
          role: String.t() | nil,
          company: map() | nil,
          experience: [map()],
          skills: [String.t()],

          # Social Profiles
          social_profiles: %{
            linkedin: String.t() | nil,
            twitter: String.t() | nil,
            github: String.t() | nil,
            facebook: String.t() | nil,
            other: [map()]
          },

          # Location
          location: map() | nil,

          # Metadata
          sources: [String.t()],
          confidence_score: float(),
          data_quality: String.t(),
          last_updated: DateTime.t(),
          enriched_at: DateTime.t()
        }

  @type enrichment_strategy :: :fastest | :most_complete | :cost_optimized | :highest_quality

  # ========== Client API ==========

  @doc """
  Starts the multi-provider enrichment orchestrator.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enrich a person using the best available provider(s).

  ## Examples

      # By email
      {:ok, person} = MultiProviderEnrichment.enrich_person(
        email: "john.doe@company.com"
      )

      # With strategy
      {:ok, person} = MultiProviderEnrichment.enrich_person(
        [email: "john.doe@company.com"],
        strategy: :most_complete
      )

      # Multiple identifiers
      {:ok, person} = MultiProviderEnrichment.enrich_person([
        email: "john.doe@company.com",
        company: "Acme Corp",
        linkedin: "linkedin.com/in/johndoe"
      ])
  """
  @spec enrich_person(keyword() | map(), keyword()) :: {:ok, enriched_person()} | {:error, term()}
  def enrich_person(params, opts \\ []) do
    strategy = opts[:strategy] || :most_complete
    GenServer.call(__MODULE__, {:enrich_person, params, strategy}, 15_000)
  end

  @doc """
  Find company employees using multiple providers.
  """
  @spec find_company_employees(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def find_company_employees(company_domain, filters \\ %{}, opts \\ []) do
    strategy = opts[:strategy] || :most_complete
    GenServer.call(__MODULE__, {:find_employees, company_domain, filters, strategy}, 20_000)
  end

  @doc """
  Discover social profiles across all providers.
  """
  @spec discover_social_profiles(String.t() | keyword()) :: {:ok, map()} | {:error, term()}
  def discover_social_profiles(email_or_params) do
    params = if is_binary(email_or_params) do
      [email: email_or_params]
    else
      email_or_params
    end

    GenServer.call(__MODULE__, {:discover_social, params}, 10_000)
  end

  @doc """
  Get decision makers using all available sources.
  """
  @spec list_potential_contacts(String.t(), keyword()) :: {:ok, [enriched_person()]} | {:error, term()}
  def list_potential_contacts(company_domain, opts \\ []) do
    GenServer.call(__MODULE__, {:list_potential_contacts, company_domain, opts}, 20_000)
  end

  @doc """
  Score and rank candidates using multi-provider data.
  """
  @spec score_candidates([keyword()], map()) :: {:ok, [map()]} | {:error, term()}
  def score_candidates(candidate_params, criteria \\ %{}) do
    GenServer.call(__MODULE__, {:score_candidates, candidate_params, criteria}, 30_000)
  end

  @doc """
  Get global coverage statistics.
  """
  @spec get_global_coverage() :: map()
  def get_global_coverage do
    GenServer.call(__MODULE__, :get_global_coverage)
  end

  @doc """
  Check data compliance for a region.
  """
  @spec check_compliance(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def check_compliance(region, data_type) do
    GenServer.call(__MODULE__, {:check_compliance, region, data_type})
  end

  # ========== Server Callbacks ==========

  @impl true
  def init(opts) do
    Logger.info("[MultiProviderEnrichment] Starting orchestrator")

    providers = %{
      people_data_labs: %{
        available: provider_available?(:people_data_labs),
        strengths: [:comprehensive_data, :skills, :experience, :us_coverage],
        cost_per_request: 0.10
      },
      lusha: %{
        available: provider_available?(:lusha),
        strengths: [:direct_contacts, :phone_numbers, :international, :real_time],
        cost_per_request: 0.15
      },
      hunter: %{
        available: provider_available?(:hunter),
        strengths: [:email_finding, :email_verification, :domain_search, :bulk],
        cost_per_request: 0.05
      }
    }

    strategy = opts[:strategy] || :most_complete

    metrics = %{
      total_enrichments: 0,
      provider_usage: %{people_data_labs: 0, lusha: 0, hunter: 0},
      fusion_success: 0,
      fallback_used: 0,
      cache_hits: 0,
      cache_misses: 0
    }

    state = %__MODULE__{
      providers: providers,
      strategy: strategy,
      metrics: metrics,
      cache_stats: %{size: 0, oldest: nil, newest: nil}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:enrich_person, params, strategy}, _from, state) do
    cache_key = build_person_cache_key(params)

    case get_from_cache(cache_key) do
      {:ok, cached} ->
        new_metrics = Map.update!(state.metrics, :cache_hits, &(&1 + 1))
        {:reply, {:ok, cached}, %{state | metrics: new_metrics}}

      {:error, :not_found} ->
        perform_multi_provider_enrichment(params, strategy, state)
    end
  end

  @impl true
  def handle_call({:find_employees, company_domain, filters, strategy}, _from, state) do
    result = aggregate_employee_data(company_domain, filters, strategy, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:discover_social, params}, _from, state) do
    result = aggregate_social_profiles(params, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:list_potential_contacts, company_domain, opts}, _from, state) do
    result = aggregate_potential_contacts(company_domain, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:score_candidates, candidate_params, criteria}, _from, state) do
    result = score_multiple_candidates(candidate_params, criteria, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_global_coverage, _from, state) do
    coverage = calculate_global_coverage(state.providers)
    {:reply, coverage, state}
  end

  @impl true
  def handle_call({:check_compliance, region, data_type}, _from, state) do
    compliance = check_region_compliance(region, data_type)
    {:reply, {:ok, compliance}, state}
  end

  # ========== Private Functions ==========

  defp perform_multi_provider_enrichment(params, strategy, state) do
    # Select providers based on strategy
    providers = select_providers(strategy, state.providers)

    # Try primary provider first
    primary_result = try_provider(List.first(providers), params)

    # If primary fails or strategy requires, try additional providers
    all_results = case {primary_result, strategy} do
      {{:ok, data}, :fastest} ->
        [data]

      {{:ok, data}, :most_complete} ->
        # Get data from all available providers
        secondary_results = providers
          |> Enum.drop(1)
          |> Enum.map(fn provider -> try_provider(provider, params) end)
          |> Enum.filter(fn
            {:ok, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {:ok, data} -> data end)

        [data | secondary_results]

      {{:error, _}, _} ->
        # Primary failed, try fallbacks
        providers
          |> Enum.drop(1)
          |> Enum.reduce_while([], fn provider, acc ->
            case try_provider(provider, params) do
              {:ok, data} -> {:halt, [data | acc]}
              _ -> {:cont, acc}
            end
          end)

      _ ->
        [elem(primary_result, 1)]
    end

    if Enum.empty?(all_results) do
      {:reply, {:error, :no_data_found}, state}
    else
      # Fuse data from multiple sources
      enriched_person = fuse_person_data(all_results)

      # Cache the result
      cache_key = build_person_cache_key(params)
      Cache.put(@cache_table, cache_key, enriched_person, ttl: @cache_ttl)

      # Update metrics
      new_metrics = state.metrics
        |> Map.update!(:total_enrichments, &(&1 + 1))
        |> Map.update!(:cache_misses, &(&1 + 1))
        |> update_provider_usage(all_results)

      {:reply, {:ok, enriched_person}, %{state | metrics: new_metrics}}
    end
  end

  defp try_provider(:people_data_labs, params) do
    case PeopleDataLabs.enrich_person(params) do
      {:ok, data} ->
        {:ok, %{provider: :people_data_labs, data: data}}
      error ->
        error
    end
  catch
    _, _ -> {:error, :provider_unavailable}
  end

  defp try_provider(:lusha, params) do
    # Convert params to Lusha format
    name = build_full_name(params)
    company = params[:company] || ""

    case Lusha.find_contact(name, company) do
      {:ok, data} ->
        {:ok, %{provider: :lusha, data: data}}
      error ->
        error
    end
  catch
    _, _ -> {:error, :provider_unavailable}
  end

  defp try_provider(:hunter, _params) do
    # Hunter.io would be implemented similarly
    {:error, {:feature_disabled, :hunter_io_provider,
      "Hunter.io integration requires API key configuration. See docs/integrations/hunter-io.md"}}
  end

  defp try_provider(_, _), do: {:error, :unknown_provider}

  defp fuse_person_data(results) do
    # Start with empty enriched person
    base = %{
      emails: [],
      phones: [],
      social_profiles: %{},
      sources: [],
      experience: [],
      skills: [],
      enriched_at: DateTime.utc_now()
    }

    # Merge data from all sources
    enriched = Enum.reduce(results, base, fn %{provider: provider, data: data}, acc ->
      acc
      |> merge_identity_data(data, provider)
      |> merge_contact_data(data, provider)
      |> merge_professional_data(data, provider)
      |> merge_social_profiles(data, provider)
      |> add_source(provider)
    end)

    # Calculate confidence and quality scores
    enriched
    |> calculate_confidence_score()
    |> assess_data_quality()
    |> select_primary_contacts()
  end

  defp merge_identity_data(acc, data, _provider) do
    acc
    |> maybe_set(:id, get_field(data, [:id]))
    |> maybe_set(:full_name, get_field(data, [:full_name]))
    |> maybe_set(:first_name, get_field(data, [:first_name]))
    |> maybe_set(:last_name, get_field(data, [:last_name]))
  end

  defp merge_contact_data(acc, data, provider) do
    # Merge emails
    new_emails = extract_emails(data, provider)
    merged_emails = merge_and_dedupe_contacts(acc.emails, new_emails, :address)

    # Merge phones
    new_phones = extract_phones(data, provider)
    merged_phones = merge_and_dedupe_contacts(acc.phones, new_phones, :number)

    acc
    |> Map.put(:emails, merged_emails)
    |> Map.put(:phones, merged_phones)
  end

  defp merge_professional_data(acc, data, _provider) do
    acc
    |> maybe_set(:job_title, get_field(data, [:job_title, :position]))
    |> maybe_set(:seniority, get_field(data, [:seniority, :job_title_levels]))
    |> maybe_set(:department, get_field(data, [:department]))
    |> maybe_set(:role, get_field(data, [:job_title_role]))
    |> maybe_set(:company, extract_company_data(data))
    |> Map.update(:experience, [], fn exp -> merge_experience(exp, data[:experience] || []) end)
    |> Map.update(:skills, [], fn skills -> merge_skills(skills, data[:skills] || []) end)
  end

  defp merge_social_profiles(acc, data, _provider) do
    profiles = acc.social_profiles || %{}

    new_profiles = %{
      linkedin: get_field(data, [:linkedin_url]) || Map.get(profiles, :linkedin, nil),
      twitter: get_field(data, [:twitter_url]) || Map.get(profiles, :twitter, nil),
      github: get_field(data, [:github_url]) || Map.get(profiles, :github, nil),
      facebook: get_field(data, [:facebook_url]) || Map.get(profiles, :facebook, nil),
      other: merge_other_profiles(profiles[:other] || [], data[:social_profiles] || %{})
    }

    Map.put(acc, :social_profiles, new_profiles)
  end

  defp extract_emails(data, provider) do
    emails = []

    # Add primary email
    emails = if email = get_field(data, [:email]) do
      [%{
        address: email,
        type: "primary",
        verified: get_field(data, [:email_verified]) || false,
        source: provider
      } | emails]
    else
      emails
    end

    # Add additional emails
    additional = get_field(data, [:emails]) || []
    additional_emails = Enum.map(additional, fn email ->
      %{
        address: if(is_binary(email), do: email, else: email["address"]),
        type: "secondary",
        verified: false,
        source: provider
      }
    end)

    emails ++ additional_emails
  end

  defp extract_phones(data, provider) do
    phones = []

    # Add primary phone
    phones = if phone = get_field(data, [:phone, :phone_number]) do
      [%{
        number: phone,
        type: get_field(data, [:phone_type]) || "unknown",
        verified: get_field(data, [:phone_verified]) || false,
        source: provider
      } | phones]
    else
      phones
    end

    # Add direct phone
    phones = if direct = get_field(data, [:direct_phone]) do
      [%{
        number: direct,
        type: "direct",
        verified: true,
        source: provider
      } | phones]
    else
      phones
    end

    # Add mobile phone
    phones = if mobile = get_field(data, [:mobile_phone]) do
      [%{
        number: mobile,
        type: "mobile",
        verified: false,
        source: provider
      } | phones]
    else
      phones
    end

    # Add additional phones
    additional = get_field(data, [:phones, :phone_numbers]) || []
    additional_phones = Enum.map(additional, fn phone ->
      %{
        number: if(is_binary(phone), do: phone, else: phone["number"]),
        type: "other",
        verified: false,
        source: provider
      }
    end)

    phones ++ additional_phones
  end

  defp extract_company_data(data) do
    company = get_field(data, [:company])

    cond do
      is_map(company) ->
        company

      true ->
        %{
          name: get_field(data, [:job_company_name]),
          website: get_field(data, [:job_company_website]),
          domain: get_field(data, [:job_company_domain]),
          size: get_field(data, [:job_company_size]),
          industry: get_field(data, [:job_company_industry])
        }
        |> Enum.reject(fn {_, v} -> is_nil(v) end)
        |> Map.new()
    end
  end

  defp merge_and_dedupe_contacts(existing, new, key) do
    all_contacts = existing ++ new

    all_contacts
    |> Enum.group_by(&Map.get(&1, key))
    |> Enum.map(fn {_, duplicates} ->
      # Merge duplicates, preferring verified data
      Enum.reduce(duplicates, fn contact, acc ->
        if Map.get(contact, :verified, nil) && !Map.get(acc, :verified, nil) do
          contact
        else
          acc
        end
      end)
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp merge_experience(existing, new) do
    # Simple concatenation for now - could be enhanced with deduplication
    existing ++ new
  end

  defp merge_skills(existing, new) do
    (existing ++ new)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp merge_other_profiles(existing, new_profiles) when is_map(new_profiles) do
    new_list = Enum.map(new_profiles, fn {network, data} ->
      %{network: to_string(network), data: data}
    end)

    existing ++ new_list
  end
  defp merge_other_profiles(existing, _), do: existing

  defp calculate_confidence_score(person) do
    factors = [
      sources_count: length(Map.get(person, :sources, [])),
      has_verified_email: Enum.any?(Map.get(person, :emails, []), fn email -> Map.get(email, :verified, nil) end),
      has_verified_phone: Enum.any?(Map.get(person, :phones, []), fn phone -> Map.get(phone, :verified, nil) end),
      has_linkedin: !is_nil(get_in(person, [:social_profiles, :linkedin])),
      has_job_info: !is_nil(Map.get(person, :job_title, nil)),
      has_company: !is_nil(Map.get(person, :company, nil))
    ]

    score = Enum.reduce(factors, 0, fn
      {:sources_count, n}, acc when n > 2 -> acc + 0.3
      {:sources_count, n}, acc when n > 1 -> acc + 0.2
      {:sources_count, _}, acc -> acc + 0.1
      {_, true}, acc -> acc + 0.1
      _, acc -> acc
    end)

    Map.put(person, :confidence_score, min(score, 1.0))
  end

  defp assess_data_quality(person) do
    completeness = calculate_completeness(person)

    quality = cond do
      completeness > 0.8 -> "excellent"
      completeness > 0.6 -> "good"
      completeness > 0.4 -> "fair"
      true -> "poor"
    end

    Map.put(person, :data_quality, quality)
  end

  defp calculate_completeness(person) do
    fields = [
      Map.get(person, :full_name, nil),
      Map.get(person, :primary_email, nil),
      Map.get(person, :primary_phone, nil),
      Map.get(person, :job_title, nil),
      Map.get(person, :company, nil),
      Map.get(person, :location, nil),
      get_in(person, [:social_profiles, :linkedin])
    ]

    filled = Enum.count(fields, &(!is_nil(&1)))
    filled / length(fields)
  end

  defp select_primary_contacts(person) do
    primary_email = Map.get(person, :emails, nil)
      |> Enum.filter(fn email -> Map.get(email, :verified, nil) end)
      |> List.first()
      |> Kernel.||(List.first(Map.get(person, :emails, nil)))

    primary_phone = Map.get(person, :phones, nil)
      |> Enum.filter(fn phone -> Map.get(phone, :type, nil) == "direct" end)
      |> List.first()
      |> Kernel.||(List.first(Map.get(person, :phones, nil)))

    person
    |> Map.put(:primary_email, primary_email && Map.get(primary_email, :address, nil))
    |> Map.put(:primary_phone, primary_phone && Map.get(primary_phone, :number, nil))
  end

  defp select_providers(strategy, available_providers) do
    providers = available_providers
      |> Enum.filter(fn {_, config} -> config.available end)
      |> Enum.map(fn {name, _} -> name end)

    case strategy do
      :fastest ->
        # Use Hunter first (cheapest and fastest)
        [:hunter, :people_data_labs, :lusha]

      :most_complete ->
        # Use all providers for maximum data
        [:people_data_labs, :lusha, :hunter]

      :cost_optimized ->
        # Start with cheapest
        [:hunter, :people_data_labs, :lusha]

      :highest_quality ->
        # Start with most reliable
        [:lusha, :people_data_labs, :hunter]

      _ ->
        [:people_data_labs, :lusha, :hunter]
    end
    |> Enum.filter(fn provider -> Enum.member?(providers, provider) end)
  end

  defp aggregate_employee_data(company_domain, filters, strategy, state) do
    providers = select_providers(strategy, state.providers)

    # Try to get employee data from each provider
    all_employees = providers
      |> Enum.flat_map(fn
        :people_data_labs ->
          case PeopleDataLabs.search_employees(company_domain, filters) do
            {:ok, %{employees: employees}} -> employees
            _ -> []
          end

        :lusha ->
          case Lusha.get_company_employees(company_domain, department: Map.get(filters, :department, nil)) do
            {:ok, %{contacts: contacts}} -> contacts
            _ -> []
          end

        _ ->
          []
      end)

    # Deduplicate and merge employee data
    unique_employees = deduplicate_employees(all_employees)

    # Analyze the aggregated data
    result = %{
      company: company_domain,
      total_count: length(unique_employees),
      employees: unique_employees,
      departments: analyze_departments(unique_employees),
      seniority_distribution: analyze_seniority(unique_employees),
      sources_used: providers
    }

    {:ok, result}
  end

  defp aggregate_social_profiles(params, state) do
    providers = [:people_data_labs, :lusha]
      |> Enum.filter(fn p -> state.providers[p][:available] end)

    all_profiles = providers
      |> Enum.reduce(%{}, fn provider, acc ->
        profiles = case provider do
          :people_data_labs ->
            case PeopleDataLabs.find_social_profiles(params) do
              {:ok, %{profiles: profiles}} -> profiles
              _ -> %{}
            end

          :lusha ->
            # Lusha returns profiles in contact data
            %{}

          _ ->
            %{}
        end

        Map.merge(acc, profiles, fn _, v1, v2 -> v1 || v2 end)
      end)

    {:ok, %{
      profiles: all_profiles,
      sources: providers,
      completeness: calculate_profile_completeness(all_profiles)
    }}
  end

  defp aggregate_potential_contacts(company_domain, opts, state) do
    providers = select_providers(:most_complete, state.providers)

    all_decision_makers = providers
      |> Enum.flat_map(fn
        :people_data_labs ->
          case PeopleDataLabs.list_potential_contacts(company_domain, opts) do
            {:ok, dms} -> dms
            _ -> []
          end

        :lusha ->
          case Lusha.find_decision_makers(company_domain, opts) do
            {:ok, dms} -> dms
            _ -> []
          end

        _ ->
          []
      end)

    # Deduplicate and rank
    unique_dms = deduplicate_employees(all_decision_makers)
      |> Enum.sort_by(&decision_maker_importance/1, :desc)
      |> Enum.take(opts[:limit] || 20)

    {:ok, unique_dms}
  end

  defp score_multiple_candidates(candidate_params, criteria, state) do
    # Enrich all candidates first
    enriched_candidates = candidate_params
      |> Enum.map(fn params ->
        case perform_multi_provider_enrichment(params, :most_complete, state) do
          {:reply, {:ok, person}, _} -> person
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    # Score each candidate
    scored = enriched_candidates
      |> Enum.map(fn candidate ->
        pdl_score = if Map.get(candidate, :sources, nil) && :people_data_labs in Map.get(candidate, :sources, nil) do
          PeopleDataLabs.score_candidate(candidate, criteria)
        else
          0.5
        end

        lusha_score = if Map.get(candidate, :sources, nil) && :lusha in Map.get(candidate, :sources, nil) do
          Lusha.score_lead(candidate, criteria)
        else
          0.5
        end

        # Average scores from available sources
        final_score = (pdl_score + lusha_score) / 2

        Map.put(candidate, :score, final_score)
      end)
      |> Enum.sort_by(& &1.score, :desc)

    {:ok, scored}
  end

  defp deduplicate_employees(employees) do
    employees
    |> Enum.group_by(fn emp ->
      # Group by email or name+company
      Map.get(emp, :email, emp[:primary_email] || "#{Map.get(emp, :full_name, nil)}:#{get_in(emp, [:company, :name])}")
    end)
    |> Enum.map(fn {_, duplicates} ->
      # Merge duplicate records, keeping most complete
      Enum.reduce(duplicates, fn emp, acc ->
        if data_completeness(emp) > data_completeness(acc) do
          emp
        else
          acc
        end
      end)
    end)
  end

  defp data_completeness(record) do
    fields = Map.keys(record)
    non_nil_fields = Enum.count(fields, fn key -> !is_nil(record[key]) end)
    non_nil_fields / length(fields)
  end

  defp analyze_departments(employees) do
    employees
    |> Enum.group_by(fn employee -> Map.get(employee, :department, nil) end)
    |> Enum.map(fn {dept, emps} -> {dept || "unknown", length(emps)} end)
    |> Map.new()
  end

  defp analyze_seniority(employees) do
    employees
    |> Enum.map(fn employee -> Map.get(employee, :seniority, nil) end)
    |> Enum.reject(&is_nil/1)
    |> Enum.frequencies()
  end

  defp calculate_profile_completeness(profiles) do
    networks = [:linkedin, :twitter, :github, :facebook]
    filled = Enum.count(networks, fn network -> profiles[network] end)
    filled / length(networks)
  end

  defp decision_maker_importance(person) do
    seniority_scores = %{
      "cxo" => 10, "c_suite" => 10, "owner" => 9, "founder" => 9,
      "partner" => 8, "vp" => 7, "director" => 6, "head" => 5
    }

    base_score = seniority_scores[String.downcase(Map.get(person, :seniority, ""))] || 0

    # Bonus for verified contact info
    verified_bonus = if Enum.any?(Map.get(person, :emails, []), fn email -> Map.get(email, :verified, nil) end) do
      1
    else
      0
    end

    base_score + verified_bonus
  end

  defp calculate_global_coverage(providers) do
    %{
      total_providers: Enum.count(providers, fn {_, config} -> config.available end),
      coverage_regions: %{
        north_america: [:people_data_labs, :lusha, :hunter],
        europe: [:lusha, :hunter],
        asia_pacific: [:lusha],
        latin_america: [:lusha],
        middle_east: [:lusha],
        africa: [:lusha]
      },
      data_points: %{
        emails: [:people_data_labs, :lusha, :hunter],
        phones: [:lusha, :people_data_labs],
        social_profiles: [:people_data_labs, :lusha],
        job_history: [:people_data_labs],
        skills: [:people_data_labs],
        direct_dials: [:lusha]
      },
      estimated_records: %{
        people_data_labs: "3B+ people",
        lusha: "100M+ contacts",
        hunter: "200M+ email addresses"
      }
    }
  end

  defp check_region_compliance(region, data_type) do
    compliance_map = %{
      "europe" => %{
        gdpr: true,
        requires_consent: data_type in ["email", "phone"],
        retention_limit: "36 months",
        right_to_deletion: true
      },
      "california" => %{
        ccpa: true,
        requires_opt_out: true,
        data_sale_prohibited: data_type == "personal",
        right_to_know: true
      },
      "canada" => %{
        pipeda: true,
        requires_consent: true,
        retention_justified: true
      }
    }

    compliance_map[String.downcase(region)] || %{
      restrictions: "none",
      guidelines: "Follow general privacy best practices"
    }
  end

  defp provider_available?(provider) do
    case provider do
      :people_data_labs ->
        !is_nil(System.get_env("PEOPLE_DATA_LABS_API_KEY"))

      :lusha ->
        !is_nil(System.get_env("LUSHA_API_KEY"))

      :hunter ->
        !is_nil(System.get_env("HUNTER_API_KEY"))

      _ ->
        false
    end
  end

  defp build_full_name(params) do
    cond do
      params[:full_name] -> params[:full_name]
      params[:first_name] && params[:last_name] -> "#{params[:first_name]} #{params[:last_name]}"
      params[:name] -> params[:name]
      true -> ""
    end
  end

  defp get_field(data, keys) when is_list(keys) do
    Enum.find_value(keys, fn key ->
      get_field(data, key)
    end)
  end
  defp get_field(data, key) when is_atom(key) and is_map(data) do
    data[key] || data[to_string(key)]
  end
  defp get_field(_, _), do: nil

  defp maybe_set(map, _key, nil), do: map
  defp maybe_set(map, _key, value) when value == "", do: map
  defp maybe_set(map, _key, []), do: map
  defp maybe_set(map, key, value), do: Map.put(map, key, value)

  defp add_source(person, provider) do
    sources = (Map.get(person, :sources, []) ++ [provider])
    Map.put(person, :sources, Enum.uniq(sources))
  end

  defp update_provider_usage(metrics, results) do
    Enum.reduce(results, metrics, fn %{provider: provider}, acc ->
      update_in(acc, [:provider_usage, provider], &((&1 || 0) + 1))
    end)
  end

  defp build_person_cache_key(params) do
    params_map = Enum.into(params, %{})
    hash = :erlang.phash2(params_map)
    "multi:person:#{hash}"
  end

  defp get_from_cache(cache_key) do
    Cache.get(@cache_table, cache_key)
  end
end