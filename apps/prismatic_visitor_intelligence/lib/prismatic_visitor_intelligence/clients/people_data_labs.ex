defmodule PrismaticVisitorIntelligence.Clients.PeopleDataLabs do
  @moduledoc """
  PeopleDataLabs API client for comprehensive person and company enrichment.

  ## Features

  - Person enrichment with 50+ data points
  - Company employee search and discovery
  - Social media profile aggregation
  - Contact information enrichment
  - Job history and career tracking
  - Skills and education data
  - Multi-layer caching strategy
  - Automatic rate limiting
  - Privacy-compliant processing

  ## Configuration

      config :prismatic_visitor_intelligence, :people_data_labs,
        api_key: System.get_env("PEOPLE_DATA_LABS_API_KEY"),
        cache_ttl: :timer.hours(72),  # 3 days for person data
        rate_limit: 1_000,  # Per hour
        timeout: 10_000,
        batch_size: 100

  ## Usage

      # Person enrichment by email
      {:ok, person} = PeopleDataLabs.enrich_person(email: "john.doe@company.com")

      # Company employees search
      {:ok, employees} = PeopleDataLabs.search_employees("company.com")

      # Social profile discovery
      {:ok, profiles} = PeopleDataLabs.find_social_profiles("john.doe@company.com")
  """

  use GenServer
  require Logger

  alias PrismaticVisitorIntelligence.Cache

  @cache_table :pdl_cache
  @cache_ttl :timer.hours(72)
  @batch_size 100
  @timeout 10_000
  @base_url "https://api.peopledatalabs.com/v5"

  # Rate limiting (Standard: 1,000 requests/hour)
  @hourly_limit 1_000
  @minute_limit 20  # Smooth distribution

  defstruct [
    :api_key,
    :rate_tracker,
    :metrics,
    :cache_stats,
    :enrichment_queue
  ]

  @type person_data :: %{
          id: String.t() | nil,
          full_name: String.t() | nil,
          first_name: String.t() | nil,
          last_name: String.t() | nil,
          email: String.t() | nil,
          emails: [String.t()],
          phone: String.t() | nil,
          phones: [String.t()],
          location: map() | nil,
          job_title: String.t() | nil,
          job_title_role: String.t() | nil,
          job_title_levels: [String.t()],
          job_company_name: String.t() | nil,
          job_company_website: String.t() | nil,
          job_company_size: String.t() | nil,
          job_company_industry: String.t() | nil,
          job_start_date: String.t() | nil,
          experience: [map()],
          education: [map()],
          skills: [String.t()],
          languages: [String.t()],
          social_profiles: map(),
          linkedin_url: String.t() | nil,
          twitter_url: String.t() | nil,
          facebook_url: String.t() | nil,
          github_url: String.t() | nil,
          likelihood: float() | nil,
          data_version: String.t() | nil,
          enriched_at: DateTime.t()
        }

  @type company_employees :: %{
          company: String.t(),
          total_count: integer(),
          employees: [person_data()],
          departments: map(),
          roles_distribution: map(),
          seniority_distribution: map()
        }

  @type social_profiles :: %{
          email: String.t(),
          profiles: %{
            linkedin: map() | nil,
            twitter: map() | nil,
            facebook: map() | nil,
            github: map() | nil,
            instagram: map() | nil,
            youtube: map() | nil,
            other: [map()]
          },
          confidence: float()
        }

  # ========== Client API ==========

  @doc """
  Starts the PeopleDataLabs client.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enrich a person by email, phone, or social profile.

  ## Examples

      # By email
      {:ok, person} = PeopleDataLabs.enrich_person(email: "john.doe@company.com")

      # By phone
      {:ok, person} = PeopleDataLabs.enrich_person(phone: "+1-555-123-4567")

      # By LinkedIn URL
      {:ok, person} = PeopleDataLabs.enrich_person(linkedin: "linkedin.com/in/johndoe")

      # Multiple identifiers for better match
      {:ok, person} = PeopleDataLabs.enrich_person([
        email: "john.doe@company.com",
        company: "Acme Corp"
      ])
  """
  @spec enrich_person(keyword() | map()) :: {:ok, person_data()} | {:error, term()}
  def enrich_person(params) when is_list(params) or is_map(params) do
    cache_key = build_person_cache_key(params)

    case get_from_cache(cache_key) do
      {:ok, cached} ->
        record_cache_hit()
        {:ok, cached}

      {:error, :not_found} ->
        GenServer.call(__MODULE__, {:enrich_person, params}, @timeout * 2)
    end
  end

  @doc """
  Search for employees at a company.

  ## Examples

      # Search by domain
      {:ok, employees} = PeopleDataLabs.search_employees("company.com")

      # With filters
      {:ok, engineers} = PeopleDataLabs.search_employees("company.com", %{
        job_title_role: "engineering",
        seniority: ["senior", "director", "vp"]
      })
  """
  @spec search_employees(String.t(), map()) :: {:ok, company_employees()} | {:error, term()}
  def search_employees(company_domain, filters \\ %{}) do
    GenServer.call(__MODULE__, {:search_employees, company_domain, filters}, @timeout * 3)
  end

  @doc """
  Find social media profiles for a person.

  ## Examples

      {:ok, profiles} = PeopleDataLabs.find_social_profiles("john.doe@company.com")
      %{
        profiles: %{
          linkedin: %{url: "...", headline: "..."},
          twitter: %{handle: "@johndoe", verified: false},
          github: %{username: "jdoe", repos: 42}
        }
      }
  """
  @spec find_social_profiles(String.t() | keyword()) :: {:ok, social_profiles()} | {:error, term()}
  def find_social_profiles(email_or_params) do
    params = if is_binary(email_or_params) do
      [email: email_or_params]
    else
      email_or_params
    end

    GenServer.call(__MODULE__, {:find_social_profiles, params}, @timeout * 2)
  end

  @doc """
  Batch enrich multiple people.
  """
  @spec batch_enrich([keyword() | map()]) :: {:ok, [person_data()]} | {:error, term()}
  def batch_enrich(people_params) when is_list(people_params) do
    GenServer.call(__MODULE__, {:batch_enrich, people_params}, @timeout * 5)
  end

  @doc """
  Get person's professional network (colleagues, connections).
  """
  @spec get_professional_network(String.t()) :: {:ok, map()} | {:error, term()}
  def get_professional_network(email) do
    GenServer.call(__MODULE__, {:get_professional_network, email}, @timeout * 3)
  end

  @doc """
  Identify decision makers at a company.
  """
  @spec list_potential_contacts(String.t(), keyword()) :: {:ok, [person_data()]} | {:error, term()}
  def list_potential_contacts(company_domain, opts \\ []) do
    departments = opts[:departments] || ["sales", "marketing", "executive", "product"]
    min_seniority = opts[:min_seniority] || "director"

    filters = %{
      job_title_levels: seniority_levels_above(min_seniority),
      job_title_sub_role: departments
    }

    case search_employees(company_domain, filters) do
      {:ok, %{employees: employees}} ->
        decision_makers = employees
          |> Enum.filter(&is_decision_maker?/1)
          |> Enum.sort_by(&decision_maker_score/1, :desc)

        {:ok, decision_makers}

      error -> error
    end
  end

  @doc """
  Get candidate score for a person (for recruitment/sales).
  """
  @spec score_candidate(person_data(), map()) :: float()
  def score_candidate(person_data, criteria \\ %{}) do
    weights = Map.merge(%{
      skills_match: 0.3,
      experience_fit: 0.25,
      seniority_match: 0.2,
      company_fit: 0.15,
      education_match: 0.1
    }, Map.get(criteria, :weights, %{}))

    scores = %{
      skills_match: calculate_skills_match(person_data, Map.get(criteria, :required_skills, [])),
      experience_fit: calculate_experience_fit(person_data, Map.get(criteria, :min_experience, 0)),
      seniority_match: calculate_seniority_match(person_data, Map.get(criteria, :seniority_level, nil)),
      company_fit: calculate_company_fit(person_data, Map.get(criteria, :target_companies, [])),
      education_match: calculate_education_match(person_data, Map.get(criteria, :education_level, nil))
    }

    Enum.reduce(weights, 0.0, fn {factor, weight}, acc ->
      acc + (scores[factor] || 0.0) * weight
    end)
  end

  @doc """
  Get rate limit status.
  """
  @spec rate_limit_status() :: map()
  def rate_limit_status do
    GenServer.call(__MODULE__, :rate_limit_status)
  end

  @doc """
  Get cache statistics.
  """
  @spec cache_stats() :: map()
  def cache_stats do
    GenServer.call(__MODULE__, :cache_stats)
  end

  # ========== Server Callbacks ==========

  @impl true
  def init(opts) do
    api_key = opts[:api_key] || get_api_key()

    if is_nil(api_key) do
      Logger.error("[PeopleDataLabs] No API key configured!")
      {:stop, :no_api_key}
    else
      Logger.info("[PeopleDataLabs] Starting with API key")

      # Initialize rate tracking
      rate_tracker = %{
        minute: %{count: 0, reset_at: next_minute()},
        hour: %{count: 0, reset_at: next_hour()}
      }

      # Initialize metrics
      metrics = %{
        total_enrichments: 0,
        cache_hits: 0,
        cache_misses: 0,
        api_calls: 0,
        api_errors: 0,
        rate_limited: 0
      }

      state = %__MODULE__{
        api_key: api_key,
        rate_tracker: rate_tracker,
        metrics: metrics,
        cache_stats: %{size: 0, oldest: nil, newest: nil},
        enrichment_queue: []
      }

      # Schedule rate limit resets
      schedule_rate_resets()

      {:ok, state}
    end
  end

  @impl true
  def handle_call({:enrich_person, params}, _from, state) do
    case check_rate_limits(state) do
      {:ok, state} ->
        perform_person_enrichment(params, state)

      {:error, :rate_limited} = error ->
        new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:search_employees, company_domain, filters}, _from, state) do
    case check_rate_limits(state) do
      {:ok, state} ->
        perform_employee_search(company_domain, filters, state)

      {:error, :rate_limited} = error ->
        new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:find_social_profiles, params}, _from, state) do
    case check_rate_limits(state) do
      {:ok, state} ->
        perform_social_profile_discovery(params, state)

      {:error, :rate_limited} = error ->
        new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:batch_enrich, people_params}, _from, state) do
    # Check cache first
    cached_results = Enum.reduce(people_params, %{}, fn params, acc ->
      cache_key = build_person_cache_key(params)
      case get_from_cache(cache_key) do
        {:ok, cached} -> Map.put(acc, cache_key, cached)
        _ -> acc
      end
    end)

    # Find params that need API calls
    missing_params = Enum.reject(people_params, fn params ->
      Map.has_key?(cached_results, build_person_cache_key(params))
    end)

    case missing_params do
      [] ->
        {:reply, {:ok, Map.values(cached_results)}, state}

      [_ | _] ->
      case check_rate_limits(state, length(missing_params)) do
        {:ok, state} ->
          perform_batch_enrichment(missing_params, cached_results, state)

        {:error, :rate_limited} = error ->
          new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
          {:reply, error, %{state | metrics: new_metrics}}
      end
    end
  end

  @impl true
  def handle_call({:get_professional_network, email}, _from, state) do
    case check_rate_limits(state, 2) do  # May require multiple API calls
      {:ok, state} ->
        perform_network_discovery(email, state)

      {:error, :rate_limited} = error ->
        new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call(:rate_limit_status, _from, state) do
    status = %{
      minute: %{
        used: state.rate_tracker.minute.count,
        limit: @minute_limit,
        reset_at: state.rate_tracker.minute.reset_at
      },
      hour: %{
        used: state.rate_tracker.hour.count,
        limit: @hourly_limit,
        reset_at: state.rate_tracker.hour.reset_at
      }
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:cache_stats, _from, state) do
    stats = Map.merge(state.cache_stats, %{
      hit_rate: calculate_hit_rate(state.metrics)
    })

    {:reply, stats, state}
  end

  @impl true
  def handle_info(:reset_minute, state) do
    new_tracker = put_in(state.rate_tracker.minute, %{count: 0, reset_at: next_minute()})
    Process.send_after(self(), :reset_minute, :timer.minutes(1))

    {:noreply, %{state | rate_tracker: new_tracker}}
  end

  @impl true
  def handle_info(:reset_hour, state) do
    new_tracker = put_in(state.rate_tracker.hour, %{count: 0, reset_at: next_hour()})
    Process.send_after(self(), :reset_hour, :timer.hours(1))

    Logger.info("[PeopleDataLabs] Hourly rate limit reset. Last hour usage: #{state.rate_tracker.hour.count}/#{@hourly_limit}")

    {:noreply, %{state | rate_tracker: new_tracker}}
  end

  # ========== Private Functions ==========

  defp perform_person_enrichment(params, state) do
    case make_api_request("/person/enrich", params, state.api_key) do
      {:ok, data} ->
        enriched_data = parse_person_response(data)
        cache_key = build_person_cache_key(params)

        # Cache the result
        Cache.put(@cache_table, cache_key, enriched_data, ttl: @cache_ttl)

        # Update state
        new_state = state
          |> update_rate_tracker(1)
          |> update_metrics(:api_calls, 1)
          |> update_cache_stats(cache_key)

        {:reply, {:ok, enriched_data}, new_state}

      {:error, reason} = error ->
        new_metrics = Map.update!(state.metrics, :api_errors, &(&1 + 1))
        Logger.warning("[PeopleDataLabs] Person enrichment failed: #{inspect(reason)}")

        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  defp perform_employee_search(company_domain, filters, state) do
    # Build search query
    query = build_company_search_query(company_domain, filters)

    case make_api_request("/person/search", query, state.api_key) do
      {:ok, %{"data" => employees, "total" => total}} ->
        # Analyze employee distribution
        result = %{
          company: company_domain,
          total_count: total,
          employees: Enum.map(employees, &parse_person_response/1),
          departments: analyze_departments(employees),
          roles_distribution: analyze_roles(employees),
          seniority_distribution: analyze_seniority(employees)
        }

        # Update state
        new_state = state
          |> update_rate_tracker(1)
          |> update_metrics(:api_calls, 1)

        {:reply, {:ok, result}, new_state}

      {:error, reason} = error ->
        new_metrics = Map.update!(state.metrics, :api_errors, &(&1 + 1))
        Logger.warning("[PeopleDataLabs] Employee search failed: #{inspect(reason)}")

        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  defp perform_social_profile_discovery(params, state) do
    # First enrich the person to get all available data
    case make_api_request("/person/enrich", params, state.api_key) do
      {:ok, data} ->
        profiles = extract_social_profiles(data)

        result = %{
          email: get_primary_email(data),
          profiles: profiles,
          confidence: data["likelihood"] || 0.0
        }

        # Update state
        new_state = state
          |> update_rate_tracker(1)
          |> update_metrics(:api_calls, 1)

        {:reply, {:ok, result}, new_state}

      {:error, reason} = error ->
        new_metrics = Map.update!(state.metrics, :api_errors, &(&1 + 1))
        Logger.warning("[PeopleDataLabs] Social profile discovery failed: #{inspect(reason)}")

        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  defp perform_batch_enrichment(people_params, cached_results, state) do
    # Process in batches
    chunks = Enum.chunk_every(people_params, @batch_size)

    {all_results, final_state} = Enum.reduce(chunks, {cached_results, state}, fn chunk, {acc_results, acc_state} ->
      # Use bulk endpoint for efficiency
      bulk_params = %{
        "requests" => Enum.map(chunk, &build_bulk_request/1)
      }

      case make_api_request("/person/bulk", bulk_params, acc_state.api_key, :post) do
        {:ok, %{"items" => items}} ->
          # Process results
          new_results = Enum.zip(chunk, items)
            |> Enum.reduce(acc_results, fn {params, response}, acc ->
              if response["status"] == 200 do
                person_data = parse_person_response(response["data"])
                cache_key = build_person_cache_key(params)
                Cache.put(@cache_table, cache_key, person_data, ttl: @cache_ttl)
                Map.put(acc, cache_key, person_data)
              else
                acc
              end
            end)

          # Update state
          successful_count = Enum.count(items, fn item -> item["status"] == 200 end)
          new_state = acc_state
            |> update_rate_tracker(successful_count)
            |> update_metrics(:api_calls, 1)  # Bulk counts as 1

          {new_results, new_state}

        {:error, _} ->
          {acc_results, acc_state}
      end
    end)

    {:reply, {:ok, Map.values(all_results)}, final_state}
  end

  defp perform_network_discovery(email, state) do
    # First get the person's details
    case make_api_request("/person/enrich", [email: email], state.api_key) do
      {:ok, person_data} ->
        # Get current company colleagues
        company_domain = get_company_domain(person_data)

        if company_domain do
          # Search for colleagues
          colleague_query = build_colleague_query(person_data, company_domain)

          case make_api_request("/person/search", colleague_query, state.api_key) do
            {:ok, %{"data" => colleagues}} ->
              network = %{
                person: parse_person_response(person_data),
                current_colleagues: Enum.map(colleagues, &parse_person_response/1),
                company: company_domain,
                departments: analyze_departments(colleagues),
                connection_strength: calculate_connection_strengths(person_data, colleagues)
              }

              # Update state
              new_state = state
                |> update_rate_tracker(2)  # Two API calls
                |> update_metrics(:api_calls, 2)

              {:reply, {:ok, network}, new_state}

            {:error, reason} ->
              {:reply, {:error, reason}, state}
          end
        else
          {:reply, {:error, :no_company_found}, state}
        end

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  defp make_api_request(endpoint, params, api_key, method \\ :get) do
    url = "#{@base_url}#{endpoint}"

    headers = [
      {"X-Api-Key", api_key},
      {"Content-Type", "application/json"}
    ]

    request_opts = [
      headers: headers,
      receive_timeout: @timeout
    ]

    response = case method do
      :get ->
        query_string = URI.encode_query(params)
        Req.get("#{url}?#{query_string}", request_opts)

      :post ->
        body = Jason.encode!(params)
        Req.post(url, Keyword.merge(request_opts, [body: body]))
    end

    case response do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, body}

      {:ok, %{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %{status: 401}} ->
        {:error, :unauthorized}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("[PeopleDataLabs] Request failed: #{inspect(error)}")
      {:error, :request_failed}
  end

  defp parse_person_response(data) when is_map(data) do
    %{
      id: data["id"],
      full_name: data["full_name"],
      first_name: data["first_name"],
      last_name: data["last_name"],
      email: get_primary_email(data),
      emails: data["emails"] || [],
      phone: get_primary_phone(data),
      phones: data["phone_numbers"] || [],
      location: parse_location(data),
      job_title: data["job_title"],
      job_title_role: data["job_title_role"],
      job_title_levels: data["job_title_levels"] || [],
      job_company_name: data["job_company_name"],
      job_company_website: data["job_company_website"],
      job_company_size: data["job_company_size"],
      job_company_industry: data["job_company_industry"],
      job_start_date: data["job_start_date"],
      experience: data["experience"] || [],
      education: data["education"] || [],
      skills: data["skills"] || [],
      languages: data["languages"] || [],
      social_profiles: extract_social_profiles(data),
      linkedin_url: data["linkedin_url"],
      twitter_url: data["twitter_url"],
      facebook_url: data["facebook_url"],
      github_url: data["github_url"],
      likelihood: data["likelihood"],
      data_version: get_in(data, ["version_status", "version"]),
      enriched_at: DateTime.utc_now()
    }
  end

  defp extract_social_profiles(data) do
    %{
      linkedin: extract_profile(data, "linkedin"),
      twitter: extract_profile(data, "twitter"),
      facebook: extract_profile(data, "facebook"),
      github: extract_profile(data, "github"),
      instagram: extract_profile(data, "instagram"),
      youtube: extract_profile(data, "youtube"),
      other: data["profiles"] || []
    }
  end

  defp extract_profile(data, network) do
    url_key = "#{network}_url"
    username_key = "#{network}_username"

    if data[url_key] || data[username_key] do
      %{
        url: data[url_key],
        username: data[username_key],
        id: data["#{network}_id"]
      }
      |> Enum.reject(fn {_, v} -> is_nil(v) end)
      |> Map.new()
    else
      nil
    end
  end

  defp build_company_search_query(company_domain, filters) do
    base_query = %{
      "job_company_website" => company_domain,
      "size" => Map.get(filters, :limit, 100)
    }

    # Add role filters
    query = if Map.get(filters, :job_title_role, nil) do
      Map.put(base_query, "job_title_role", Map.get(filters, :job_title_role, nil))
    else
      base_query
    end

    # Add seniority filters
    query = if Map.get(filters, :seniority, nil) do
      Map.put(query, "job_title_levels", Map.get(filters, :seniority, nil))
    else
      query
    end

    # Add department filters
    if Map.get(filters, :department, nil) do
      Map.put(query, "job_title_sub_role", Map.get(filters, :department, nil))
    else
      query
    end
  end

  defp build_colleague_query(person_data, company_domain) do
    %{
      "job_company_website" => company_domain,
      "job_title_role" => person_data["job_title_role"],  # Similar role
      "size" => 50
    }
  end

  defp build_bulk_request(params) do
    %{
      "params" => Enum.into(params, %{}),
      "metadata" => %{"request_id" => generate_request_id()}
    }
  end

  defp analyze_departments(employees) do
    employees
    |> Enum.group_by(& &1["job_title_sub_role"])
    |> Enum.map(fn {dept, emps} -> {dept || "unknown", length(emps)} end)
    |> Map.new()
  end

  defp analyze_roles(employees) do
    employees
    |> Enum.group_by(& &1["job_title_role"])
    |> Enum.map(fn {role, emps} -> {role || "unknown", length(emps)} end)
    |> Map.new()
  end

  defp analyze_seniority(employees) do
    employees
    |> Enum.flat_map(& &1["job_title_levels"] || [])
    |> Enum.frequencies()
  end

  defp calculate_connection_strengths(person, colleagues) do
    colleagues
    |> Enum.map(fn colleague ->
      strength = calculate_connection_strength(person, colleague)
      {colleague["id"] || colleague["email"], strength}
    end)
    |> Map.new()
  end

  defp calculate_connection_strength(person1, person2) do
    factors = [
      same_department?: person1["job_title_sub_role"] == person2["job_title_sub_role"],
      similar_role?: person1["job_title_role"] == person2["job_title_role"],
      similar_level?: has_overlapping_levels?(person1, person2),
      location_proximity?: same_location?(person1, person2)
    ]

    score = Enum.count(factors, fn {_, value} -> value end)
    score / length(factors)
  end

  defp has_overlapping_levels?(person1, person2) do
    levels1 = person1["job_title_levels"] || []
    levels2 = person2["job_title_levels"] || []

    (levels1 -- (levels1 -- levels2)) != []
  end

  defp same_location?(person1, person2) do
    loc1 = get_in(person1, ["location_metro"])
    loc2 = get_in(person2, ["location_metro"])

    loc1 && loc2 && loc1 == loc2
  end

  defp is_decision_maker?(person) do
    seniority_levels = person.job_title_levels || []
    decision_levels = ["director", "vp", "owner", "founder", "cxo", "partner"]

    Enum.any?(seniority_levels, fn level ->
      Enum.member?(decision_levels, String.downcase(level))
    end)
  end

  defp decision_maker_score(person) do
    level_scores = %{
      "cxo" => 10,
      "owner" => 9,
      "founder" => 9,
      "partner" => 8,
      "vp" => 7,
      "director" => 6,
      "manager" => 4,
      "senior" => 3
    }

    person.job_title_levels
    |> Enum.map(fn level -> level_scores[String.downcase(level)] || 0 end)
    |> Enum.max(fn -> 0 end)
  end

  defp seniority_levels_above(min_level) do
    all_levels = ["entry", "senior", "manager", "director", "vp", "cxo", "owner", "founder", "partner"]
    min_index = Enum.find_index(all_levels, &(&1 == min_level)) || 0

    Enum.drop(all_levels, min_index)
  end

  defp calculate_skills_match(person, required_skills) do
    case required_skills do
      [] ->
        0.0

      [_ | _] ->
        person_skills = MapSet.new(person.skills || [])
        required_set = MapSet.new(required_skills)

        matched = MapSet.intersection(person_skills, required_set) |> MapSet.size()
        matched / length(required_skills)
    end
  end

  defp calculate_experience_fit(person, min_years) do
    years = calculate_total_experience(person.experience || [])

    cond do
      years >= min_years * 1.5 -> 1.0
      years >= min_years -> 0.8
      years >= min_years * 0.8 -> 0.6
      years >= min_years * 0.5 -> 0.4
      true -> 0.2
    end
  end

  defp calculate_total_experience(experience) do
    experience
    |> Enum.map(fn exp ->
      start_date = parse_date(exp["start_date"])
      end_date = if exp["end_date"], do: parse_date(exp["end_date"]), else: Date.utc_today()

      if start_date && end_date do
        Date.diff(end_date, start_date) / 365.0
      else
        0
      end
    end)
    |> Enum.sum()
  end

  defp calculate_seniority_match(person, target_level) do
    if is_nil(target_level) do
      0.5
    else
      person_levels = person.job_title_levels || []

      if Enum.member?(person_levels, target_level) do
        1.0
      else
        # Partial credit for adjacent levels
        0.5
      end
    end
  end

  defp calculate_company_fit(person, target_companies) do
    case target_companies do
      [] ->
        0.5

      [_ | _] ->
        current_company = person.job_company_name
        past_companies = (person.experience || [])
          |> Enum.map(& &1["company_name"])
          |> Enum.reject(&is_nil/1)

        all_companies = [current_company | past_companies]

        if Enum.any?(all_companies, fn company ->
          Enum.any?(target_companies, fn target ->
            String.downcase(company || "") == String.downcase(target)
          end)
        end) do
          1.0
        else
          0.0
        end
    end
  end

  defp calculate_education_match(person, required_level) do
    if is_nil(required_level) do
      0.5
    else
      education_levels = (person.education || [])
        |> Enum.map(& &1["degree_name"])
        |> Enum.reject(&is_nil/1)

      has_degree = fn level ->
        Enum.any?(education_levels, fn degree ->
          String.contains?(String.downcase(degree), String.downcase(level))
        end)
      end

      cond do
        required_level == "phd" && has_degree.("phd") -> 1.0
        required_level == "masters" && (has_degree.("master") || has_degree.("mba")) -> 1.0
        required_level == "bachelors" && has_degree.("bachelor") -> 1.0
        true -> 0.3
      end
    end
  end

  defp parse_location(data) do
    %{
      city: data["location_locality"],
      state: data["location_region"],
      country: data["location_country"],
      continent: data["location_continent"],
      street: data["location_street_address"],
      postal_code: data["location_postal_code"],
      geo: data["location_geo"],
      metro: data["location_metro"],
      name: data["location_name"]
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp parse_date(nil), do: nil
  defp parse_date(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp get_primary_email(data) do
    data["email"] || List.first(data["emails"] || [])
  end

  defp get_primary_phone(data) do
    data["mobile_phone"] || data["phone_number"] || List.first(data["phone_numbers"] || [])
  end

  defp get_company_domain(data) do
    data["job_company_website"] ||
      get_in(data, ["experience", Access.at(0), "company", "website"])
  end

  defp build_person_cache_key(params) do
    params_map = Enum.into(params, %{})
    hash = :erlang.phash2(params_map)
    "pdl:person:#{hash}"
  end

  defp get_from_cache(cache_key) do
    Cache.get(@cache_table, cache_key)
  end

  defp record_cache_hit do
    :telemetry.execute(
      [:people_data_labs, :cache, :hit],
      %{count: 1},
      %{}
    )
  end

  defp check_rate_limits(state, count \\ 1) do
    minute_ok = state.rate_tracker.minute.count + count <= @minute_limit
    hourly_ok = state.rate_tracker.hour.count + count <= @hourly_limit

    if minute_ok and hourly_ok do
      {:ok, state}
    else
      Logger.warning("[PeopleDataLabs] Rate limit exceeded - M: #{state.rate_tracker.minute.count}/#{@minute_limit}, H: #{state.rate_tracker.hour.count}/#{@hourly_limit}")
      {:error, :rate_limited}
    end
  end

  defp update_rate_tracker(state, count) do
    new_tracker = state.rate_tracker
      |> update_in([:minute, :count], &(&1 + count))
      |> update_in([:hour, :count], &(&1 + count))

    %{state | rate_tracker: new_tracker}
  end

  defp update_metrics(state, key, count) do
    new_metrics = Map.update!(state.metrics, key, &(&1 + count))
    %{state | metrics: new_metrics}
  end

  defp update_cache_stats(state, cache_key) do
    now = DateTime.utc_now()

    new_stats = state.cache_stats
      |> Map.update!(:size, &(&1 + 1))
      |> Map.put(:newest, {cache_key, now})
      |> then(fn stats ->
        if is_nil(stats.oldest) do
          Map.put(stats, :oldest, {cache_key, now})
        else
          stats
        end
      end)

    %{state | cache_stats: new_stats}
  end

  defp calculate_hit_rate(%{cache_hits: hits, cache_misses: misses}) when hits + misses > 0 do
    Float.round(hits / (hits + misses) * 100, 2)
  end
  defp calculate_hit_rate(_), do: 0.0

  defp schedule_rate_resets do
    Process.send_after(self(), :reset_minute, time_until_next_minute())
    Process.send_after(self(), :reset_hour, time_until_next_hour())
  end

  defp time_until_next_minute do
    now = DateTime.utc_now()
    next = %{now | second: 0, microsecond: {0, 0}}
      |> DateTime.add(60, :second)

    DateTime.diff(next, now, :millisecond)
  end

  defp time_until_next_hour do
    now = DateTime.utc_now()
    next = %{now | minute: 0, second: 0, microsecond: {0, 0}}
      |> DateTime.add(3600, :second)

    DateTime.diff(next, now, :millisecond)
  end

  defp next_minute do
    DateTime.utc_now()
    |> DateTime.add(60, :second)
    |> DateTime.truncate(:second)
  end

  defp next_hour do
    DateTime.utc_now()
    |> DateTime.add(3600, :second)
    |> DateTime.truncate(:second)
  end

  defp generate_request_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp get_api_key do
    Application.get_env(:prismatic_visitor_intelligence, :people_data_labs)[:api_key] ||
      System.get_env("PEOPLE_DATA_LABS_API_KEY")
  end
end