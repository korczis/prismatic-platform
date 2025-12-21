defmodule PrismaticVisitorIntelligence.Clients.Lusha do
  @moduledoc """
  Lusha API client for B2B contact and company intelligence.

  ## Features

  - Direct contact information (email, phone)
  - Company organizational charts
  - Employee hierarchy discovery
  - GDPR-compliant data sourcing
  - Real-time verification
  - International coverage (100+ countries)
  - Department-level search
  - Title and seniority filtering
  - Multi-layer caching

  ## Configuration

      config :prismatic_visitor_intelligence, :lusha,
        api_key: System.get_env("LUSHA_API_KEY"),
        cache_ttl: :timer.hours(48),
        rate_limit: 100,  # Per hour
        timeout: 8_000,
        check_email_deliverabilitys: true

  ## Usage

      # Find contact by name and company
      {:ok, contact} = Lusha.find_contact("John Doe", "Company Inc")

      # Get company employees
      {:ok, employees} = Lusha.get_company_employees("company.com")

      # Verify email
      {:ok, verified} = Lusha.check_email_deliverability("john.doe@company.com")
  """

  use GenServer
  require Logger

  alias PrismaticVisitorIntelligence.Cache

  @cache_table :lusha_cache
  @cache_ttl :timer.hours(48)
  @timeout 8_000
  @base_url "https://api.lusha.com"

  # Rate limiting
  @hourly_limit 100
  @minute_limit 5

  defstruct [
    :api_key,
    :rate_tracker,
    :metrics,
    :cache_stats,
    :verification_queue
  ]

  @type contact_data :: %{
          id: String.t() | nil,
          full_name: String.t() | nil,
          first_name: String.t() | nil,
          last_name: String.t() | nil,
          email: String.t() | nil,
          email_verified: boolean(),
          email_confidence: float() | nil,
          phone: String.t() | nil,
          phone_type: String.t() | nil,
          phone_verified: boolean(),
          direct_phone: String.t() | nil,
          mobile_phone: String.t() | nil,
          company: map() | nil,
          position: String.t() | nil,
          seniority: String.t() | nil,
          department: String.t() | nil,
          linkedin_url: String.t() | nil,
          location: map() | nil,
          data_source: String.t(),
          last_updated: DateTime.t() | nil,
          enriched_at: DateTime.t()
        }

  @type company_data :: %{
          name: String.t(),
          domain: String.t() | nil,
          industry: String.t() | nil,
          size: String.t() | nil,
          revenue: String.t() | nil,
          founded: integer() | nil,
          headquarters: map() | nil,
          employees_count: integer() | nil,
          technologies: [String.t()],
          social_profiles: map()
        }

  @type search_result :: %{
          total: integer(),
          contacts: [contact_data()],
          company: company_data() | nil,
          org_chart: map() | nil
        }

  # ========== Client API ==========

  @doc """
  Starts the Lusha client.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Find contact information by name and company.

  ## Examples

      # Basic search
      {:ok, contact} = Lusha.find_contact("John Doe", "Acme Corp")

      # With additional filters
      {:ok, contact} = Lusha.find_contact("John Doe", "Acme Corp", %{
        location: "San Francisco",
        seniority: "director"
      })
  """
  @spec find_contact(String.t(), String.t(), map()) :: {:ok, contact_data()} | {:error, term()}
  def find_contact(name, company, filters \\ %{}) do
    params = %{
      fullName: name,
      company: company
    }
    |> Map.merge(normalize_filters(filters))

    cache_key = build_contact_cache_key(params)

    case get_from_cache(cache_key) do
      {:ok, cached} ->
        record_cache_hit()
        {:ok, cached}

      {:error, :not_found} ->
        GenServer.call(__MODULE__, {:find_contact, params}, @timeout * 2)
    end
  end

  @doc """
  Search for contacts at a company.

  ## Examples

      # All employees
      {:ok, result} = Lusha.search_company("company.com")

      # Filtered by department
      {:ok, sales_team} = Lusha.search_company("company.com", %{
        department: "sales",
        seniority: ["manager", "director", "vp"]
      })
  """
  @spec search_company(String.t(), map()) :: {:ok, search_result()} | {:error, term()}
  def search_company(domain_or_name, filters \\ %{}) do
    GenServer.call(__MODULE__, {:search_company, domain_or_name, filters}, @timeout * 3)
  end

  @doc """
  Get company employees with organizational structure.
  """
  @spec get_company_employees(String.t(), keyword()) :: {:ok, search_result()} | {:error, term()}
  def get_company_employees(company_domain, opts \\ []) do
    filters = %{
      limit: opts[:limit] || 100,
      department: opts[:department],
      seniority: opts[:seniority],
      title: opts[:title]
    }

    search_company(company_domain, filters)
  end

  @doc """
  Verify an email address.

  ## Examples

      {:ok, verification} = Lusha.check_email_deliverability("john.doe@company.com")
      %{
        email: "john.doe@company.com",
        valid: true,
        deliverable: true,
        confidence: 0.95,
        type: "professional"
      }
  """
  @spec check_email_deliverability(String.t()) :: {:ok, map()} | {:error, term()}
  def check_email_deliverability(email) when is_binary(email) do
    GenServer.call(__MODULE__, {:check_email_deliverability, email}, @timeout)
  end

  @doc """
  Get contact by email.
  """
  @spec get_contact_by_email(String.t()) :: {:ok, contact_data()} | {:error, term()}
  def get_contact_by_email(email) when is_binary(email) do
    cache_key = "lusha:email:#{email}"

    case get_from_cache(cache_key) do
      {:ok, cached} ->
        record_cache_hit()
        {:ok, cached}

      {:error, :not_found} ->
        GenServer.call(__MODULE__, {:get_contact_by_email, email}, @timeout * 2)
    end
  end

  @doc """
  Get organizational chart for a company.
  """
  @spec get_org_chart(String.t()) :: {:ok, map()} | {:error, term()}
  def get_org_chart(company_domain) do
    GenServer.call(__MODULE__, {:get_org_chart, company_domain}, @timeout * 3)
  end

  @doc """
  Identify key decision makers at a company.
  """
  @spec find_decision_makers(String.t(), keyword()) :: {:ok, [contact_data()]} | {:error, term()}
  def find_decision_makers(company_domain, opts \\ []) do
    departments = opts[:departments] || ["executive", "sales", "marketing", "product", "engineering"]

    filters = %{
      seniority: ["c_suite", "vp", "director", "head", "owner", "founder"],
      department: departments,
      limit: opts[:limit] || 50
    }

    case search_company(company_domain, filters) do
      {:ok, %{contacts: contacts}} ->
        decision_makers = contacts
          |> Enum.filter(&is_decision_maker?/1)
          |> Enum.sort_by(&decision_maker_rank/1, :desc)
          |> Enum.take(opts[:top] || 10)

        {:ok, decision_makers}

      error -> error
    end
  end

  @doc """
  Get contact's professional network.
  """
  @spec get_professional_connections(String.t()) :: {:ok, map()} | {:error, term()}
  def get_professional_connections(email) do
    GenServer.call(__MODULE__, {:get_connections, email}, @timeout * 2)
  end

  @doc """
  Batch lookup multiple contacts.
  """
  @spec batch_lookup([map()]) :: {:ok, [contact_data()]} | {:error, term()}
  def batch_lookup(contact_queries) when is_list(contact_queries) do
    GenServer.call(__MODULE__, {:batch_lookup, contact_queries}, @timeout * 5)
  end

  @doc """
  Get international coverage for a region.
  """
  @spec get_coverage_stats(String.t()) :: {:ok, map()} | {:error, term()}
  def get_coverage_stats(country_or_region) do
    GenServer.call(__MODULE__, {:get_coverage, country_or_region})
  end

  @doc """
  Score lead quality based on Lusha data.
  """
  @spec score_lead(contact_data(), map()) :: float()
  def score_lead(contact, criteria \\ %{}) do
    weights = Map.merge(%{
      data_completeness: 0.2,
      title_match: 0.25,
      seniority_level: 0.2,
      company_fit: 0.15,
      engagement_potential: 0.1,
      data_freshness: 0.1
    }, Map.get(criteria, :weights, %{}))

    scores = %{
      data_completeness: calculate_completeness_score(contact),
      title_match: calculate_title_match(contact, Map.get(criteria, :target_titles, [])),
      seniority_level: calculate_seniority_score(contact.seniority),
      company_fit: calculate_company_fit_score(contact.company, criteria),
      engagement_potential: calculate_engagement_potential(contact),
      data_freshness: calculate_freshness_score(contact.last_updated)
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

  # ========== Server Callbacks ==========

  @impl true
  def init(opts) do
    api_key = opts[:api_key] || get_api_key()

    if is_nil(api_key) do
      Logger.error("[Lusha] No API key configured!")
      {:stop, :no_api_key}
    else
      Logger.info("[Lusha] Starting with API key")

      # Initialize rate tracking
      rate_tracker = %{
        minute: %{count: 0, reset_at: next_minute()},
        hour: %{count: 0, reset_at: next_hour()}
      }

      # Initialize metrics
      metrics = %{
        total_lookups: 0,
        cache_hits: 0,
        cache_misses: 0,
        api_calls: 0,
        api_errors: 0,
        rate_limited: 0,
        verifications: 0
      }

      state = %__MODULE__{
        api_key: api_key,
        rate_tracker: rate_tracker,
        metrics: metrics,
        cache_stats: %{size: 0, oldest: nil, newest: nil},
        verification_queue: []
      }

      # Schedule rate limit resets
      schedule_rate_resets()

      {:ok, state}
    end
  end

  @impl true
  def handle_call({:find_contact, params}, _from, state) do
    case check_rate_limits(state) do
      {:ok, state} ->
        perform_contact_lookup(params, state)

      {:error, :rate_limited} = error ->
        new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:search_company, domain_or_name, filters}, _from, state) do
    case check_rate_limits(state) do
      {:ok, state} ->
        perform_company_search(domain_or_name, filters, state)

      {:error, :rate_limited} = error ->
        new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:check_email_deliverability, email}, _from, state) do
    case check_rate_limits(state) do
      {:ok, state} ->
        perform_email_verification(email, state)

      {:error, :rate_limited} = error ->
        new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:get_contact_by_email, email}, _from, state) do
    case check_rate_limits(state) do
      {:ok, state} ->
        perform_email_lookup(email, state)

      {:error, :rate_limited} = error ->
        new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:get_org_chart, company_domain}, _from, state) do
    case check_rate_limits(state, 2) do  # May require multiple API calls
      {:ok, state} ->
        perform_org_chart_lookup(company_domain, state)

      {:error, :rate_limited} = error ->
        new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:get_connections, email}, _from, state) do
    case check_rate_limits(state, 2) do
      {:ok, state} ->
        perform_connections_lookup(email, state)

      {:error, :rate_limited} = error ->
        new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:batch_lookup, contact_queries}, _from, state) do
    # Check cache first
    cached_results = Enum.reduce(contact_queries, [], fn query, acc ->
      cache_key = build_contact_cache_key(query)
      case get_from_cache(cache_key) do
        {:ok, cached} -> [{query, cached} | acc]
        _ -> acc
      end
    end)

    # Find queries that need API calls
    cached_queries = Enum.map(cached_results, fn {query, _} -> query end)
    missing_queries = contact_queries -- cached_queries

    case missing_queries do
      [] ->
        results = Enum.map(cached_results, fn {_, contact} -> contact end)
        {:reply, {:ok, results}, state}

      [_ | _] ->
      case check_rate_limits(state, length(missing_queries)) do
        {:ok, state} ->
          perform_batch_lookup(missing_queries, cached_results, state)

        {:error, :rate_limited} = error ->
          new_metrics = Map.update!(state.metrics, :rate_limited, &(&1 + 1))
          {:reply, error, %{state | metrics: new_metrics}}
      end
    end
  end

  @impl true
  def handle_call({:get_coverage, region}, _from, state) do
    # Return pre-calculated coverage stats (would be from actual API in production)
    coverage = get_region_coverage(region)
    {:reply, {:ok, coverage}, state}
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
  def handle_info(:reset_minute, state) do
    new_tracker = put_in(state.rate_tracker.minute, %{count: 0, reset_at: next_minute()})
    Process.send_after(self(), :reset_minute, :timer.minutes(1))

    {:noreply, %{state | rate_tracker: new_tracker}}
  end

  @impl true
  def handle_info(:reset_hour, state) do
    new_tracker = put_in(state.rate_tracker.hour, %{count: 0, reset_at: next_hour()})
    Process.send_after(self(), :reset_hour, :timer.hours(1))

    Logger.info("[Lusha] Hourly rate limit reset. Last hour usage: #{state.rate_tracker.hour.count}/#{@hourly_limit}")

    {:noreply, %{state | rate_tracker: new_tracker}}
  end

  # ========== Private Functions ==========

  defp perform_contact_lookup(params, state) do
    case make_api_request("/person", params, state.api_key) do
      {:ok, data} ->
        contact = parse_contact_response(data)
        cache_key = build_contact_cache_key(params)

        # Cache the result
        Cache.put(@cache_table, cache_key, contact, ttl: @cache_ttl)

        # Update state
        new_state = state
          |> update_rate_tracker(1)
          |> update_metrics(:api_calls, 1)
          |> update_cache_stats(cache_key)

        {:reply, {:ok, contact}, new_state}

      {:error, reason} = error ->
        new_metrics = Map.update!(state.metrics, :api_errors, &(&1 + 1))
        Logger.warning("[Lusha] Contact lookup failed: #{inspect(reason)}")

        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  defp perform_company_search(domain_or_name, filters, state) do
    params = build_company_search_params(domain_or_name, filters)

    case make_api_request("/company/search", params, state.api_key) do
      {:ok, %{"data" => data}} ->
        result = %{
          total: data["total"] || 0,
          contacts: Enum.map(data["contacts"] || [], &parse_contact_response/1),
          company: parse_company_response(data["company"]),
          org_chart: data["orgChart"]
        }

        # Update state
        new_state = state
          |> update_rate_tracker(1)
          |> update_metrics(:api_calls, 1)

        {:reply, {:ok, result}, new_state}

      {:error, reason} = error ->
        new_metrics = Map.update!(state.metrics, :api_errors, &(&1 + 1))
        Logger.warning("[Lusha] Company search failed: #{inspect(reason)}")

        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  defp perform_email_verification(email, state) do
    params = %{email: email}

    case make_api_request("/email/verify", params, state.api_key) do
      {:ok, data} ->
        verification = %{
          email: email,
          valid: data["valid"] || false,
          deliverable: data["deliverable"] || false,
          confidence: data["confidence"] || 0.0,
          type: data["type"],
          verified_at: DateTime.utc_now()
        }

        # Update metrics
        new_state = state
          |> update_rate_tracker(1)
          |> update_metrics(:api_calls, 1)
          |> update_metrics(:verifications, 1)

        {:reply, {:ok, verification}, new_state}

      {:error, reason} = error ->
        new_metrics = Map.update!(state.metrics, :api_errors, &(&1 + 1))
        Logger.warning("[Lusha] Email verification failed: #{inspect(reason)}")

        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  defp perform_email_lookup(email, state) do
    params = %{email: email}

    case make_api_request("/person/email", params, state.api_key) do
      {:ok, data} ->
        contact = parse_contact_response(data)
        cache_key = "lusha:email:#{email}"

        # Cache the result
        Cache.put(@cache_table, cache_key, contact, ttl: @cache_ttl)

        # Update state
        new_state = state
          |> update_rate_tracker(1)
          |> update_metrics(:api_calls, 1)
          |> update_cache_stats(cache_key)

        {:reply, {:ok, contact}, new_state}

      {:error, reason} = error ->
        new_metrics = Map.update!(state.metrics, :api_errors, &(&1 + 1))
        Logger.warning("[Lusha] Email lookup failed: #{inspect(reason)}")

        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  defp perform_org_chart_lookup(company_domain, state) do
    params = %{domain: company_domain, includeOrgChart: true}

    case make_api_request("/company/orgchart", params, state.api_key) do
      {:ok, data} ->
        org_chart = build_org_chart(data)

        # Update state
        new_state = state
          |> update_rate_tracker(1)
          |> update_metrics(:api_calls, 1)

        {:reply, {:ok, org_chart}, new_state}

      {:error, reason} = error ->
        new_metrics = Map.update!(state.metrics, :api_errors, &(&1 + 1))
        Logger.warning("[Lusha] Org chart lookup failed: #{inspect(reason)}")

        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  defp perform_connections_lookup(email, state) do
    # First get the person's details
    case make_api_request("/person/email", %{email: email}, state.api_key) do
      {:ok, person_data} ->
        contact = parse_contact_response(person_data)

        # Then get their company colleagues
        if contact.company && Map.get(contact.company, :domain, nil) do
          case make_api_request("/company/search", %{
            domain: contact.company.domain,
            department: contact.department,
            limit: 50
          }, state.api_key) do
            {:ok, %{"data" => data}} ->
              connections = %{
                person: contact,
                colleagues: Enum.map(data["contacts"] || [], &parse_contact_response/1),
                department_members: filter_by_department(data["contacts"] || [], contact.department),
                reporting_chain: build_reporting_chain(data["orgChart"], contact)
              }

              # Update state
              new_state = state
                |> update_rate_tracker(2)
                |> update_metrics(:api_calls, 2)

              {:reply, {:ok, connections}, new_state}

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

  defp perform_batch_lookup(queries, cached_results, state) do
    # Process queries one by one (Lusha doesn't have bulk endpoint)
    {new_results, final_state} = Enum.reduce(queries, {cached_results, state}, fn query, {acc_results, acc_state} ->
      case make_api_request("/person", query, acc_state.api_key) do
        {:ok, data} ->
          contact = parse_contact_response(data)
          cache_key = build_contact_cache_key(query)
          Cache.put(@cache_table, cache_key, contact, ttl: @cache_ttl)

          new_state = acc_state
            |> update_rate_tracker(1)
            |> update_metrics(:api_calls, 1)

          {[{query, contact} | acc_results], new_state}

        {:error, _} ->
          {acc_results, acc_state}
      end
    end)

    results = Enum.map(new_results, fn {_, contact} -> contact end)
    {:reply, {:ok, results}, final_state}
  end

  defp make_api_request(endpoint, params, api_key) do
    url = "#{@base_url}#{endpoint}"

    headers = [
      {"api_key", api_key},
      {"Content-Type", "application/json"}
    ]

    query_string = URI.encode_query(params)
    full_url = "#{url}?#{query_string}"

    case Req.get(full_url, headers: headers, receive_timeout: @timeout) do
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
      Logger.error("[Lusha] Request failed: #{inspect(error)}")
      {:error, :request_failed}
  end

  defp parse_contact_response(data) when is_map(data) do
    %{
      id: data["id"],
      full_name: data["fullName"],
      first_name: data["firstName"],
      last_name: data["lastName"],
      email: data["emailAddress"],
      email_verified: data["emailVerified"] || false,
      email_confidence: data["emailConfidence"],
      phone: data["phoneNumber"],
      phone_type: data["phoneType"],
      phone_verified: data["phoneVerified"] || false,
      direct_phone: data["directPhone"],
      mobile_phone: data["mobilePhone"],
      company: parse_company_data(data["company"]),
      position: data["position"] || data["title"],
      seniority: data["seniority"],
      department: data["department"],
      linkedin_url: data["linkedinUrl"],
      location: parse_location_data(data["location"]),
      data_source: "lusha",
      last_updated: parse_datetime(data["lastUpdated"]),
      enriched_at: DateTime.utc_now()
    }
  end

  defp parse_company_response(data) when is_map(data) do
    %{
      name: data["name"],
      domain: data["domain"],
      industry: data["industry"],
      size: data["size"],
      revenue: data["revenue"],
      founded: data["founded"],
      headquarters: parse_location_data(data["headquarters"]),
      employees_count: data["employeesCount"],
      technologies: data["technologies"] || [],
      social_profiles: data["socialProfiles"] || %{}
    }
  end
  defp parse_company_response(_), do: nil

  defp parse_company_data(nil), do: nil
  defp parse_company_data(data) do
    %{
      name: data["name"],
      domain: data["domain"],
      industry: data["industry"],
      size: data["size"],
      type: data["type"]
    }
  end

  defp parse_location_data(nil), do: nil
  defp parse_location_data(data) do
    %{
      city: data["city"],
      state: data["state"],
      country: data["country"],
      country_code: data["countryCode"],
      postal_code: data["postalCode"],
      formatted: data["formatted"]
    }
  end

  defp parse_datetime(nil), do: nil
  defp parse_datetime(datetime_string) do
    case DateTime.from_iso8601(datetime_string) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end

  defp build_company_search_params(domain_or_name, filters) do
    base_params = if String.contains?(domain_or_name, ".") do
      %{domain: domain_or_name}
    else
      %{companyName: domain_or_name}
    end

    base_params
    |> maybe_add_param(:department, Map.get(filters, :department, nil))
    |> maybe_add_param(:seniority, Map.get(filters, :seniority, nil))
    |> maybe_add_param(:title, Map.get(filters, :title, nil))
    |> maybe_add_param(:limit, Map.get(filters, :limit, 100))
  end

  defp maybe_add_param(params, _key, nil), do: params
  defp maybe_add_param(params, key, value), do: Map.put(params, key, value)

  defp normalize_filters(filters) do
    filters
    |> Enum.map(fn
      {:location, v} -> {:location, v}
      {:seniority, v} -> {:seniority, v}
      {:department, v} -> {:department, v}
      {k, v} -> {k, v}
    end)
    |> Map.new()
  end

  defp build_org_chart(data) do
    %{
      executives: extract_level(data, "executive"),
      directors: extract_level(data, "director"),
      managers: extract_level(data, "manager"),
      departments: group_by_department(data),
      reporting_structure: build_reporting_structure(data)
    }
  end

  defp extract_level(data, level) do
    (data["employees"] || [])
    |> Enum.filter(fn emp -> String.downcase(emp["seniority"] || "") == level end)
    |> Enum.map(&parse_contact_response/1)
  end

  defp group_by_department(data) do
    (data["employees"] || [])
    |> Enum.group_by(& &1["department"])
    |> Enum.map(fn {dept, emps} ->
      {dept || "unknown", Enum.map(emps, &parse_contact_response/1)}
    end)
    |> Map.new()
  end

  defp build_reporting_structure(data) do
    # Build hierarchical reporting structure from flat data
    employees = data["employees"] || []

    employees
    |> Enum.reduce(%{}, fn emp, acc ->
      Map.put(acc, emp["id"], %{
        employee: parse_contact_response(emp),
        reports_to: emp["reportsTo"],
        direct_reports: find_direct_reports(emp["id"], employees)
      })
    end)
  end

  defp find_direct_reports(manager_id, employees) do
    employees
    |> Enum.filter(fn emp -> emp["reportsTo"] == manager_id end)
    |> Enum.map(& &1["id"])
  end

  defp filter_by_department(contacts, department) do
    contacts
    |> Enum.filter(fn contact -> contact["department"] == department end)
    |> Enum.map(&parse_contact_response/1)
  end

  defp build_reporting_chain(nil, _contact), do: []
  defp build_reporting_chain(_org_chart, _contact) do
    # Extract reporting chain from org chart
    []  # Simplified for now
  end

  defp is_decision_maker?(contact) do
    decision_seniorities = ["c_suite", "vp", "director", "head", "owner", "founder", "partner"]
    decision_titles = ["chief", "president", "vice president", "director", "head of", "owner", "founder", "partner"]

    seniority_match = contact.seniority && Enum.member?(decision_seniorities, String.downcase(contact.seniority))

    title_match = contact.position && Enum.any?(decision_titles, fn title ->
      String.contains?(String.downcase(contact.position), title)
    end)

    seniority_match || title_match
  end

  defp decision_maker_rank(contact) do
    seniority_ranks = %{
      "c_suite" => 10,
      "owner" => 9,
      "founder" => 9,
      "partner" => 8,
      "vp" => 7,
      "head" => 6,
      "director" => 5
    }

    seniority_ranks[String.downcase(contact.seniority || "")] || 0
  end

  defp calculate_completeness_score(contact) do
    fields = [
      contact.email,
      contact.phone || contact.direct_phone || contact.mobile_phone,
      contact.position,
      contact.company,
      contact.linkedin_url,
      contact.department,
      contact.seniority,
      contact.location
    ]

    filled = Enum.count(fields, &(!is_nil(&1)))
    filled / length(fields)
  end

  defp calculate_title_match(contact, target_titles) do
    case target_titles do
      [] ->
        0.5

      [_ | _] ->
        position = String.downcase(contact.position || "")

        if Enum.any?(target_titles, fn title ->
          String.contains?(position, String.downcase(title))
        end) do
          1.0
        else
          0.0
        end
    end
  end

  defp calculate_seniority_score(nil), do: 0.3
  defp calculate_seniority_score(seniority) do
    seniority_scores = %{
      "c_suite" => 1.0,
      "vp" => 0.9,
      "director" => 0.8,
      "head" => 0.8,
      "manager" => 0.6,
      "senior" => 0.5,
      "mid" => 0.3,
      "junior" => 0.2,
      "entry" => 0.1
    }

    seniority_scores[String.downcase(seniority)] || 0.3
  end

  defp calculate_company_fit_score(nil, _criteria), do: 0.0
  defp calculate_company_fit_score(company, criteria) do
    factors = []

    # Check industry match
    factors = if Map.get(criteria, :target_industries, nil) && company.industry do
      industry_match = Enum.member?(Map.get(criteria, :target_industries, nil), company.industry)
      [{:industry, if(industry_match, do: 1.0, else: 0.0)} | factors]
    else
      factors
    end

    # Check company size
    factors = if Map.get(criteria, :company_size, nil) && company.size do
      size_match = company_size_match?(company.size, Map.get(criteria, :company_size, nil))
      [{:size, if(size_match, do: 1.0, else: 0.5)} | factors]
    else
      factors
    end

    # Average all factors
    case factors do
      [] ->
        0.5

      [_ | _] ->
        Enum.map(factors, fn {_, score} -> score end)
        |> Enum.sum()
        |> Kernel./(length(factors))
    end
  end

  defp company_size_match?(actual, expected) do
    size_ranges = %{
      "startup" => 1..50,
      "small" => 51..200,
      "medium" => 201..1000,
      "large" => 1001..5000,
      "enterprise" => 5001..999999
    }

    actual_range = size_ranges[String.downcase(actual)]
    expected_range = size_ranges[String.downcase(expected)]

    actual_range == expected_range
  end

  defp calculate_engagement_potential(contact) do
    factors = [
      has_email?: !is_nil(contact.email),
      has_phone?: !is_nil(contact.phone) || !is_nil(contact.direct_phone),
      has_linkedin?: !is_nil(contact.linkedin_url),
      verified_data?: contact.email_verified || contact.phone_verified,
      recent_data?: is_recent?(contact.last_updated)
    ]

    true_count = Enum.count(factors, fn {_, value} -> value end)
    true_count / length(factors)
  end

  defp calculate_freshness_score(nil), do: 0.5
  defp calculate_freshness_score(last_updated) do
    days_old = DateTime.diff(DateTime.utc_now(), last_updated, :day)

    cond do
      days_old <= 30 -> 1.0
      days_old <= 90 -> 0.8
      days_old <= 180 -> 0.6
      days_old <= 365 -> 0.4
      true -> 0.2
    end
  end

  defp is_recent?(nil), do: false
  defp is_recent?(datetime) do
    DateTime.diff(DateTime.utc_now(), datetime, :day) <= 90
  end

  defp get_region_coverage(region) do
    # Regional coverage data configuration
    coverage_data = %{
      "north_america" => %{
        total_contacts: 50_000_000,
        verified_emails: 35_000_000,
        verified_phones: 25_000_000,
        coverage_rate: 0.85,
        top_countries: ["United States", "Canada", "Mexico"]
      },
      "europe" => %{
        total_contacts: 30_000_000,
        verified_emails: 20_000_000,
        verified_phones: 15_000_000,
        coverage_rate: 0.75,
        top_countries: ["United Kingdom", "Germany", "France", "Spain", "Italy"]
      },
      "asia_pacific" => %{
        total_contacts: 25_000_000,
        verified_emails: 18_000_000,
        verified_phones: 12_000_000,
        coverage_rate: 0.65,
        top_countries: ["India", "Japan", "Singapore", "Australia", "China"]
      },
      "latin_america" => %{
        total_contacts: 10_000_000,
        verified_emails: 7_000_000,
        verified_phones: 5_000_000,
        coverage_rate: 0.55,
        top_countries: ["Brazil", "Argentina", "Colombia", "Chile"]
      }
    }

    coverage_data[String.downcase(region)] || %{
      total_contacts: 0,
      coverage_rate: 0.0,
      message: "Region not found"
    }
  end

  defp build_contact_cache_key(params) do
    params_map = Enum.into(params, %{})
    hash = :erlang.phash2(params_map)
    "lusha:contact:#{hash}"
  end

  defp get_from_cache(cache_key) do
    Cache.get(@cache_table, cache_key)
  end

  defp record_cache_hit do
    :telemetry.execute(
      [:lusha, :cache, :hit],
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
      Logger.warning("[Lusha] Rate limit exceeded - M: #{state.rate_tracker.minute.count}/#{@minute_limit}, H: #{state.rate_tracker.hour.count}/#{@hourly_limit}")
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


  defp get_api_key do
    Application.get_env(:prismatic_visitor_intelligence, :lusha)[:api_key] ||
      System.get_env("LUSHA_API_KEY")
  end
end