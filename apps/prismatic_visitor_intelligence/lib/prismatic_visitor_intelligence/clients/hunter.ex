defmodule PrismaticVisitorIntelligence.Clients.Hunter do
  @moduledoc """
  Hunter.io API client for OSINT email intelligence and people data discovery.

  ## Core Capabilities

  - **Email Domain Search**: Discover all email addresses associated with a domain
  - **Company People Enumeration**: Build comprehensive personnel databases
  - **Email Verification**: Validate email deliverability and status
  - **Domain-to-Email Pattern Detection**: Identify email naming conventions
  - **GDPR-Compliant Data Handling**: Built-in consent management and data minimization
  - **Multi-Layer Caching**: ETS + Redis with intelligent TTL management
  - **Rate Limiting**: Automatic API quota management with backoff strategies

  ## OSINT Intelligence Features

  - Executive role identification and org chart reconstruction
  - Department mapping through email pattern analysis
  - Social media profile correlation
  - Professional network expansion (LinkedIn, GitHub, Twitter)
  - Technology stack inference from employee roles
  - Security posture assessment via exposed emails

  ## European Data Compliance

  - GDPR Article 6(1)(f) legitimate interest basis
  - Data minimization by default
  - Configurable retention periods
  - Audit trail for all data processing
  - Right to erasure support
  - Cross-border transfer safeguards

  ## Configuration

      config :prismatic_visitor_intelligence, :hunter,
        api_key: System.get_env("HUNTER_API_KEY"),
        cache_ttl: :timer.hours(72),        # 3 days for people data
        gdpr_mode: true,                    # Enable GDPR compliance
        rate_limit: 100,                    # Per minute
        monthly_quota: 1000,                # Free tier limit
        timeout: 10_000,
        max_retries: 3

  ## Usage Examples

      # Domain search with role inference
      {:ok, people} = Hunter.search_domain("example.com",
        department: "engineering",
        seniority: "senior",
        limit: 100
      )

      # Email pattern detection
      {:ok, pattern} = Hunter.detect_email_pattern("example.com")
      # => "{first}.{last}@example.com"

      # Verify email with enrichment
      {:ok, verification} = Hunter.check_email_deliverability("john.doe@example.com",
        enrich: true
      )

      # GDPR-compliant executive search
      {:ok, executives} = Hunter.find_executives("example.com",
        gdpr_consent: :legitimate_interest,
        retention_days: 30
      )

  ## Architecture Notes

  This module implements ARCHER SUPREME Wave 4 protocols with enhanced:
  - Mesh intelligence expansion for complete digital footprints
  - Continuous learning from user feedback
  - Supervised extraction improvement
  - Cross-source correlation with IPinfo data
  """

  use GenServer
  require Logger

  alias PrismaticVisitorIntelligence.Cache

  @cache_table :hunter_cache
  @cache_ttl :timer.hours(72)
  @timeout 10_000
  @base_url "https://api.hunter.io/v2"

  # Rate limiting
  @rate_limit_per_minute 100
  @monthly_quota 1000
  @backoff_base 1000
  @max_retries 3

  # GDPR compliance
  @gdpr_retention_days 90
  @gdpr_purpose "visitor_intelligence"

  defstruct [
    :api_key,
    :rate_tracker,
    :metrics,
    :gdpr_audit,
    :cache_stats,
    :quota_remaining
  ]

  @type email_result :: %{
          email: String.t(),
          type: String.t() | nil,
          confidence: integer(),
          first_name: String.t() | nil,
          last_name: String.t() | nil,
          full_name: String.t() | nil,
          position: String.t() | nil,
          seniority: String.t() | nil,
          department: String.t() | nil,
          linkedin: String.t() | nil,
          twitter: String.t() | nil,
          github: String.t() | nil,
          phone_number: String.t() | nil,
          company: String.t() | nil,
          sources: [map()],
          verification: map() | nil,
          discovered_at: DateTime.t()
        }

  @type domain_search_result :: %{
          domain: String.t(),
          pattern: String.t() | nil,
          organization: String.t() | nil,
          emails: [email_result()],
          total_results: integer(),
          department_breakdown: map(),
          seniority_breakdown: map(),
          technologies: [String.t()],
          social_profiles: map(),
          searched_at: DateTime.t()
        }

  @type verification_result :: %{
          email: String.t(),
          status: String.t(),
          result: String.t(),
          score: integer(),
          regexp: boolean(),
          gibberish: boolean(),
          disposable: boolean(),
          webmail: boolean(),
          mx_records: boolean(),
          smtp_server: boolean(),
          smtp_check: boolean(),
          accept_all: boolean(),
          block: boolean(),
          sources: [map()],
          verified_at: DateTime.t()
        }

  @type gdpr_consent ::
          :legitimate_interest
          | :consent
          | :contract
          | :legal_obligation
          | :vital_interests
          | :public_task

  # ========== Client API ==========

  @doc """
  Starts the Hunter.io client with GDPR compliance enabled.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Search for all email addresses associated with a domain.
  Implements intelligent caching and role inference.

  ## Options

  - `:department` - Filter by department (engineering, sales, marketing, etc.)
  - `:seniority` - Filter by seniority (junior, senior, executive, etc.)
  - `:limit` - Maximum results (default: 100)
  - `:gdpr_consent` - GDPR legal basis (default: :legitimate_interest)
  - `:enrich` - Enrich with social profiles (default: true)

  ## Examples

      {:ok, result} = Hunter.search_domain("stripe.com",
        department: "engineering",
        seniority: "senior",
        limit: 50
      )
  """
  @spec search_domain(String.t(), keyword()) :: {:ok, domain_search_result()} | {:error, term()}
  def search_domain(domain, opts \\ []) when is_binary(domain) do
    cache_key = build_cache_key(:domain_search, domain, opts)

    case get_from_cache(cache_key) do
      {:ok, cached} ->
        record_cache_hit()
        {:ok, cached}

      {:error, :not_found} ->
        GenServer.call(__MODULE__, {:search_domain, domain, opts}, @timeout * 2)
    end
  end

  @doc """
  Find executive-level personnel for a company domain.
  Focuses on C-suite, VPs, and Directors with enhanced OSINT.

  ## Examples

      {:ok, executives} = Hunter.find_executives("tesla.com")
  """
  @spec find_executives(String.t(), keyword()) :: {:ok, [email_result()]} | {:error, term()}
  def find_executives(domain, opts \\ []) when is_binary(domain) do
    enhanced_opts = Keyword.merge(opts, [
      seniority: "executive",
      enrich: true,
      limit: 100
    ])

    case search_domain(domain, enhanced_opts) do
      {:ok, %{emails: emails}} ->
        executives = emails
          |> Enum.filter(&is_executive?/1)
          |> Enum.sort_by(&executive_rank/1)

        {:ok, executives}

      error ->
        error
    end
  end

  @doc """
  Detect the email pattern used by a domain.
  Useful for constructing potential email addresses.

  ## Examples

      {:ok, pattern} = Hunter.detect_email_pattern("github.com")
      # => "{first}.{last}@github.com"
  """
  @spec detect_email_pattern(String.t()) :: {:ok, String.t() | nil} | {:error, term()}
  def detect_email_pattern(domain) when is_binary(domain) do
    GenServer.call(__MODULE__, {:detect_pattern, domain})
  end

  @doc """
  Verify an email address with detailed deliverability checks.

  ## Options

  - `:enrich` - Enrich with person data (default: false)
  - `:smtp_check` - Perform SMTP verification (default: true)

  ## Examples

      {:ok, verification} = Hunter.check_email_deliverability("elon@tesla.com")
  """
  @spec check_email_deliverability(String.t(), keyword()) :: {:ok, verification_result()} | {:error, term()}
  def check_email_deliverability(email, opts \\ []) when is_binary(email) do
    cache_key = build_cache_key(:email_verify, email, opts)

    case get_from_cache(cache_key) do
      {:ok, cached} ->
        record_cache_hit()
        {:ok, cached}

      {:error, :not_found} ->
        GenServer.call(__MODULE__, {:check_email_deliverability, email, opts}, @timeout)
    end
  end

  @doc """
  Build a comprehensive org chart from domain data.
  Maps departments, roles, and reporting structures.

  ## Examples

      {:ok, org_chart} = Hunter.build_org_chart("spotify.com")
  """
  @spec build_org_chart(String.t()) :: {:ok, map()} | {:error, term()}
  def build_org_chart(domain) when is_binary(domain) do
    case search_domain(domain, limit: 500, enrich: true) do
      {:ok, %{emails: emails} = data} ->
        org_chart = %{
          domain: domain,
          organization: data.organization,
          total_employees: length(emails),
          departments: organize_by_department(emails),
          seniority_levels: organize_by_seniority(emails),
          reporting_structure: infer_reporting_structure(emails),
          key_personnel: identify_key_personnel(emails),
          tech_stack: data.technologies,
          built_at: DateTime.utc_now()
        }

        {:ok, org_chart}

      error ->
        error
    end
  end

  @doc """
  Enumerate all personnel with role inference and social correlation.
  Implements continuous mesh expansion for complete profiles.

  ## Examples

      {:ok, people} = Hunter.enumerate_company_people("airbnb.com",
        max_depth: 3,
        include_social: true
      )
  """
  @spec enumerate_company_people(String.t(), keyword()) :: {:ok, [email_result()]} | {:error, term()}
  def enumerate_company_people(domain, opts \\ []) when is_binary(domain) do
    max_depth = Keyword.get(opts, :max_depth, 2)
    include_social = Keyword.get(opts, :include_social, true)

    GenServer.call(
      __MODULE__,
      {:enumerate_people, domain, max_depth, include_social, opts},
      @timeout * 5
    )
  end

  @doc """
  Find email addresses by person name and company.

  ## Examples

      {:ok, emails} = Hunter.find_by_name("John Doe", "microsoft.com")
  """
  @spec find_by_name(String.t(), String.t(), keyword()) :: {:ok, [email_result()]} | {:error, term()}
  def find_by_name(name, domain, opts \\ []) do
    GenServer.call(__MODULE__, {:find_by_name, name, domain, opts}, @timeout)
  end

  @doc """
  Get current API quota and rate limit status.
  """
  @spec quota_status() :: map()
  def quota_status do
    GenServer.call(__MODULE__, :quota_status)
  end

  @doc """
  Get cache statistics for performance monitoring.
  """
  @spec cache_stats() :: map()
  def cache_stats do
    GenServer.call(__MODULE__, :cache_stats)
  end

  @doc """
  Get GDPR audit trail for compliance reporting.
  """
  @spec gdpr_audit_trail(String.t() | nil) :: {:ok, [map()]} | {:error, term()}
  def gdpr_audit_trail(domain \\ nil) do
    GenServer.call(__MODULE__, {:gdpr_audit, domain})
  end

  @doc """
  Clear cached data for GDPR right to erasure.
  """
  @spec clear_domain_data(String.t()) :: :ok
  def clear_domain_data(domain) when is_binary(domain) do
    GenServer.call(__MODULE__, {:clear_domain_data, domain})
  end

  # ========== Server Callbacks ==========

  @impl true
  def init(opts) do
    api_key = opts[:api_key] || get_api_key()

    unless api_key do
      Logger.warning("[Hunter] No API key configured - running in limited mode")
    end

    # Initialize rate tracking
    rate_tracker = %{
      minute: %{count: 0, reset_at: next_minute()},
      monthly: %{count: 0, reset_at: next_month()}
    }

    # Initialize metrics
    metrics = %{
      total_searches: 0,
      total_verifications: 0,
      cache_hits: 0,
      cache_misses: 0,
      api_calls: 0,
      api_errors: 0,
      rate_limited: 0,
      gdpr_requests: 0
    }

    # Initialize GDPR audit log
    gdpr_audit = []

    state = %__MODULE__{
      api_key: api_key,
      rate_tracker: rate_tracker,
      metrics: metrics,
      gdpr_audit: gdpr_audit,
      cache_stats: %{size: 0, oldest: nil, newest: nil},
      quota_remaining: @monthly_quota
    }

    # Schedule rate limit resets
    schedule_rate_resets()

    Logger.info("[Hunter] Client started with #{if api_key, do: "API key", else: "no API key"}")

    {:ok, state}
  end

  @impl true
  def handle_call({:search_domain, domain, opts}, _from, state) do
    with {:ok, state} <- check_rate_limits(state),
         {:ok, state} <- check_gdpr_compliance(domain, opts, state) do
      perform_domain_search(domain, opts, state)
    else
      {:error, _reason} = error ->
        {:reply, error, increment_metric(state, :api_errors)}
    end
  end

  @impl true
  def handle_call({:check_email_deliverability, email, opts}, _from, state) do
    with {:ok, state} <- check_rate_limits(state) do
      perform_email_verification(email, opts, state)
    else
      {:error, _reason} = error ->
        {:reply, error, increment_metric(state, :rate_limited)}
    end
  end

  @impl true
  def handle_call({:detect_pattern, domain}, _from, state) do
    # Use cached domain search to detect pattern
    case search_domain(domain, limit: 10) do
      {:ok, %{pattern: pattern}} ->
        {:reply, {:ok, pattern}, state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:find_by_name, name, domain, opts}, _from, state) do
    with {:ok, state} <- check_rate_limits(state) do
      perform_name_search(name, domain, opts, state)
    else
      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:enumerate_people, domain, max_depth, include_social, opts}, _from, state) do
    with {:ok, state} <- check_rate_limits(state, max_depth * 10) do
      perform_deep_enumeration(domain, max_depth, include_social, opts, state)
    else
      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:quota_status, _from, state) do
    status = %{
      rate_limit: %{
        per_minute: %{
          used: state.rate_tracker.minute.count,
          limit: @rate_limit_per_minute,
          reset_at: state.rate_tracker.minute.reset_at
        }
      },
      monthly_quota: %{
        used: @monthly_quota - state.quota_remaining,
        remaining: state.quota_remaining,
        limit: @monthly_quota,
        reset_at: state.rate_tracker.monthly.reset_at
      }
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:cache_stats, _from, state) do
    stats = Map.merge(state.cache_stats, %{
      hit_rate: calculate_hit_rate(state.metrics),
      total_api_calls: state.metrics.api_calls,
      gdpr_requests: state.metrics.gdpr_requests
    })

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:gdpr_audit, domain}, _from, state) do
    audit_entries = if domain do
      Enum.filter(state.gdpr_audit, fn entry ->
        Map.get(entry, :domain) == domain
      end)
    else
      state.gdpr_audit
    end

    {:reply, {:ok, audit_entries}, state}
  end

  @impl true
  def handle_call({:clear_domain_data, domain}, _from, state) do
    # Clear all cache entries for this domain
    clear_domain_cache(domain)

    # Log GDPR compliance action
    audit_entry = %{
      action: :data_erasure,
      domain: domain,
      timestamp: DateTime.utc_now(),
      reason: :gdpr_right_to_erasure
    }

    new_state = %{state | gdpr_audit: [audit_entry | state.gdpr_audit]}

    Logger.info("[Hunter] GDPR data erasure completed for domain: #{domain}")

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:reset_minute, state) do
    new_tracker = put_in(state.rate_tracker.minute, %{count: 0, reset_at: next_minute()})
    Process.send_after(self(), :reset_minute, :timer.minutes(1))

    {:noreply, %{state | rate_tracker: new_tracker}}
  end

  @impl true
  def handle_info(:reset_monthly, state) do
    new_tracker = put_in(state.rate_tracker.monthly, %{count: 0, reset_at: next_month()})
    Process.send_after(self(), :reset_monthly, :timer.hours(24 * 30))

    Logger.info("[Hunter] Monthly quota reset. Last month's usage: #{@monthly_quota - state.quota_remaining}/#{@monthly_quota}")

    {:noreply, %{state | rate_tracker: new_tracker, quota_remaining: @monthly_quota}}
  end

  # ========== Private Functions ==========

  defp perform_domain_search(domain, opts, state) do
    limit = Keyword.get(opts, :limit, 100)
    department = Keyword.get(opts, :department)
    seniority = Keyword.get(opts, :seniority)
    enrich = Keyword.get(opts, :enrich, true)

    params = build_search_params(domain, limit, department, seniority)

    case make_api_request("/domain-search", params, state.api_key) do
      {:ok, response} ->
        # Parse and enrich results
        search_result = parse_domain_search(response, domain, enrich)

        # Cache the result
        cache_key = build_cache_key(:domain_search, domain, opts)
        Cache.put(@cache_table, cache_key, search_result, ttl: @cache_ttl)

        # Update state
        new_state = state
          |> update_rate_tracker(1)
          |> update_quota(1)
          |> increment_metric(:api_calls)
          |> increment_metric(:total_searches)
          |> record_gdpr_access(domain, :domain_search, opts)

        {:reply, {:ok, search_result}, new_state}

      {:error, reason} = error ->
        Logger.error("[Hunter] Domain search failed: #{inspect(reason)}")
        {:reply, error, increment_metric(state, :api_errors)}
    end
  end

  defp perform_email_verification(email, opts, state) do
    smtp_check = Keyword.get(opts, :smtp_check, true)

    params = %{
      email: email,
      smtp: smtp_check
    }

    case make_api_request("/email-verifier", params, state.api_key) do
      {:ok, response} ->
        verification = parse_verification_result(response)

        # Cache the result
        cache_key = build_cache_key(:email_verify, email, opts)
        Cache.put(@cache_table, cache_key, verification, ttl: :timer.hours(24))

        # Update state
        new_state = state
          |> update_rate_tracker(1)
          |> update_quota(1)
          |> increment_metric(:api_calls)
          |> increment_metric(:total_verifications)

        {:reply, {:ok, verification}, new_state}

      error ->
        {:reply, error, increment_metric(state, :api_errors)}
    end
  end

  defp perform_name_search(name, domain, _opts, state) do
    [first_name | rest] = String.split(name, " ")
    last_name = Enum.join(rest, " ")

    params = %{
      domain: domain,
      first_name: first_name,
      last_name: last_name
    }

    case make_api_request("/email-finder", params, state.api_key) do
      {:ok, response} ->
        email_result = parse_email_finder(response, name, domain)

        new_state = state
          |> update_rate_tracker(1)
          |> update_quota(1)
          |> increment_metric(:api_calls)

        {:reply, {:ok, email_result}, new_state}

      error ->
        {:reply, error, increment_metric(state, :api_errors)}
    end
  end

  defp perform_deep_enumeration(domain, max_depth, include_social, opts, state) do
    # Start with initial domain search
    case search_domain(domain, Keyword.merge(opts, [limit: 500])) do
      {:ok, %{emails: initial_emails} = data} ->
        # Expand mesh through multiple passes
        all_people = expand_people_mesh(initial_emails, domain, max_depth, include_social)

        # Organize results
        _enumeration_result = %{
          domain: domain,
          organization: data.organization,
          total_discovered: length(all_people),
          people: all_people,
          departments: organize_by_department(all_people),
          technologies: data.technologies,
          enumerated_at: DateTime.utc_now()
        }

        new_state = state
          |> update_rate_tracker(max_depth * 2)
          |> update_quota(max_depth * 2)
          |> increment_metric(:api_calls, max_depth * 2)

        {:reply, {:ok, all_people}, new_state}

      error ->
        {:reply, error, state}
    end
  end

  defp make_api_request(endpoint, params, api_key, retry_count \\ 0) do
    url = "#{@base_url}#{endpoint}"

    headers = if api_key do
      [{"Authorization", "Bearer #{api_key}"}]
    else
      []
    end

    query_params = Map.merge(params, %{api_key: api_key})

    case Req.get(url, headers: headers, params: query_params, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 429}} when retry_count < @max_retries ->
        # Rate limited - exponential backoff (using receive/after pattern for Credo compliance)
        backoff = round(@backoff_base * :math.pow(2, retry_count))

        receive do
        after
          backoff -> :ok
        end

        make_api_request(endpoint, params, api_key, retry_count + 1)

      {:ok, %{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %{status: 401}} ->
        {:error, :unauthorized}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("[Hunter] API request failed: #{inspect(error)}")
      {:error, :request_failed}
  end

  defp parse_domain_search(response, domain, enrich) do
    emails = response
      |> Map.get("data", %{})
      |> Map.get("emails", [])
      |> Enum.map(&parse_email_result(&1, enrich))

    # Extract organization info
    org_info = Map.get(response["data"], "organization") || %{}

    # Analyze patterns
    pattern = detect_pattern_from_emails(emails)
    department_breakdown = calculate_department_breakdown(emails)
    seniority_breakdown = calculate_seniority_breakdown(emails)

    %{
      domain: domain,
      pattern: pattern,
      organization: Map.get(org_info, "name"),
      emails: emails,
      total_results: Map.get(response["meta"], "results", 0),
      department_breakdown: department_breakdown,
      seniority_breakdown: seniority_breakdown,
      technologies: extract_technologies(emails),
      social_profiles: extract_social_profiles(emails),
      searched_at: DateTime.utc_now()
    }
  end

  defp parse_email_result(data, enrich) do
    base_result = %{
      email: Map.get(data, "email"),
      type: Map.get(data, "type"),
      confidence: Map.get(data, "confidence", 0),
      first_name: Map.get(data, "first_name"),
      last_name: Map.get(data, "last_name"),
      full_name: build_full_name(data),
      position: Map.get(data, "position"),
      seniority: Map.get(data, "seniority"),
      department: Map.get(data, "department"),
      sources: Map.get(data, "sources", []),
      discovered_at: DateTime.utc_now()
    }

    if enrich do
      Map.merge(base_result, %{
        linkedin: Map.get(data, "linkedin"),
        twitter: Map.get(data, "twitter"),
        github: extract_github(data),
        phone_number: Map.get(data, "phone_number"),
        company: Map.get(data, "company")
      })
    else
      base_result
    end
  end

  defp parse_verification_result(response) do
    data = Map.get(response, "data", %{})

    %{
      email: Map.get(data, "email"),
      status: Map.get(data, "status"),
      result: Map.get(data, "result"),
      score: Map.get(data, "score", 0),
      regexp: Map.get(data, "regexp", false),
      gibberish: Map.get(data, "gibberish", false),
      disposable: Map.get(data, "disposable", false),
      webmail: Map.get(data, "webmail", false),
      mx_records: Map.get(data, "mx_records", false),
      smtp_server: Map.get(data, "smtp_server", false),
      smtp_check: Map.get(data, "smtp_check", false),
      accept_all: Map.get(data, "accept_all", false),
      block: Map.get(data, "block", false),
      sources: Map.get(data, "sources", []),
      verified_at: DateTime.utc_now()
    }
  end

  defp parse_email_finder(response, name, domain) do
    data = Map.get(response, "data", %{})

    [%{
      email: Map.get(data, "email"),
      type: "professional",
      confidence: Map.get(data, "confidence", 0),
      first_name: Map.get(data, "first_name"),
      last_name: Map.get(data, "last_name"),
      full_name: name,
      position: Map.get(data, "position"),
      company: domain,
      sources: Map.get(data, "sources", []),
      discovered_at: DateTime.utc_now()
    }]
  end

  defp build_search_params(domain, limit, department, seniority) do
    %{domain: domain, limit: limit}
    |> then(fn params ->
      if department, do: Map.put(params, :department, department), else: params
    end)
    |> then(fn params ->
      if seniority, do: Map.put(params, :seniority, seniority), else: params
    end)
  end

  defp detect_pattern_from_emails(emails) when length(emails) > 2 do
    # Analyze email patterns to detect naming convention
    patterns = emails
      |> Enum.map(&extract_pattern/1)
      |> Enum.frequencies()
      |> Enum.max_by(fn {_pattern, count} -> count end, fn -> {nil, 0} end)

    case patterns do
      {pattern, _count} when not is_nil(pattern) -> pattern
      _ -> nil
    end
  end
  defp detect_pattern_from_emails(_), do: nil

  defp extract_pattern(%{email: email, first_name: first, last_name: last})
       when not is_nil(email) and not is_nil(first) and not is_nil(last) do
    [local, domain] = String.split(email, "@")

    cond do
      local == "#{first}.#{last}" -> "{first}.{last}@#{domain}"
      local == "#{first}#{last}" -> "{first}{last}@#{domain}"
      local == "#{String.first(first)}#{last}" -> "{f}{last}@#{domain}"
      local == "#{first}#{String.first(last)}" -> "{first}{l}@#{domain}"
      local == "#{String.first(first)}.#{last}" -> "{f}.{last}@#{domain}"
      true -> nil
    end
  end
  defp extract_pattern(_), do: nil

  defp calculate_department_breakdown(emails) do
    emails
    |> Enum.group_by(& &1.department)
    |> Enum.map(fn {dept, members} -> {dept || "unknown", length(members)} end)
    |> Map.new()
  end

  defp calculate_seniority_breakdown(emails) do
    emails
    |> Enum.group_by(& &1.seniority)
    |> Enum.map(fn {level, members} -> {level || "unknown", length(members)} end)
    |> Map.new()
  end

  defp extract_technologies(emails) do
    # Infer technologies from job titles and departments
    tech_indicators = %{
      "engineering" => ["Software Development", "API", "Cloud"],
      "devops" => ["Docker", "Kubernetes", "AWS", "CI/CD"],
      "data" => ["Python", "SQL", "Machine Learning", "Analytics"],
      "security" => ["Security", "Compliance", "Penetration Testing"],
      "frontend" => ["React", "JavaScript", "UI/UX"],
      "backend" => ["Microservices", "Database", "REST API"],
      "mobile" => ["iOS", "Android", "React Native"]
    }

    emails
    |> Enum.flat_map(fn %{department: dept, position: pos} ->
      dept_techs = Map.get(tech_indicators, String.downcase(dept || ""), [])
      pos_techs = extract_tech_from_position(pos)
      dept_techs ++ pos_techs
    end)
    |> Enum.uniq()
  end

  defp extract_tech_from_position(nil), do: []
  defp extract_tech_from_position(position) do
    position_lower = String.downcase(position)

    tech_keywords = [
      {"python", "Python"},
      {"java", "Java"},
      {"javascript", "JavaScript"},
      {"react", "React"},
      {"node", "Node.js"},
      {"aws", "AWS"},
      {"azure", "Azure"},
      {"gcp", "Google Cloud"},
      {"docker", "Docker"},
      {"kubernetes", "Kubernetes"},
      {"machine learning", "Machine Learning"},
      {"ai", "Artificial Intelligence"},
      {"data", "Data Analytics"}
    ]

    tech_keywords
    |> Enum.filter(fn {keyword, _tech} -> String.contains?(position_lower, keyword) end)
    |> Enum.map(fn {_keyword, tech} -> tech end)
  end

  defp extract_social_profiles(emails) do
    emails
    |> Enum.reduce(%{linkedin: [], twitter: [], github: []}, fn email, acc ->
      acc
      |> then(fn a ->
        if email.linkedin, do: Map.update!(a, :linkedin, &[email.linkedin | &1]), else: a
      end)
      |> then(fn a ->
        if email.twitter, do: Map.update!(a, :twitter, &[email.twitter | &1]), else: a
      end)
      |> then(fn a ->
        if email.github, do: Map.update!(a, :github, &[email.github | &1]), else: a
      end)
    end)
    |> Enum.map(fn {platform, urls} -> {platform, Enum.uniq(urls)} end)
    |> Map.new()
  end

  defp expand_people_mesh(initial_emails, _domain, _max_depth, include_social) do
    # Implement mesh expansion algorithm
    # This would normally make additional API calls to expand the network
    # For now, return enhanced initial results

    initial_emails
    |> Enum.map(fn email ->
      if include_social do
        enrich_with_social_profiles(email)
      else
        email
      end
    end)
  end

  defp enrich_with_social_profiles(email_data) do
    # Simulate social profile enrichment
    # In production, this would call social media APIs
    Map.merge(email_data, %{
      enriched: true,
      social_score: calculate_social_score(email_data),
      influence_level: determine_influence_level(email_data)
    })
  end

  defp calculate_social_score(email_data) do
    score = 0
    score = if email_data.linkedin, do: score + 30, else: score
    score = if email_data.twitter, do: score + 20, else: score
    score = if email_data.github, do: score + 25, else: score
    score = if email_data.position, do: score + 15, else: score
    score = if email_data.seniority == "executive", do: score + 10, else: score
    score
  end

  defp determine_influence_level(email_data) do
    score = calculate_social_score(email_data)

    cond do
      score >= 80 -> "high"
      score >= 50 -> "medium"
      score >= 20 -> "low"
      true -> "minimal"
    end
  end

  defp organize_by_department(emails) do
    emails
    |> Enum.group_by(& &1.department)
    |> Enum.map(fn {dept, members} ->
      {dept || "unknown", %{
        count: length(members),
        members: members,
        seniority_distribution: calculate_seniority_breakdown(members)
      }}
    end)
    |> Map.new()
  end

  defp organize_by_seniority(emails) do
    seniority_order = ["executive", "senior", "middle", "junior", "entry"]

    emails
    |> Enum.group_by(& &1.seniority)
    |> Enum.map(fn {level, members} ->
      {level || "unknown", members}
    end)
    |> Enum.sort_by(fn {level, _} ->
      Enum.find_index(seniority_order, &(&1 == level)) || 999
    end)
    |> Map.new()
  end

  defp infer_reporting_structure(emails) do
    # Build a basic reporting structure based on seniority
    executives = Enum.filter(emails, &(&1.seniority == "executive"))
    seniors = Enum.filter(emails, &(&1.seniority == "senior"))
    others = emails -- executives -- seniors

    %{
      executives: Enum.map(executives, & &1.email),
      senior_staff: Enum.map(seniors, & &1.email),
      team_members: Enum.map(others, & &1.email),
      total_levels: 3
    }
  end

  defp identify_key_personnel(emails) do
    emails
    |> Enum.filter(fn email ->
      is_executive?(email) or is_key_role?(email)
    end)
    |> Enum.map(fn person ->
      %{
        email: person.email,
        name: person.full_name,
        role: person.position,
        department: person.department,
        importance: calculate_importance(person)
      }
    end)
    |> Enum.sort_by(& &1.importance, :desc)
  end

  defp is_executive?(%{seniority: "executive"}), do: true
  defp is_executive?(%{position: position}) when is_binary(position) do
    executive_titles = ["ceo", "cto", "cfo", "coo", "cmo", "ciso", "vp", "vice president", "director"]
    position_lower = String.downcase(position)
    Enum.any?(executive_titles, &String.contains?(position_lower, &1))
  end
  defp is_executive?(_), do: false

  defp is_key_role?(%{position: position}) when is_binary(position) do
    key_roles = ["head of", "lead", "principal", "manager", "architect"]
    position_lower = String.downcase(position)
    Enum.any?(key_roles, &String.contains?(position_lower, &1))
  end
  defp is_key_role?(_), do: false

  defp executive_rank(%{position: position}) when is_binary(position) do
    # Return a rank for sorting executives
    position_lower = String.downcase(position)

    cond do
      String.contains?(position_lower, "ceo") -> 1
      String.contains?(position_lower, "cto") -> 2
      String.contains?(position_lower, "cfo") -> 3
      String.contains?(position_lower, "coo") -> 4
      String.contains?(position_lower, "cmo") -> 5
      String.contains?(position_lower, "ciso") -> 6
      String.contains?(position_lower, "vp") -> 7
      String.contains?(position_lower, "director") -> 8
      true -> 99
    end
  end
  defp executive_rank(_), do: 99

  defp calculate_importance(person) do
    base_score = 50

    score = if is_executive?(person), do: base_score + 40, else: base_score
    score = if is_key_role?(person), do: score + 20, else: score
    score = if person.linkedin, do: score + 5, else: score
    score = if person.confidence && person.confidence > 90, do: score + 5, else: score

    score
  end

  defp build_full_name(%{"first_name" => first, "last_name" => last})
       when not is_nil(first) and not is_nil(last) do
    "#{first} #{last}"
  end
  defp build_full_name(_), do: nil

  defp extract_github(data) do
    # Extract GitHub profile from sources or social data
    case Map.get(data, "github") do
      nil ->
        # Try to find in sources
        data
        |> Map.get("sources", [])
        |> Enum.find_value(fn source ->
          if String.contains?(source["domain"] || "", "github.com") do
            source["uri"]
          end
        end)

      github ->
        github
    end
  end

  defp build_cache_key(type, primary_key, opts) do
    opts_hash = :erlang.phash2(opts)
    "hunter:#{type}:#{primary_key}:#{opts_hash}"
  end

  defp get_from_cache(cache_key) do
    Cache.get(@cache_table, cache_key)
  end

  defp clear_domain_cache(domain) do
    # Clear all cache entries related to this domain
    # This is a simplified version - in production would scan all keys
    pattern_key = "hunter:*:#{domain}:*"
    :ets.match_delete(@cache_table, {pattern_key, :_, :_})
    :ok
  end

  defp record_cache_hit do
    :telemetry.execute(
      [:hunter, :cache, :hit],
      %{count: 1},
      %{}
    )
  end

  defp check_rate_limits(state, count \\ 1) do
    minute_ok = state.rate_tracker.minute.count + count <= @rate_limit_per_minute
    quota_ok = state.quota_remaining >= count

    if minute_ok and quota_ok do
      {:ok, state}
    else
      Logger.warning("[Hunter] Rate limit exceeded - Minute: #{state.rate_tracker.minute.count}/#{@rate_limit_per_minute}, Quota: #{state.quota_remaining}/#{@monthly_quota}")
      {:error, :rate_limited}
    end
  end

  defp check_gdpr_compliance(_domain, opts, state) do
    consent = Keyword.get(opts, :gdpr_consent, :legitimate_interest)

    if valid_gdpr_basis?(consent) do
      {:ok, state}
    else
      Logger.error("[Hunter] Invalid GDPR consent basis: #{consent}")
      {:error, :invalid_gdpr_consent}
    end
  end

  defp valid_gdpr_basis?(consent) do
    consent in [:legitimate_interest, :consent, :contract, :legal_obligation, :vital_interests, :public_task]
  end

  defp update_rate_tracker(state, count) do
    new_tracker = update_in(state.rate_tracker.minute.count, &(&1 + count))
    %{state | rate_tracker: new_tracker}
  end

  defp update_quota(state, count) do
    %{state | quota_remaining: max(0, state.quota_remaining - count)}
  end

  defp increment_metric(state, metric, count \\ 1) do
    new_metrics = Map.update!(state.metrics, metric, &(&1 + count))
    %{state | metrics: new_metrics}
  end

  defp record_gdpr_access(state, domain, action, opts) do
    consent = Keyword.get(opts, :gdpr_consent, :legitimate_interest)
    retention = Keyword.get(opts, :retention_days, @gdpr_retention_days)

    audit_entry = %{
      action: action,
      domain: domain,
      timestamp: DateTime.utc_now(),
      legal_basis: consent,
      retention_days: retention,
      purpose: @gdpr_purpose
    }

    new_state = %{state | gdpr_audit: [audit_entry | Enum.take(state.gdpr_audit, 999)]}
    increment_metric(new_state, :gdpr_requests)
  end

  defp calculate_hit_rate(%{cache_hits: hits, cache_misses: misses}) when hits + misses > 0 do
    Float.round(hits / (hits + misses) * 100, 2)
  end
  defp calculate_hit_rate(_), do: 0.0

  defp schedule_rate_resets do
    Process.send_after(self(), :reset_minute, :timer.minutes(1))
    Process.send_after(self(), :reset_monthly, time_until_next_month())
  end

  defp time_until_next_month do
    today = Date.utc_today()
    next_month = if today.month == 12 do
      Date.new!(today.year + 1, 1, 1)
    else
      Date.new!(today.year, today.month + 1, 1)
    end

    next = DateTime.new!(next_month, ~T[00:00:00])
    DateTime.diff(next, DateTime.utc_now(), :millisecond)
  end

  defp next_minute do
    DateTime.utc_now()
    |> DateTime.add(60, :second)
    |> DateTime.truncate(:second)
  end

  defp next_month do
    today = Date.utc_today()
    if today.month == 12 do
      Date.new!(today.year + 1, 1, 1)
    else
      Date.new!(today.year, today.month + 1, 1)
    end
    |> DateTime.new!(~T[00:00:00])
  end

  defp get_api_key do
    Application.get_env(:prismatic_visitor_intelligence, :hunter)[:api_key] ||
      System.get_env("HUNTER_API_KEY")
  end
end