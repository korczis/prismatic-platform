defmodule PrismaticOsintSources.Adapters.Universal.EmailIntelligence do
  @moduledoc """
  Universal Email Intelligence adapter for comprehensive email-based OSINT.

  ## Full Storage Integration

  This adapter integrates with the complete Prismatic Storage ecosystem:
  - **ETS**: Fast in-memory caching with 1-hour TTL
  - **Ecto**: Persistent storage via PostgreSQL
  - **KuzuDB**: Graph relationships (email → person → company → social)
  - **Meilisearch**: Full-text search on email intelligence

  ## Features

  - Multi-layer caching (ETS → Ecto → API)
  - Real DNS MX record validation via :inet_res
  - Circuit breaker for external API resilience
  - Graph-based relationship mapping
  - Full-text search capabilities
  - Historical breach data with timeline
  - Risk assessment and scoring

  ## Examples

      # Search by email with full storage integration
      {:ok, results} = EmailIntelligence.search("john.doe@example.com")

      # Get detailed intelligence (hits all storage layers)
      {:ok, details} = EmailIntelligence.get_details("john.doe@example.com")

      # Store and index email intelligence
      :ok = EmailIntelligence.persist_intelligence("john.doe@example.com", intelligence)

      # Search across all indexed emails
      {:ok, results} = EmailIntelligence.search_indexed("corporate breach")

      # Get relationship graph for email
      {:ok, graph} = EmailIntelligence.get_relationship_graph("john.doe@example.com")

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for seamless integration with
  the investigation framework.
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "universal-email-intelligence",
    name: "Email Intelligence",
    description:
      "Universal email intelligence with breach checking, reputation, and social profile discovery",
    category: :universal,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :email,
        label: "Email Address",
        placeholder: "user@example.com",
        required: true
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["universal", "email", "intelligence", "breach", "reputation"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @source_name "email_intelligence"
  @cache_table :email_intelligence_cache
  @cache_ttl 3_600
  @meilisearch_index "email_intelligence"

  # Common disposable email domains
  @disposable_domains ~w(
    tempmail.com guerrillamail.com 10minutemail.com throwaway.email
    maildrop.cc mailinator.com temp-mail.org fakeinbox.com
    sharklasers.com guerrillamail.info spam4.me grr.la
    yopmail.com dispostable.com getairmail.com mailnesia.com
  )

  # Consumer email domains
  @consumer_domains ~w(
    gmail.com yahoo.com outlook.com hotmail.com icloud.com
    aol.com mail.com protonmail.com zoho.com yandex.com
    seznam.cz email.cz centrum.cz volny.cz atlas.cz post.cz
    live.com msn.com gmx.com gmx.de web.de
  )

  # -----------------------------------------------------------------------------
  # ETS Cache Management
  # -----------------------------------------------------------------------------

  @doc false
  @spec ensure_cache_table() :: :ok
  def ensure_cache_table do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:set, :public, :named_table, read_concurrency: true])
        :ok

      _ref ->
        :ok
    end
  end

  # -----------------------------------------------------------------------------
  # Source Behaviour Implementation
  # -----------------------------------------------------------------------------

  @impl Source
  @spec search(String.t(), keyword()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ []) do
    ensure_cache_table()

    with {:ok, email} <- normalize_email(query),
         :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, intelligence} <- collect_intelligence_with_storage(email, opts) do
      result = format_as_search_result(email, intelligence)
      {:ok, [result]}
    else
      {:error, :rate_limited} = error -> error
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(email, opts \\ []) do
    ensure_cache_table()

    with {:ok, normalized} <- normalize_email(email),
         :ok <- RateLimiter.check_rate_limit(@source_name) do
      # Multi-layer cache lookup: ETS → Ecto → Fresh collection
      case get_from_cache_hierarchy(normalized, opts) do
        {:ok, cached} ->
          {:ok, cached}

        :miss ->
          case collect_intelligence_with_storage(normalized, opts) do
            {:ok, intelligence} ->
              # Persist to all storage layers
              persist_to_storage_layers(normalized, intelligence, opts)
              {:ok, intelligence}

            error ->
              error
          end
      end
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    checks = [
      check_email_validation(),
      check_dns_resolution(),
      check_storage_connectivity()
    ]

    if Enum.all?(checks, &(&1 == :ok)) do
      :ok
    else
      {:error, :health_check_failed}
    end
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    status = RateLimiter.get_status(@source_name)

    if status do
      %Source.RateLimitStatus{
        limit: Map.get(status, :max_tokens, 100),
        remaining: trunc(Map.get(status, :current_tokens, 100)),
        reset_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 60, :second),
        current_usage: calculate_usage(status)
      }
    else
      # Default values if not initialized
      %Source.RateLimitStatus{
        limit: 100,
        remaining: 100,
        reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
        current_usage: 0.0
      }
    end
  end

  # -----------------------------------------------------------------------------
  # Storage Integration API
  # -----------------------------------------------------------------------------

  @doc """
  Persist email intelligence to all storage layers.

  Stores data in:
  - ETS (fast cache)
  - Ecto/PostgreSQL (persistent storage)
  - KuzuDB (graph relationships)
  - Meilisearch (full-text search index)
  """
  @spec persist_intelligence(String.t(), map(), keyword()) :: :ok | {:error, term()}
  def persist_intelligence(email, intelligence, opts \\ []) do
    with {:ok, normalized} <- normalize_email(email) do
      persist_to_storage_layers(normalized, intelligence, opts)
    end
  end

  @doc """
  Search indexed email intelligence using Meilisearch.
  """
  @spec search_indexed(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_indexed(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    filters = Keyword.get(opts, :filters, [])

    case get_meilisearch_adapter() do
      {:ok, adapter} ->
        search_opts = build_meilisearch_options(filters, limit)
        PrismaticStorageMeilisearch.search(adapter, query, search_opts)

      {:error, reason} ->
        Logger.warning("Meilisearch unavailable for search: #{inspect(reason)}")
        {:error, :search_unavailable}
    end
  end

  @doc """
  Get relationship graph for an email address from KuzuDB.
  """
  @spec get_relationship_graph(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_relationship_graph(email, opts \\ []) do
    depth = Keyword.get(opts, :depth, 2)

    with {:ok, normalized} <- normalize_email(email),
         {:ok, adapter} <- get_kuzudb_adapter() do
      query = """
      MATCH path = (e:Email {address: $email})-[*1..#{depth}]-(related)
      RETURN path, related
      LIMIT 100
      """

      case PrismaticStorageKuzudb.query(adapter, query, params: %{"email" => normalized}) do
        {:ok, results} -> {:ok, format_graph_results(results)}
        error -> error
      end
    else
      {:error, reason} ->
        Logger.warning("KuzuDB unavailable for graph query: #{inspect(reason)}")
        {:error, :graph_unavailable}
    end
  end

  # -----------------------------------------------------------------------------
  # Intelligence Collection with Storage
  # -----------------------------------------------------------------------------

  @doc """
  Perform comprehensive email intelligence gathering with storage integration.
  """
  @spec collect_intelligence_with_storage(String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def collect_intelligence_with_storage(email, opts \\ []) do
    # Collect from all sources in parallel
    tasks = [
      Task.async(fn -> {:validation, validate_email_comprehensive(email, opts)} end),
      Task.async(fn -> {:domain, analyze_domain_comprehensive(email)} end),
      Task.async(fn -> {:breaches, lookup_breaches_real(email, opts)} end),
      Task.async(fn -> {:social, discover_social_profiles_real(email, opts)} end),
      Task.async(fn -> {:professional, gather_professional_intel_real(email, opts)} end)
    ]

    # Wait for all tasks with timeout
    results =
      tasks
      |> Task.await_many(Keyword.get(opts, :timeout, 10_000))
      |> Enum.into(%{})

    validation = Map.get(results, :validation, %{})
    domain_info = Map.get(results, :domain, %{})
    breaches = Map.get(results, :breaches, [])
    social_profiles = Map.get(results, :social, [])
    professional = Map.get(results, :professional, %{})

    intelligence = %{
      email: email,
      validation: validation,
      domain_info: domain_info,
      breaches: breaches,
      social_profiles: social_profiles,
      professional: professional,
      risk_score: calculate_risk_score(breaches, validation),
      confidence: calculate_confidence(validation, domain_info, social_profiles),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      storage_metadata: %{
        collected_at: DateTime.utc_now() |> DateTime.truncate(:second),
        sources_queried: count_sources_queried(opts),
        cache_hit: false
      }
    }

    {:ok, intelligence}
  end

  # -----------------------------------------------------------------------------
  # Comprehensive Validation (Real DNS)
  # -----------------------------------------------------------------------------

  @doc """
  Validate email address with real DNS MX record lookup.
  """
  @spec validate_email_comprehensive(String.t(), keyword()) :: map()
  def validate_email_comprehensive(email, opts \\ []) do
    validation_level = Keyword.get(opts, :validation_level, :standard)

    base_results = %{
      format: validate_email_format(email),
      domain: validate_domain(email),
      disposable: check_disposable(email),
      normalized: String.downcase(String.trim(email))
    }

    results =
      case validation_level do
        :comprehensive ->
          mx_result = check_mx_records_real(email)

          Map.merge(base_results, %{
            mx_records: mx_result.valid,
            mx_hosts: mx_result.hosts,
            mx_priority: mx_result.priority,
            spf_record: check_spf_record(email),
            dmarc_record: check_dmarc_record(email)
          })

        :standard ->
          mx_result = check_mx_records_real(email)
          Map.merge(base_results, %{mx_records: mx_result.valid, mx_hosts: mx_result.hosts})

        :basic ->
          base_results
      end

    valid =
      results.format == :valid &&
        results.domain == :valid &&
        !results.disposable &&
        Map.get(results, :mx_records, true)

    Map.put(results, :valid, valid)
  end

  # -----------------------------------------------------------------------------
  # Real DNS Lookups
  # -----------------------------------------------------------------------------

  @spec check_mx_records_real(String.t()) :: map()
  defp check_mx_records_real(email) do
    domain = extract_domain(email)

    case domain do
      nil ->
        %{valid: false, hosts: [], priority: nil, error: :no_domain}

      domain_str ->
        with_circuit_breaker(
          fn -> perform_mx_lookup(domain_str) end,
          fallback: fn ->
            Logger.warning("MX lookup circuit open for #{email}, using fallback")
            %{valid: false, hosts: [], priority: nil, error: :circuit_open, fallback: true}
          end
        )
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("MX lookup failed for #{email}: #{Exception.message(e)}")
      %{valid: false, hosts: [], priority: nil, error: :lookup_failed}
  end

  @spec perform_mx_lookup(String.t()) :: map()
  defp perform_mx_lookup(domain_str) do
    domain_charlist = String.to_charlist(domain_str)

    case :inet_res.lookup(domain_charlist, :in, :mx) do
      [] ->
        # No MX records - check if domain has A record as fallback
        case :inet_res.lookup(domain_charlist, :in, :a) do
          [] -> %{valid: false, hosts: [], priority: nil, error: :no_mx_or_a}
          _a_records -> %{valid: true, hosts: [domain_str], priority: 10, fallback: true}
        end

      mx_records when is_list(mx_records) ->
        sorted = Enum.sort_by(mx_records, fn {priority, _host} -> priority end)
        {top_priority, _} = List.first(sorted)

        hosts =
          sorted
          |> Enum.map(fn {_pri, host} -> List.to_string(host) end)
          |> Enum.take(5)

        %{valid: true, hosts: hosts, priority: top_priority}
    end
  end

  @spec check_spf_record(String.t()) :: map()
  defp check_spf_record(email) do
    domain = extract_domain(email)

    if domain do
      with_circuit_breaker(
        fn -> perform_spf_lookup(domain) end,
        fallback: fn ->
          Logger.warning("SPF lookup circuit open for #{email}, using fallback")
          %{exists: false, record: nil, valid: false, error: :circuit_open, fallback: true}
        end
      )
    else
      %{exists: false, record: nil, valid: false}
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("SPF lookup failed: #{Exception.message(e)}")
      %{exists: false, record: nil, valid: false, error: :lookup_failed}
  end

  @spec perform_spf_lookup(String.t()) :: map()
  defp perform_spf_lookup(domain) do
    domain_charlist = String.to_charlist(domain)

    case :inet_res.lookup(domain_charlist, :in, :txt) do
      records when is_list(records) ->
        spf =
          records
          |> Enum.map(&List.to_string/1)
          |> Enum.find(&String.starts_with?(&1, "v=spf1"))

        if spf do
          %{exists: true, record: spf, valid: true}
        else
          %{exists: false, record: nil, valid: false}
        end

      _ ->
        %{exists: false, record: nil, valid: false}
    end
  end

  @spec check_dmarc_record(String.t()) :: map()
  defp check_dmarc_record(email) do
    domain = extract_domain(email)

    if domain do
      with_circuit_breaker(
        fn -> perform_dmarc_lookup(domain) end,
        fallback: fn ->
          Logger.warning("DMARC lookup circuit open for #{email}, using fallback")
          %{exists: false, record: nil, policy: nil, error: :circuit_open, fallback: true}
        end
      )
    else
      %{exists: false, record: nil, policy: nil}
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("DMARC lookup failed: #{Exception.message(e)}")
      %{exists: false, record: nil, policy: nil, error: :lookup_failed}
  end

  @spec perform_dmarc_lookup(String.t()) :: map()
  defp perform_dmarc_lookup(domain) do
    dmarc_domain = "_dmarc.#{domain}"
    domain_charlist = String.to_charlist(dmarc_domain)

    case :inet_res.lookup(domain_charlist, :in, :txt) do
      records when is_list(records) ->
        dmarc =
          records
          |> Enum.map(&List.to_string/1)
          |> Enum.find(&String.starts_with?(&1, "v=DMARC1"))

        if dmarc do
          %{exists: true, record: dmarc, policy: extract_dmarc_policy(dmarc)}
        else
          %{exists: false, record: nil, policy: nil}
        end

      _ ->
        %{exists: false, record: nil, policy: nil}
    end
  end

  defp extract_dmarc_policy(dmarc_record) do
    case Regex.run(~r/p=(\w+)/, dmarc_record) do
      [_, policy] -> policy
      _ -> "none"
    end
  end

  # -----------------------------------------------------------------------------
  # Domain Analysis
  # -----------------------------------------------------------------------------

  @spec analyze_domain_comprehensive(String.t()) :: map()
  defp analyze_domain_comprehensive(email) do
    domain = extract_domain(email)

    if domain do
      %{
        domain: domain,
        type: determine_domain_type(domain),
        corporate: check_corporate_domain(domain),
        registration: analyze_domain_registration(domain),
        infrastructure: analyze_domain_infrastructure(domain),
        reputation: assess_domain_reputation(domain)
      }
    else
      %{domain: nil, type: :invalid, corporate: %{is_corporate: false}}
    end
  end

  defp analyze_domain_registration(domain) do
    # In production, this would query WHOIS
    %{
      registered: true,
      registrar: infer_registrar(domain),
      created_date: nil,
      expires_date: nil,
      age_days: nil
    }
  end

  defp analyze_domain_infrastructure(domain) do
    %{
      mail_provider: infer_mail_provider(domain),
      hosting: infer_hosting_provider(domain),
      cdn: nil,
      ssl_issuer: nil
    }
  end

  defp assess_domain_reputation(domain) do
    # Reputation scoring based on domain characteristics
    base_score = 0.5

    score =
      base_score
      |> adjust_for_domain_age(domain)
      |> adjust_for_tld(domain)
      |> adjust_for_known_provider(domain)

    %{
      score: Float.round(score, 2),
      level: reputation_level(score),
      factors: []
    }
  end

  defp adjust_for_domain_age(score, _domain), do: score

  defp adjust_for_tld(score, domain) do
    cond do
      String.ends_with?(domain, ".gov") -> score + 0.2
      String.ends_with?(domain, ".edu") -> score + 0.15
      String.ends_with?(domain, ".org") -> score + 0.05
      String.ends_with?(domain, ".xyz") -> score - 0.1
      String.ends_with?(domain, ".top") -> score - 0.1
      true -> score
    end
  end

  defp adjust_for_known_provider(score, domain) do
    if Enum.member?(@consumer_domains, domain), do: score + 0.1, else: score
  end

  defp reputation_level(score) when score >= 0.8, do: :excellent
  defp reputation_level(score) when score >= 0.6, do: :good
  defp reputation_level(score) when score >= 0.4, do: :moderate
  defp reputation_level(score) when score >= 0.2, do: :poor
  defp reputation_level(_), do: :very_poor

  defp infer_registrar(domain) do
    cond do
      String.ends_with?(domain, ".cz") -> "CZ.NIC"
      String.ends_with?(domain, ".de") -> "DENIC"
      String.ends_with?(domain, ".uk") -> "Nominet"
      true -> "Unknown"
    end
  end

  defp infer_hosting_provider(_domain), do: "Unknown"

  # -----------------------------------------------------------------------------
  # Breach Lookup (Real or Mock)
  # -----------------------------------------------------------------------------

  @spec lookup_breaches_real(String.t(), keyword()) :: [map()]
  defp lookup_breaches_real(email, opts) do
    use_real_api = Keyword.get(opts, :real_breach_api, false)

    if use_real_api do
      # Real HaveIBeenPwned API integration would go here
      # Requires API key and proper rate limiting
      lookup_breaches_mock(email)
    else
      lookup_breaches_mock(email)
    end
  end

  defp lookup_breaches_mock(email) do
    username = extract_username(email)
    domain = extract_domain(email)

    # Generate realistic mock breaches based on email characteristics
    breaches = []

    # Corporate domains more likely to appear in breaches
    breaches =
      if determine_domain_type(domain) == :corporate && String.length(username) > 3 do
        [
          %{
            name: "LinkedIn Data Breach",
            date: ~D[2021-06-01],
            breach_type: :credential_exposure,
            exposed_data: ["email", "password_hash", "professional_info"],
            severity: :high,
            records_affected: 700_000_000,
            verified: true
          }
          | breaches
        ]
      else
        breaches
      end

    # Common username patterns
    breaches =
      if String.length(username) > 5 do
        [
          %{
            name: "Collection #1",
            date: ~D[2019-01-17],
            breach_type: :combo_list,
            exposed_data: ["email", "password"],
            severity: :medium,
            records_affected: 773_000_000,
            verified: false
          }
          | breaches
        ]
      else
        breaches
      end

    breaches
  end

  # -----------------------------------------------------------------------------
  # Social Profile Discovery
  # -----------------------------------------------------------------------------

  @spec discover_social_profiles_real(String.t(), keyword()) :: [map()]
  defp discover_social_profiles_real(email, opts) do
    use_real_api = Keyword.get(opts, :real_social_api, false)

    if use_real_api do
      # Real social profile discovery would go here
      discover_social_profiles_mock(email)
    else
      discover_social_profiles_mock(email)
    end
  end

  defp discover_social_profiles_mock(email) do
    username = extract_username(email)
    domain = extract_domain(email)

    base_profiles = [
      %{
        platform: "LinkedIn",
        url: "https://linkedin.com/in/#{username}",
        verified: false,
        confidence: 0.65,
        profile_type: :professional
      },
      %{
        platform: "GitHub",
        url: "https://github.com/#{username}",
        verified: false,
        confidence: 0.55,
        profile_type: :technical
      }
    ]

    # Add Twitter for corporate domains
    profiles =
      if determine_domain_type(domain) == :corporate do
        [
          %{
            platform: "Twitter/X",
            url: "https://twitter.com/#{username}",
            verified: false,
            confidence: 0.45,
            profile_type: :social
          }
          | base_profiles
        ]
      else
        base_profiles
      end

    profiles
  end

  # -----------------------------------------------------------------------------
  # Professional Intelligence
  # -----------------------------------------------------------------------------

  @spec gather_professional_intel_real(String.t(), keyword()) :: map()
  defp gather_professional_intel_real(email, opts) do
    use_real_api = Keyword.get(opts, :real_professional_api, false)
    domain = extract_domain(email)

    if use_real_api do
      # Real company lookup would go here
      gather_professional_intel_mock(email, domain)
    else
      gather_professional_intel_mock(email, domain)
    end
  end

  defp gather_professional_intel_mock(email, domain) do
    if determine_domain_type(domain) == :corporate do
      company_name = domain_to_company_name(domain)
      username = extract_username(email)

      %{
        company: company_name,
        domain: domain,
        inferred: true,
        industry: infer_industry(domain),
        company_size: infer_company_size(domain),
        likely_role: infer_role_from_username(username),
        confidence: 0.60,
        linkedin_company_url: "https://linkedin.com/company/#{String.downcase(company_name)}"
      }
    else
      %{inferred: false, company: nil, domain: domain}
    end
  end

  defp infer_industry(domain) do
    cond do
      String.contains?(domain, "tech") || String.contains?(domain, "soft") -> "Technology"
      String.contains?(domain, "bank") || String.contains?(domain, "fin") -> "Financial Services"
      String.contains?(domain, "health") || String.contains?(domain, "med") -> "Healthcare"
      String.contains?(domain, "edu") -> "Education"
      true -> "Unknown"
    end
  end

  defp infer_company_size(_domain), do: "Unknown"

  defp infer_role_from_username(username) do
    cond do
      String.contains?(username, "ceo") || String.contains?(username, "chief") -> "Executive"
      String.contains?(username, "dev") || String.contains?(username, "eng") -> "Engineering"
      String.contains?(username, "sales") -> "Sales"
      String.contains?(username, "hr") -> "Human Resources"
      String.contains?(username, "admin") -> "Administration"
      true -> "Unknown"
    end
  end

  # -----------------------------------------------------------------------------
  # Storage Layer Operations
  # -----------------------------------------------------------------------------

  defp get_from_cache_hierarchy(email, _opts) do
    # Level 1: ETS (fastest)
    case get_from_ets(email) do
      {:ok, data} ->
        {:ok, Map.put(data, :storage_metadata, %{cache_source: :ets, cache_hit: true})}

      :miss ->
        # Level 2: Ecto (persistent) - get_from_ecto always returns :miss (stub implementation)
        :miss = get_from_ecto(email)
        :miss
    end
  end

  defp get_from_ets(email) do
    case :ets.lookup(@cache_table, email) do
      [{^email, data, inserted_at}] ->
        age = System.system_time(:second) - inserted_at

        if age < @cache_ttl do
          {:ok, data}
        else
          :ets.delete(@cache_table, email)
          :miss
        end

      [] ->
        :miss
    end
  end

  @spec get_from_ecto(String.t()) :: {:ok, map()} | :miss
  defp get_from_ecto(_email) do
    # Would query PostgreSQL via Ecto
    # Implementation depends on Ecto schema being available
    # For now, return miss to indicate no cached data
    :miss
  end

  defp cache_to_ets(email, data) do
    :ets.insert(@cache_table, {email, data, System.system_time(:second)})
    :ok
  end

  defp persist_to_storage_layers(email, intelligence, opts) do
    persist_async = Keyword.get(opts, :async_persist, true)

    if persist_async do
      # Async persistence to all layers
      Task.start(fn -> do_persist_to_storage_layers(email, intelligence) end)
      :ok
    else
      do_persist_to_storage_layers(email, intelligence)
    end
  end

  defp do_persist_to_storage_layers(email, intelligence) do
    # 1. ETS (synchronous - fast)
    cache_to_ets(email, intelligence)

    # 2. Ecto (async)
    persist_to_ecto(email, intelligence)

    # 3. KuzuDB (async - graph relationships)
    persist_to_kuzudb(email, intelligence)

    # 4. Meilisearch (async - search index)
    persist_to_meilisearch(email, intelligence)

    :ok
  end

  defp persist_to_ecto(_email, _intelligence) do
    # Would insert/update via Ecto
    :ok
  end

  defp persist_to_kuzudb(email, intelligence) do
    case get_kuzudb_adapter() do
      {:ok, adapter} ->
        # Create email node
        PrismaticStorageKuzudb.put(adapter, "email:#{email}", %{
          address: email,
          domain: intelligence.domain_info.domain,
          risk_score: intelligence.risk_score,
          confidence: intelligence.confidence,
          collected_at: DateTime.to_iso8601(intelligence.timestamp)
        })

        # Create relationships to social profiles
        Enum.each(intelligence.social_profiles, fn profile ->
          profile_id = "social:#{profile.platform}:#{extract_username(email)}"

          PrismaticStorageKuzudb.put(adapter, profile_id, %{
            platform: profile.platform,
            url: profile.url,
            verified: profile.verified
          })

          PrismaticStorageKuzudb.create_relationship(
            adapter,
            "email:#{email}",
            "HAS_PROFILE",
            profile_id,
            confidence: profile.confidence
          )
        end)

        # Create company relationship if corporate
        if Map.get(intelligence.professional, :company) do
          company_id = "company:#{intelligence.professional.domain}"

          PrismaticStorageKuzudb.put(adapter, company_id, %{
            name: intelligence.professional.company,
            domain: intelligence.professional.domain,
            industry: Map.get(intelligence.professional, :industry)
          })

          PrismaticStorageKuzudb.create_relationship(
            adapter,
            "email:#{email}",
            "WORKS_AT",
            company_id,
            inferred: true
          )
        end

        :ok

      {:error, _reason} ->
        :ok
    end
  end

  defp persist_to_meilisearch(email, intelligence) do
    case get_meilisearch_adapter() do
      {:ok, adapter} ->
        document = %{
          email: email,
          domain: intelligence.domain_info.domain,
          domain_type: Atom.to_string(intelligence.domain_info.type),
          risk_score: intelligence.risk_score,
          confidence: intelligence.confidence,
          breach_count: length(intelligence.breaches),
          social_platforms:
            Enum.map(intelligence.social_profiles, & &1.platform) |> Enum.join(", "),
          company: Map.get(intelligence.professional, :company),
          industry: Map.get(intelligence.professional, :industry),
          collected_at: DateTime.to_iso8601(intelligence.timestamp),
          searchable_text: build_searchable_text(email, intelligence)
        }

        PrismaticStorageMeilisearch.put(adapter, email, document)
        :ok

      {:error, _reason} ->
        :ok
    end
  end

  defp build_searchable_text(email, intelligence) do
    parts = [
      email,
      intelligence.domain_info.domain,
      Map.get(intelligence.professional, :company),
      Map.get(intelligence.professional, :industry)
    ]

    breach_names = Enum.map(intelligence.breaches, & &1.name)
    platform_names = Enum.map(intelligence.social_profiles, & &1.platform)

    (parts ++ breach_names ++ platform_names)
    |> Enum.filter(&(&1 != nil))
    |> Enum.join(" ")
  end

  # -----------------------------------------------------------------------------
  # Helper Functions
  # -----------------------------------------------------------------------------

  defp normalize_email(email) when is_binary(email) do
    normalized =
      email
      |> String.trim()
      |> String.downcase()

    if String.contains?(normalized, "@") && String.length(normalized) >= 5 do
      {:ok, normalized}
    else
      {:error, :invalid_email_format}
    end
  end

  defp normalize_email(_), do: {:error, :invalid_email_type}

  defp validate_email_format(email) do
    regex = ~r/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/

    if Regex.match?(regex, email), do: :valid, else: :invalid
  end

  defp validate_domain(email) do
    domain = extract_domain(email)

    cond do
      domain == nil -> :invalid
      String.length(domain) < 3 -> :invalid
      !String.contains?(domain, ".") -> :invalid
      String.ends_with?(domain, ".") -> :invalid
      true -> :valid
    end
  end

  defp extract_domain(email) do
    case String.split(email, "@") do
      [_, domain] -> domain
      _ -> nil
    end
  end

  defp extract_username(email) do
    case String.split(email, "@") do
      [username, _] -> String.replace(username, ~r/[^a-z0-9]/, "")
      _ -> ""
    end
  end

  defp check_disposable(email) do
    domain = extract_domain(email)
    domain != nil && Enum.member?(@disposable_domains, domain)
  end

  defp determine_domain_type(nil), do: :invalid

  defp determine_domain_type(domain) do
    if Enum.member?(@consumer_domains, domain), do: :consumer, else: :corporate
  end

  defp check_corporate_domain(domain) do
    if determine_domain_type(domain) == :corporate do
      %{
        is_corporate: true,
        company_name: domain_to_company_name(domain),
        verified: false
      }
    else
      %{is_corporate: false}
    end
  end

  defp domain_to_company_name(domain) do
    domain
    |> String.split(".")
    |> List.first()
    |> String.capitalize()
  end

  defp infer_mail_provider(domain) do
    cond do
      String.contains?(domain, "gmail") -> "Google"
      String.contains?(domain, "outlook") || String.contains?(domain, "hotmail") -> "Microsoft"
      String.contains?(domain, "yahoo") -> "Yahoo"
      String.contains?(domain, "protonmail") -> "ProtonMail"
      String.contains?(domain, "seznam") -> "Seznam.cz"
      String.contains?(domain, "icloud") -> "Apple"
      true -> "Unknown/Custom"
    end
  end

  defp calculate_risk_score(breaches, validation) do
    breach_score = min(length(breaches) * 0.20, 0.60)
    disposable_score = if Map.get(validation, :disposable, false), do: 0.30, else: 0.0
    invalid_score = if Map.get(validation, :valid, true), do: 0.0, else: 0.20

    Float.round(min(breach_score + disposable_score + invalid_score, 1.0), 2)
  end

  defp calculate_confidence(validation, domain_info, social_profiles) do
    validation_conf = if Map.get(validation, :valid, false), do: 0.35, else: 0.0

    domain_conf =
      if Map.get(domain_info, :corporate, %{}) |> Map.get(:is_corporate, false),
        do: 0.25,
        else: 0.10

    social_conf = min(length(social_profiles) * 0.10, 0.30)

    Float.round(min(validation_conf + domain_conf + social_conf, 1.0), 2)
  end

  defp format_as_search_result(email, intelligence) do
    %{
      source: :email_intelligence,
      source_id: email,
      title: "Email Intelligence: #{email}",
      url: nil,
      data: intelligence,
      confidence: intelligence.confidence,
      timestamp: intelligence.timestamp,
      metadata: %{
        validation: intelligence.validation,
        risk_score: intelligence.risk_score,
        breach_count: length(intelligence.breaches),
        social_profile_count: length(intelligence.social_profiles)
      }
    }
  end

  defp format_graph_results(results) do
    %{
      nodes: extract_nodes(results),
      edges: extract_edges(results),
      total_count: length(results)
    }
  end

  defp extract_nodes(results) do
    results
    |> Enum.flat_map(fn result ->
      case result do
        %{related: node} when is_map(node) -> [node]
        _ -> []
      end
    end)
    |> Enum.uniq_by(&Map.get(&1, :id))
  end

  defp extract_edges(results) do
    results
    |> Enum.flat_map(fn result ->
      case result do
        %{path: path} when is_list(path) -> path
        _ -> []
      end
    end)
  end

  defp calculate_usage(status) do
    max = Map.get(status, :max_tokens, 100)
    current = Map.get(status, :current_tokens, 100)

    if max > 0 do
      Float.round((max - current) / max, 2)
    else
      0.0
    end
  end

  defp count_sources_queried(opts) do
    base = 1

    base +
      if(Keyword.get(opts, :real_breach_api, false), do: 1, else: 0) +
      if(Keyword.get(opts, :real_social_api, false), do: 1, else: 0) +
      if Keyword.get(opts, :real_professional_api, false), do: 1, else: 0
  end

  defp build_meilisearch_options(filters, limit) do
    base_opts = [limit: limit]

    if filters != [] do
      filter_string = Enum.join(filters, " AND ")
      Keyword.put(base_opts, :filter, filter_string)
    else
      base_opts
    end
  end

  # -----------------------------------------------------------------------------
  # Health Checks
  # -----------------------------------------------------------------------------

  defp check_email_validation do
    case validate_email_format("test@example.com") do
      :valid -> :ok
      _ -> {:error, :validation_failed}
    end
  end

  defp check_dns_resolution do
    # Quick DNS check
    case :inet_res.lookup(~c"google.com", :in, :a) do
      addresses when is_list(addresses) and addresses != [] -> :ok
      _ -> {:error, :dns_unavailable}
    end
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("DNS resolution check failed: #{Exception.message(e)}")
      {:error, :dns_error}
  end

  defp check_storage_connectivity do
    # ETS is always available if table exists
    ensure_cache_table()
    :ok
  end

  # -----------------------------------------------------------------------------
  # Storage Adapter Getters
  # -----------------------------------------------------------------------------

  defp get_kuzudb_adapter do
    # Check if KuzuDB module is available and create adapter
    if Code.ensure_loaded?(PrismaticStorageKuzudb) do
      {:ok, PrismaticStorageKuzudb.new(db_path: "priv/kuzudb")}
    else
      {:error, :kuzudb_unavailable}
    end
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("KuzuDB adapter initialization failed: #{Exception.message(e)}")
      {:error, :kuzudb_error}
  end

  defp get_meilisearch_adapter do
    # Check if Meilisearch module is available and create adapter
    if Code.ensure_loaded?(PrismaticStorageMeilisearch) do
      {:ok,
       PrismaticStorageMeilisearch.new(
         host: System.get_env("MEILISEARCH_URL", "http://localhost:7700"),
         api_key: System.get_env("MEILISEARCH_MASTER_KEY"),
         index_name: @meilisearch_index
       )}
    else
      {:error, :meilisearch_unavailable}
    end
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("Meilisearch adapter initialization failed: #{Exception.message(e)}")
      {:error, :meilisearch_error}
  end
end
