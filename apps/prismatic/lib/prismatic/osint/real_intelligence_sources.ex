defmodule Prismatic.OSINT.RealIntelligenceSources do
  @moduledoc """
  Real Intelligence Sources Integration for Golden Path Investigation.

  This module bridges the Golden Path Investigation pipeline with actual live
  OSINT data sources and intelligence APIs, replacing mock data with real
  intelligence for production use.

  ## Intelligence Sources (Priority Order)

  ### P0 - Critical (Must Have)
  - **HaveIBeenPwned**: Email breach database (requires HIBP_API_KEY)
  - **Czech ARES**: Business registry for ICO lookup
  - **Email Validation**: MX records, SMTP validation, DNS analysis

  ### P1 - High Impact
  - **Czech Justice.cz**: Commercial register, insolvency (ISIR)
  - **DNS Intelligence**: WHOIS, passive DNS, SSL certificates
  - **Domain Reputation**: Age analysis, hosting infrastructure

  ### P2 - Enhanced Intelligence
  - **Social Profile Discovery**: LinkedIn, GitHub, Twitter indicators
  - **Professional Intelligence**: Company affiliation, industry

  ## Architecture

  ```
  Golden Path Investigation
        |
        v
  RealIntelligenceSources.gather_intelligence/2
        |
        +-- Email Intelligence (HaveIBeenPwned, DNS, validation)
        +-- Czech Business Intelligence (ARES, Justice.cz, ISIR)
        +-- Domain Intelligence (WHOIS, DNS, SSL)
        +-- Risk Assessment (Aggregate scoring)
        |
        v
  Unified Intelligence Response
  ```

  ## Configuration

  Set environment variables for external APIs:

      HIBP_API_KEY=your_hibp_api_key          # HaveIBeenPwned
      VIRUSTOTAL_API_KEY=your_vt_key          # Domain/IP reputation (optional)
      SHODAN_API_KEY=your_shodan_key          # Infrastructure intel (optional)

  ## Usage

      # Gather intelligence for an email
      {:ok, intel} = RealIntelligenceSources.gather_intelligence(
        "jan.novak@example.com",
        :email
      )

      # Gather intelligence for a Czech company
      {:ok, intel} = RealIntelligenceSources.gather_intelligence(
        "12345678",
        :ico
      )

  ## Response Structure

      %{
        identifier: "jan.novak@example.com",
        identifier_type: :email,
        gathered_at: ~U[2025-12-08 10:00:00Z],
        sources_queried: [:hibp, :dns, :ares, ...],
        intelligence: %{
          email: %{breaches: [...], validation: %{...}},
          business: %{ico: "...", name: "...", status: :active},
          domain: %{whois: %{...}, dns: %{...}},
          risk: %{score: 0.35, level: :medium, factors: [...]}
        },
        confidence: 0.85,
        metadata: %{...}
      }
  """

  require Logger

  alias Prismatic.Agents.Osint.EmailIntelligence
  alias Prismatic.OSINT.Sources.EmailIntelligenceAdapter
  alias Prismatic.Registries.AresClient
  alias Prismatic.Registries.JusticeClient

  @type target_identifier :: String.t()
  @type identifier_type :: :email | :ico | :domain | :ip | :phone | :person
  @type intelligence_result :: {:ok, map()} | {:error, term()}
  @type gather_opts :: [timeout: pos_integer(), skip_sources: [atom()]]

  # Default timeouts
  @default_timeout 30_000

  # Rate limiting (conservative)
  @rate_limit_delay 100

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Gathers comprehensive intelligence from all available real sources.

  This is the main entry point for Golden Path Intelligence collection.

  ## Parameters

    - `identifier` - The target identifier (email, ICO, domain, etc.)
    - `identifier_type` - Type of identifier (:email, :ico, :domain, :ip, :phone)
    - `opts` - Options:
      - `:timeout` - Maximum execution time (default: 30_000ms)
      - `:skip_sources` - List of sources to skip

  ## Returns

    - `{:ok, intelligence}` - Comprehensive intelligence response
    - `{:error, reason}` - Error with reason

  ## Examples

      # Email investigation
      {:ok, intel} = RealIntelligenceSources.gather_intelligence(
        "jan.novak@company.cz",
        :email
      )

      # Czech company investigation
      {:ok, intel} = RealIntelligenceSources.gather_intelligence(
        "12345678",
        :ico
      )
  """
  @spec gather_intelligence(identifier(), identifier_type(), gather_opts()) ::
          intelligence_result()
  def gather_intelligence(identifier, identifier_type, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    skip_sources = Keyword.get(opts, :skip_sources, [])

    Logger.info("[RealIntelligenceSources] Starting intelligence gathering",
      identifier: mask_identifier(identifier),
      type: identifier_type
    )

    # Select intelligence gathering strategy based on identifier type
    result =
      case identifier_type do
        :email -> gather_email_intelligence(identifier, skip_sources, timeout)
        :ico -> gather_czech_business_intelligence(identifier, skip_sources, timeout)
        :domain -> gather_domain_intelligence(identifier, skip_sources, timeout)
        :ip -> gather_ip_intelligence(identifier, skip_sources, timeout)
        :phone -> gather_phone_intelligence(identifier, skip_sources, timeout)
        :person -> gather_person_intelligence(identifier, skip_sources, timeout)
        _ -> {:error, {:unsupported_identifier_type, identifier_type}}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, intelligence} ->
        Logger.info("[RealIntelligenceSources] Intelligence gathering complete",
          identifier: mask_identifier(identifier),
          duration_ms: duration,
          sources_count: length(Map.get(intelligence, :sources_queried, []))
        )

        {:ok, Map.put(intelligence, :duration_ms, duration)}

      {:error, reason} = error ->
        Logger.warning("[RealIntelligenceSources] Intelligence gathering failed",
          identifier: mask_identifier(identifier),
          reason: inspect(reason),
          duration_ms: duration
        )

        error
    end
  end

  @doc """
  Checks which intelligence sources are currently available and configured.

  ## Returns

  Map with source availability status:

      %{
        hibp: true,
        ares: true,
        justice: true,
        dns: true,
        virustotal: false,
        shodan: false
      }
  """
  @spec check_source_availability() :: map()
  def check_source_availability do
    %{
      hibp: hibp_configured?(),
      # ARES is public API, always available
      ares: true,
      # Justice.cz is public
      justice: true,
      # DNS resolution always available
      dns: true,
      virustotal: virustotal_configured?(),
      shodan: shodan_configured?()
    }
  end

  @doc """
  Returns list of supported identifier types.
  """
  @spec supported_types() :: [identifier_type()]
  def supported_types do
    [:email, :ico, :domain, :ip, :phone, :person]
  end

  # ============================================================================
  # EMAIL INTELLIGENCE
  # ============================================================================

  defp gather_email_intelligence(email, skip_sources, timeout) do
    tasks =
      [
        {:hibp, Task.async(fn -> fetch_hibp_breaches(email) end)},
        {:validation, Task.async(fn -> validate_email(email) end)},
        {:domain_intel, Task.async(fn -> fetch_domain_info(email) end)},
        {:adapter_intel, Task.async(fn -> fetch_adapter_intelligence(email) end)}
      ]
      |> Enum.reject(fn {source, _} -> source in skip_sources end)

    results = await_tasks(tasks, timeout)

    # Extract domain for additional checks
    domain = extract_domain(email)

    # Build comprehensive email intelligence
    hibp_data = get_result(results, :hibp)
    validation_data = get_result(results, :validation)
    domain_data = get_result(results, :domain_intel)
    adapter_data = get_result(results, :adapter_intel)

    intelligence = %{
      identifier: email,
      identifier_type: :email,
      gathered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      sources_queried: extract_successful_sources(results),
      intelligence: %{
        email: %{
          address: email,
          domain: domain,
          breaches: extract_breaches(hibp_data, adapter_data),
          breach_count: count_breaches(hibp_data, adapter_data),
          validation: validation_data,
          domain_info: domain_data,
          professional_info: Map.get(adapter_data, :professional, %{})
        },
        risk: calculate_email_risk(hibp_data, validation_data, adapter_data)
      },
      confidence: calculate_confidence(results),
      metadata: %{
        sources_checked: Keyword.keys(tasks),
        hibp_enabled: hibp_configured?(),
        real_data: true
      }
    }

    {:ok, intelligence}
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.warning("[RealIntelligenceSources] Email intelligence failed: #{inspect(e)}")
      {:error, {:email_intelligence_failed, e}}
  end

  defp fetch_hibp_breaches(email) do
    if hibp_configured?() do
      case EmailIntelligence.execute(email, %{check_breaches: true}) do
        {:ok, result} ->
          breaches = get_in(result, [:data, :breaches]) || []
          {:ok, %{breaches: breaches, source: :hibp_real}}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:ok, %{breaches: [], source: :hibp_unavailable, note: "HIBP_API_KEY not configured"}}
    end
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.warning("[RealIntelligenceSources] HIBP check failed: #{inspect(e)}")
      {:error, :hibp_failed}
  end

  defp validate_email(email) do
    domain = extract_domain(email)

    # Check MX records
    mx_valid = check_mx_records(domain)

    # Check SPF and DKIM
    txt_records = get_txt_records(domain)
    has_spf = Enum.any?(txt_records, &String.contains?(&1, "v=spf1"))
    has_dkim = check_dkim(domain)

    {:ok,
     %{
       valid_format: valid_email_format?(email),
       mx_records: mx_valid,
       has_spf: has_spf,
       has_dkim: has_dkim,
       domain: domain,
       is_disposable: check_disposable_domain(domain),
       is_free_provider: check_free_provider(domain)
     }}
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] ->
      {:ok, %{valid_format: valid_email_format?(email), error: :validation_failed}}
  end

  defp fetch_domain_info(email) do
    domain = extract_domain(email)

    nameservers = get_nameservers(domain)
    mx_records = get_mx_record_hosts(domain)

    {:ok,
     %{
       domain: domain,
       nameservers: nameservers,
       mx_hosts: mx_records,
       provider: detect_email_provider(domain, mx_records),
       infrastructure: detect_infrastructure(nameservers)
     }}
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] ->
      {:ok, %{domain: extract_domain(email), error: :lookup_failed}}
  end

  defp fetch_adapter_intelligence(email) do
    case EmailIntelligenceAdapter.collect(email, %{}) do
      {:ok, result} -> {:ok, result}
      {:error, _} -> {:ok, %{}}
    end
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] -> {:ok, %{}}
  end

  # ============================================================================
  # CZECH BUSINESS INTELLIGENCE
  # ============================================================================

  defp gather_czech_business_intelligence(ico, skip_sources, timeout) do
    tasks =
      [
        {:ares, Task.async(fn -> fetch_ares_data(ico) end)},
        {:justice_commercial, Task.async(fn -> fetch_justice_commercial(ico) end)},
        {:justice_insolvency, Task.async(fn -> fetch_justice_insolvency(ico) end)}
      ]
      |> Enum.reject(fn {source, _} -> source in skip_sources end)

    results = await_tasks(tasks, timeout)

    ares_data = get_result(results, :ares)
    commercial_data = get_result(results, :justice_commercial)
    insolvency_data = get_result(results, :justice_insolvency)
    sources_failed = failed_sources(results)
    insolvency_checked = match?({:ok, _}, Keyword.get(results, :justice_insolvency))

    # Extract company name for additional searches
    company_name =
      get_in(ares_data, [:business_name]) ||
        get_in(ares_data, [:name]) ||
        get_in(commercial_data, [:basic_info, :name])

    intelligence = %{
      identifier: ico,
      identifier_type: :ico,
      gathered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      sources_queried: extract_successful_sources(results),
      # Sources that were asked and could not be read, with the reason. A
      # field fed by one of these is empty because nothing is known.
      sources_failed: sources_failed,
      intelligence: %{
        business: %{
          ico: ico,
          name: company_name,
          dic: get_in(ares_data, [:dic]),
          legal_form: get_in(ares_data, [:legal_form]),
          address: get_in(ares_data, [:registered_address]),
          status: get_in(ares_data, [:legal_status]) || :unknown,
          establishment_date: get_in(ares_data, [:establishment_date]),
          termination_date: get_in(ares_data, [:termination_date]),
          economic_activities: get_in(ares_data, [:economic_activities]) || []
        },
        legal: %{
          commercial_register: commercial_data,
          insolvency: insolvency_data,
          insolvency_checked: insolvency_checked,
          # true / false only when the insolvency register answered; nil
          # ("unknown") when it was skipped or could not be read.
          has_insolvency_record: if(insolvency_checked, do: has_insolvency?(insolvency_data)),
          is_active: get_in(ares_data, [:legal_status]) == :active
        },
        risk:
          ares_data
          |> calculate_business_risk(commercial_data, insolvency_data)
          |> flag_unchecked_sources(sources_failed)
      },
      confidence: calculate_confidence(results),
      metadata: %{
        sources_checked: Keyword.keys(tasks),
        real_data: true
      }
    }

    {:ok, intelligence}
  rescue
    error in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.error(
        "[RealIntelligenceSources] Czech business intelligence failed: #{inspect(error)}"
      )

      {:error, {:czech_business_intelligence_failed, error}}
  end

  defp fetch_ares_data(ico) do
    # Rate limit using Task.async with delay
    Task.async(fn ->
      # ARCHER SUPREME FIX: Use receive/after instead of blocking :timer.sleep
      receive do
      after
        @rate_limit_delay -> :rate_limited
      end

      case AresClient.get_by_ico(ico) do
        {:ok, data} -> {:ok, data}
        {:error, :not_found} -> {:ok, %{ico: ico, status: :not_found}}
        {:error, reason} -> {:error, reason}
      end
    end)
    |> Task.await(@default_timeout)
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.warning("[RealIntelligenceSources] ARES fetch failed: #{inspect(e)}")
      {:error, :ares_failed}
  end

  defp fetch_justice_commercial(ico) do
    # Rate limit using Task.async with delay
    Task.async(fn ->
      # ARCHER SUPREME FIX: Use receive/after instead of blocking :timer.sleep
      receive do
      after
        @rate_limit_delay -> :rate_limited
      end

      # An unread register is an error, not an empty company record.
      JusticeClient.get_commercial_details(ico)
    end)
    |> Task.await(@default_timeout)
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.warning("[RealIntelligenceSources] Commercial register fetch failed: #{inspect(e)}")
      {:error, {:commercial_register_failed, Exception.message(e)}}
  end

  defp fetch_justice_insolvency(ico) do
    # Rate limit using Task.async with delay
    Task.async(fn ->
      # ARCHER SUPREME FIX: Use receive/after instead of blocking :timer.sleep
      receive do
      after
        @rate_limit_delay -> :rate_limited
      end

      # An unread insolvency register is an error, not "no records". ISIR
      # returns at most 50 debtors per request; `truncated` says when it found
      # more and `records` holds only the first page (`stated_count` of them).
      case JusticeClient.search_insolvency_page(ico) do
        {:ok, %{entries: results, stated_count: stated, truncated: truncated}} ->
          {:ok,
           %{
             records: results,
             has_records: results != [],
             stated_count: stated,
             truncated: truncated
           }}

        {:error, reason} ->
          {:error, reason}
      end
    end)
    |> Task.await(@default_timeout)
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.warning("[RealIntelligenceSources] Insolvency fetch failed: #{inspect(e)}")
      {:error, {:insolvency_register_failed, Exception.message(e)}}
  end

  # ============================================================================
  # DOMAIN INTELLIGENCE
  # ============================================================================

  defp gather_domain_intelligence(domain, skip_sources, timeout) do
    tasks =
      [
        {:dns, Task.async(fn -> fetch_dns_intelligence(domain) end)},
        {:whois, Task.async(fn -> fetch_whois_info(domain) end)},
        {:ssl, Task.async(fn -> fetch_ssl_info(domain) end)}
      ]
      |> Enum.reject(fn {source, _} -> source in skip_sources end)

    results = await_tasks(tasks, timeout)

    dns_data = get_result(results, :dns)
    whois_data = get_result(results, :whois)
    ssl_data = get_result(results, :ssl)

    intelligence = %{
      identifier: domain,
      identifier_type: :domain,
      gathered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      sources_queried: extract_successful_sources(results),
      intelligence: %{
        domain: %{
          name: domain,
          dns: dns_data,
          whois: whois_data,
          ssl: ssl_data,
          infrastructure: %{
            nameservers: Map.get(dns_data, :nameservers, []),
            mx_records: Map.get(dns_data, :mx_records, []),
            ip_addresses: Map.get(dns_data, :a_records, [])
          }
        },
        risk: calculate_domain_risk(dns_data, whois_data, ssl_data)
      },
      confidence: calculate_confidence(results),
      metadata: %{
        sources_checked: Keyword.keys(tasks),
        real_data: true
      }
    }

    {:ok, intelligence}
  rescue
    error in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.error("[RealIntelligenceSources] Domain intelligence failed: #{inspect(error)}")
      {:error, {:domain_intelligence_failed, error}}
  end

  defp fetch_dns_intelligence(domain) do
    {:ok,
     %{
       a_records: get_a_records(domain),
       aaaa_records: get_aaaa_records(domain),
       mx_records: get_mx_record_hosts(domain),
       nameservers: get_nameservers(domain),
       txt_records: get_txt_records(domain),
       has_spf: has_spf_record?(domain),
       has_dkim: check_dkim(domain),
       has_dmarc: has_dmarc_record?(domain)
     }}

    # ZERO:RESCUE_OK - final composition backstop over already self-rescuing
    # DNS helper calls (get_a_records/get_aaaa_records/etc.); no additional
    # exception type is identifiable beyond what those helpers already trap.
  rescue
    _ -> {:ok, %{error: :dns_lookup_failed}}
  end

  defp fetch_whois_info(_domain) do
    # WHOIS lookup would require external API or whois binary
    # For now, return placeholder indicating WHOIS needs external integration
    {:ok,
     %{
       note: "WHOIS lookup requires external service integration",
       available: false
     }}
  end

  defp fetch_ssl_info(_domain) do
    # SSL certificate analysis would require connecting to the domain
    # Placeholder for future integration
    {:ok,
     %{
       note: "SSL analysis requires connection to target",
       available: false
     }}
  end

  # ============================================================================
  # IP / PHONE / PERSON INTELLIGENCE (Stubs for future implementation)
  # ============================================================================

  defp gather_ip_intelligence(ip, _skip_sources, _timeout) do
    # IP intelligence would integrate with Shodan, VirusTotal, etc.
    {:ok,
     %{
       identifier: ip,
       identifier_type: :ip,
       gathered_at: DateTime.utc_now() |> DateTime.truncate(:second),
       sources_queried: [],
       intelligence: %{
         ip: %{
           address: ip,
           note: "IP intelligence requires external API integration (Shodan, VirusTotal)"
         },
         risk: %{score: 0.0, level: :unknown, factors: []}
       },
       confidence: 0.1,
       metadata: %{real_data: false, stub: true}
     }}
  end

  defp gather_phone_intelligence(phone, _skip_sources, _timeout) do
    # Phone intelligence would integrate with telecom lookup services
    {:ok,
     %{
       identifier: phone,
       identifier_type: :phone,
       gathered_at: DateTime.utc_now() |> DateTime.truncate(:second),
       sources_queried: [],
       intelligence: %{
         phone: %{
           number: phone,
           note: "Phone intelligence requires external API integration"
         },
         risk: %{score: 0.0, level: :unknown, factors: []}
       },
       confidence: 0.1,
       metadata: %{real_data: false, stub: true}
     }}
  end

  defp gather_person_intelligence(name, skip_sources, timeout) do
    # Person intelligence combines email (if extractable) and Czech business searches
    tasks =
      [
        {:czech_business, Task.async(fn -> search_person_in_business(name) end)}
      ]
      |> Enum.reject(fn {source, _} -> source in skip_sources end)

    results = await_tasks(tasks, timeout)
    sources_failed = failed_sources(results)

    business =
      case Keyword.get(results, :czech_business) do
        {:ok, page} -> page
        _skipped_or_failed -> %{entries: [], stated_count: nil, truncated: nil}
      end

    {:ok,
     %{
       identifier: name,
       identifier_type: :person,
       gathered_at: DateTime.utc_now() |> DateTime.truncate(:second),
       sources_queried: extract_successful_sources(results),
       # An ARES search that failed is listed here; `business_connections` is
       # then empty because nothing is known, not because nothing was found.
       sources_failed: sources_failed,
       intelligence: %{
         person: %{
           name: name,
           business_connections: business.entries,
           # How many subjects ARES matched and whether `business_connections`
           # is only the first page of them; nil when ARES was not read
           # (GitLab #2122).
           business_connections_stated_count: business.stated_count,
           business_connections_truncated: business.truncated
         },
         risk:
           %{score: 0.0, level: :unknown, factors: []}
           |> flag_unchecked_sources(sources_failed)
           |> flag_truncated_connections(business)
       },
       confidence: calculate_confidence(results),
       metadata: %{real_data: true}
     }}
  end

  # ARES answers at most 50 subjects: a `{:partial, ...}` answer keeps the
  # number it stated, so a cut-off list is not read as all of the person's
  # connections. A failed search is an error, never `{:ok, []}` "no
  # connections" (GitLab #2122).
  defp search_person_in_business(name) do
    case AresClient.search_by_person(name) do
      {:ok, results} ->
        {:ok, %{entries: results, stated_count: length(results), truncated: false}}

      {:partial, results, total} ->
        {:ok, %{entries: results, stated_count: total, truncated: true}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    # A name the client does not accept, or an answer it could not match, is a lookup
    # that was not read: a failed source, never {:ok, []} and never a crashed task.
    e in [FunctionClauseError, CaseClauseError] ->
      {:error, {:unreadable, Exception.message(e)}}
  end

  # ============================================================================
  # RISK CALCULATION
  # ============================================================================

  defp calculate_email_risk(hibp_data, validation_data, _adapter_data) do
    breaches = get_in(hibp_data, [:breaches]) || []
    breach_count = length(breaches)

    # Base risk from breaches
    breach_risk = min(breach_count * 0.1, 0.5)

    # Validation risk factors
    validation_risk =
      cond do
        Map.get(validation_data, :is_disposable) -> 0.3
        !Map.get(validation_data, :mx_records, true) -> 0.2
        Map.get(validation_data, :is_free_provider) -> 0.05
        true -> 0.0
      end

    total_score = min(breach_risk + validation_risk, 1.0)

    %{
      score: Float.round(total_score, 3),
      level: score_to_level(total_score),
      factors: build_email_risk_factors(breaches, validation_data)
    }
  end

  defp calculate_business_risk(ares_data, _commercial_data, insolvency_data) do
    factors = []

    # Status risk
    {status_risk, factors} =
      case get_in(ares_data, [:legal_status]) do
        :inactive -> {0.5, ["Inactive company" | factors]}
        :active -> {0.0, factors}
        _ -> {0.1, ["Unknown status" | factors]}
      end

    # Insolvency risk
    {insolvency_risk, factors} =
      if has_insolvency?(insolvency_data) do
        {0.4, ["Insolvency record found" | factors]}
      else
        {0.0, factors}
      end

    # Termination risk
    {termination_risk, factors} =
      if get_in(ares_data, [:termination_date]) do
        {0.3, ["Company has termination date" | factors]}
      else
        {0.0, factors}
      end

    total_score = min(status_risk + insolvency_risk + termination_risk, 1.0)

    %{
      score: Float.round(total_score, 3),
      level: score_to_level(total_score),
      factors: factors
    }
  end

  defp calculate_domain_risk(dns_data, _whois_data, _ssl_data) do
    factors = []

    # DNS security risk
    {dns_risk, factors} =
      cond do
        !Map.get(dns_data, :has_spf) and !Map.get(dns_data, :has_dkim) ->
          {0.2, ["No SPF or DKIM records" | factors]}

        !Map.get(dns_data, :has_spf) ->
          {0.1, ["No SPF record" | factors]}

        !Map.get(dns_data, :has_dkim) ->
          {0.05, ["No DKIM record" | factors]}

        true ->
          {0.0, factors}
      end

    # MX risk
    {mx_risk, factors} =
      case Map.get(dns_data, :mx_records, []) do
        [] -> {0.2, ["No MX records" | factors]}
        _ -> {0.0, factors}
      end

    total_score = min(dns_risk + mx_risk, 1.0)

    %{
      score: Float.round(total_score, 3),
      level: score_to_level(total_score),
      factors: factors
    }
  end

  defp build_email_risk_factors(breaches, validation_data) do
    factors = []

    factors =
      if breaches != [],
        do: ["Found in #{length(breaches)} breach(es)" | factors],
        else: factors

    factors =
      if Map.get(validation_data, :is_disposable),
        do: ["Disposable email provider" | factors],
        else: factors

    factors =
      if !Map.get(validation_data, :mx_records, true),
        do: ["Invalid MX records" | factors],
        else: factors

    factors
  end

  defp score_to_level(score) when score < 0.1, do: :minimal
  defp score_to_level(score) when score < 0.3, do: :low
  defp score_to_level(score) when score < 0.5, do: :medium
  defp score_to_level(score) when score < 0.7, do: :high
  defp score_to_level(_), do: :critical

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp await_tasks(tasks, timeout) do
    Enum.map(tasks, fn {key, task} ->
      result =
        try do
          Task.await(task, timeout)
        catch
          :exit, {:timeout, _} ->
            Logger.warning("[RealIntelligenceSources] Task #{key} timed out")
            {:error, :timeout}
        end

      {key, result}
    end)
  end

  defp get_result(results, key) do
    case Keyword.get(results, key) do
      {:ok, data} -> data
      {:error, _} -> %{}
      nil -> %{}
    end
  end

  defp failed_sources(results) do
    for {key, {:error, reason}} <- results, do: %{source: key, reason: inspect(reason)}
  end

  # A risk score computed while a source could not be read is a lower bound;
  # say so in the result instead of presenting it as the assessment.
  defp flag_unchecked_sources(risk, []), do: Map.put(risk, :complete, true)

  defp flag_unchecked_sources(risk, sources_failed) do
    names = Enum.map_join(sources_failed, ", ", & &1.source)

    risk
    |> Map.put(:complete, false)
    |> Map.update!(:factors, &["Not checked (source unavailable): #{names}" | &1])
  end

  # A first page of ARES subjects is not all of the person's connections; the
  # assessment is then incomplete like one with a source unread (GitLab #2122).
  defp flag_truncated_connections(risk, %{truncated: true, stated_count: stated, entries: page}) do
    risk
    |> Map.put(:complete, false)
    |> Map.update!(
      :factors,
      &(&1 ++ ["Incomplete: ARES returned #{length(page)} of #{stated} matching subjects"])
    )
  end

  defp flag_truncated_connections(risk, _business), do: risk

  defp extract_successful_sources(results) do
    results
    |> Enum.filter(fn {_, result} -> match?({:ok, _}, result) end)
    |> Enum.map(fn {key, _} -> key end)
  end

  defp calculate_confidence(results) do
    total = length(results)
    successful = length(extract_successful_sources(results))

    if total > 0, do: Float.round(successful / total, 2), else: 0.0
  end

  defp extract_domain(email) do
    case String.split(email, "@") do
      [_, domain] -> domain
      _ -> ""
    end
  end

  defp extract_breaches(hibp_data, adapter_data) do
    hibp_breaches = Map.get(hibp_data, :breaches, [])
    adapter_breaches = get_in(adapter_data, [:breaches]) || []

    (hibp_breaches ++ adapter_breaches)
    |> Enum.uniq_by(fn b -> Map.get(b, :name) || Map.get(b, "Name") end)
  end

  defp count_breaches(hibp_data, adapter_data) do
    length(extract_breaches(hibp_data, adapter_data))
  end

  defp has_insolvency?(insolvency_data) do
    Map.get(insolvency_data, :has_records, false) ||
      not Enum.empty?(Map.get(insolvency_data, :records, []))
  end

  defp mask_identifier(identifier) when is_binary(identifier) do
    if String.contains?(identifier, "@") do
      [username, domain] = String.split(identifier, "@")
      "#{String.slice(username, 0, 2)}***@#{domain}"
    else
      String.slice(identifier, 0, 4) <> "***"
    end
  end

  defp mask_identifier(_), do: "***"

  # DNS Helper Functions

  defp check_mx_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :mx) do
      [] -> false
      records when is_list(records) -> true
    end
  rescue
    _ in [ArgumentError, FunctionClauseError, UnicodeConversionError] -> false
  end

  defp get_mx_record_hosts(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :mx) do
      records when is_list(records) ->
        Enum.map(records, fn {_priority, host} -> to_string(host) end)

      _ ->
        []
    end
  rescue
    _ in [ArgumentError, FunctionClauseError, UnicodeConversionError] -> []
  end

  defp get_nameservers(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :ns) do
      records when is_list(records) -> Enum.map(records, &to_string/1)
      _ -> []
    end
  rescue
    _ in [ArgumentError, FunctionClauseError, UnicodeConversionError] -> []
  end

  defp get_txt_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :txt) do
      records when is_list(records) ->
        Enum.map(records, fn parts ->
          parts |> Enum.map(&to_string/1) |> Enum.join("")
        end)

      _ ->
        []
    end
  rescue
    _ in [ArgumentError, FunctionClauseError, UnicodeConversionError] -> []
  end

  defp get_a_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :a) do
      records when is_list(records) ->
        Enum.map(records, fn {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}" end)

      _ ->
        []
    end
  rescue
    _ in [ArgumentError, FunctionClauseError, UnicodeConversionError] -> []
  end

  defp get_aaaa_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :aaaa) do
      records when is_list(records) ->
        Enum.map(records, fn addr ->
          addr |> Tuple.to_list() |> Enum.map(&Integer.to_string(&1, 16)) |> Enum.join(":")
        end)

      _ ->
        []
    end
  rescue
    _ in [ArgumentError, FunctionClauseError, UnicodeConversionError] -> []
  end

  defp check_dkim(domain) do
    selectors = ["default", "google", "selector1", "selector2", "k1"]

    Enum.any?(selectors, fn selector ->
      dkim_domain = "#{selector}._domainkey.#{domain}"

      case :inet_res.lookup(String.to_charlist(dkim_domain), :in, :txt) do
        [] -> false
        records when is_list(records) -> true
      end
    end)
  rescue
    _ in [ArgumentError, FunctionClauseError, UnicodeConversionError] -> false
  end

  defp has_spf_record?(domain) do
    get_txt_records(domain)
    |> Enum.any?(&String.contains?(&1, "v=spf1"))
  end

  defp has_dmarc_record?(domain) do
    dmarc_domain = "_dmarc.#{domain}"

    case :inet_res.lookup(String.to_charlist(dmarc_domain), :in, :txt) do
      records when is_list(records) ->
        Enum.any?(records, fn parts ->
          parts |> Enum.map(&to_string/1) |> Enum.join("") |> String.contains?("v=DMARC1")
        end)

      _ ->
        false
    end
  rescue
    _ in [ArgumentError, FunctionClauseError, UnicodeConversionError] -> false
  end

  defp valid_email_format?(email) do
    Regex.match?(
      ~r/^[a-zA-Z0-9.!#$%&'*+\/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$/,
      email
    )
  end

  defp check_disposable_domain(domain) do
    disposable_domains = [
      "tempmail.com",
      "guerrillamail.com",
      "10minutemail.com",
      "throwaway.email",
      "maildrop.cc",
      "mailinator.com",
      "temp-mail.org",
      "fakeinbox.com",
      "getnada.com"
    ]

    String.downcase(domain) in disposable_domains
  end

  defp check_free_provider(domain) do
    free_providers = [
      "gmail.com",
      "yahoo.com",
      "outlook.com",
      "hotmail.com",
      "aol.com",
      "protonmail.com",
      "icloud.com",
      "mail.com",
      "seznam.cz",
      "email.cz",
      "centrum.cz"
    ]

    String.downcase(domain) in free_providers
  end

  defp detect_email_provider(domain, mx_records) do
    mx_string = Enum.join(mx_records, " ") |> String.downcase()

    cond do
      String.contains?(domain, "gmail.com") or String.contains?(mx_string, "google") ->
        :google

      String.contains?(domain, "outlook.com") or String.contains?(mx_string, "outlook") ->
        :microsoft

      String.contains?(domain, "yahoo.com") or String.contains?(mx_string, "yahoo") ->
        :yahoo

      String.contains?(domain, "protonmail") or String.contains?(mx_string, "proton") ->
        :protonmail

      true ->
        :other
    end
  end

  defp detect_infrastructure(nameservers) do
    ns_string = Enum.join(nameservers, " ") |> String.downcase()

    cond do
      String.contains?(ns_string, "cloudflare") -> :cloudflare
      String.contains?(ns_string, "awsdns") -> :aws
      String.contains?(ns_string, "azure") -> :azure
      String.contains?(ns_string, "google") -> :google_cloud
      true -> :other
    end
  end

  # Configuration checks

  defp hibp_configured? do
    System.get_env("HIBP_API_KEY") != nil
  end

  defp virustotal_configured? do
    System.get_env("VIRUSTOTAL_API_KEY") != nil
  end

  defp shodan_configured? do
    System.get_env("SHODAN_API_KEY") != nil
  end
end
