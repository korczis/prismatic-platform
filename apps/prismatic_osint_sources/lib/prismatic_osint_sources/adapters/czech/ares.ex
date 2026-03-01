defmodule PrismaticOsintSources.Adapters.Czech.Ares do
  @moduledoc """
  Unified ARES (Administrativní registr ekonomických subjektů) adapter.

  Official Czech government business registry API providing comprehensive company data.

  ## Features

  - **Universal Circuit Breaker**: Automatic fault tolerance with Redis-backed state
  - Complete ARES API coverage (search by name, IČO, person, VAT)
  - ETS caching with configurable TTL (default: 6 hours)
  - Rate limiting integration with `PrismaticOsintCore.Infrastructure.RateLimiter`
  - Comprehensive error handling with exponential backoff
  - Telemetry integration for monitoring
  - Response parsing with detailed company information
  - Health check implementation
  - Proper @spec and @doc documentation

  ## API Documentation

  - Base URL: https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/
  - Documentation: https://ares.gov.cz/dokumentace-rest-api

  ## Circuit Breaker Configuration

  - Failure Threshold: 5 failures → circuit opens
  - Recovery Timeout: 30 seconds before retry
  - Success Threshold: 3 successes → circuit closes
  - Redis-Backed: Distributed state coordination

  ## Rate Limiting

  - No official rate limit documented
  - Implemented: Conservative 60 requests/minute (10 burst, 2/sec refill)
  - Cache TTL: 6 hours

  ## Examples

      # Search by company name (circuit breaker protected)
      {:ok, results} = Ares.search("Navigara AI", limit: 10)

      # Get company by IČO (circuit breaker protected)
      {:ok, company} = Ares.get_by_ico("21893641")

      # Search by statutory representative
      {:ok, companies} = Ares.search_by_person("Jan Novák")

      # Get VAT information
      {:ok, vat_info} = Ares.get_vat_info("CZ21893641")

      # Health check
      :ok = Ares.health_check()

      # Rate limit status
      %RateLimitStatus{...} = Ares.rate_limit_info()

      # Circuit breaker status
      {:ok, :closed} = Ares.circuit_breaker_status()

      # Circuit breaker statistics
      {:ok, stats} = Ares.circuit_breaker_stats()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for seamless integration with
  the investigation framework.

  **Phase 2A - ALPHA SQUAD + ARCHER SUPREME CIRCUIT BREAKER UPGRADE**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-ares",
    name: "Czech ARES Business Registry",
    description:
      "Official Czech government business registry with company data, IČO lookup, and VAT info",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company Name or IČO",
        placeholder: "Navigara or 21893641",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "50", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "business", "registry", "ares", "ico", "company"]
  })

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin,
    failure_threshold: 5,
    recovery_timeout: 30_000,
    success_threshold: 3

  @behaviour PrismaticOsintCore.Behaviours.Source

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest"
  @source_name "czech_ares"
  @cache_table :ares_cache
  @cache_ttl 21_600

  # ETS cache management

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

  ## Source Behaviour Implementation

  @impl Source
  @spec search(String.t(), keyword()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)

    with_circuit_breaker(
      fn ->
        with :ok <- RateLimiter.check_rate_limit(@source_name),
             {:ok, results} <- search_by_name(query, limit: limit) do
          formatted_results =
            results
            |> Enum.take(limit)
            |> Enum.map(&format_as_search_result/1)

          {:ok, formatted_results}
        else
          {:error, reason} -> {:error, reason}
        end
      end,
      fallback: fn -> {:error, :service_unavailable} end
    )
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, _opts \\ []) do
    # source_id is IČO
    with_circuit_breaker(
      fn ->
        with :ok <- RateLimiter.check_rate_limit(@source_name),
             {:ok, company_data} <- get_by_ico(source_id) do
          {:ok, company_data}
        else
          {:error, reason} -> {:error, reason}
        end
      end,
      fallback: fn -> {:error, :service_unavailable} end
    )
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Check circuit breaker health first
    case circuit_breaker_status() do
      {:ok, :open} ->
        {:error, :circuit_open}

      {:ok, :half_open} ->
        {:error, :circuit_testing}

      {:ok, :closed} ->
        # Circuit healthy - test actual API
        with_circuit_breaker(fn ->
          case make_request("/ekonomicke-subjekty/vyhledat", %{"pocet" => 1}) do
            {:ok, _} -> :ok
            {:error, reason} -> {:error, reason}
          end
        end)

      _ ->
        {:error, :circuit_unavailable}
    end
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    case RateLimiter.get_status(@source_name) do
      %{max_tokens: max_tokens, current_tokens: current_tokens} ->
        %Source.RateLimitStatus{
          limit: max_tokens,
          remaining: trunc(current_tokens),
          reset_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 60, :second),
          current_usage: (max_tokens - current_tokens) / max_tokens
        }

      _ ->
        # Default values if not initialized
        %Source.RateLimitStatus{
          limit: 10,
          remaining: 10,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API (ARES-specific functionality)

  @doc """
  Search for business entity by name.

  ## Examples

      iex> Ares.search_by_name("Padeliky Brno")
      {:ok, [%{ico: "12345678", name: "Padeliky Brno s.r.o.", ...}]}

      iex> Ares.search_by_name("Nonexistent Company")
      {:ok, []}
  """
  @spec search_by_name(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_name(name, opts \\ []) when is_binary(name) do
    Logger.info("Searching ARES for business name: #{name}")

    limit = Keyword.get(opts, :limit, 100)

    body = %{
      "obchodniJmeno" => name,
      "start" => 0,
      "pocet" => limit
    }

    case make_post_request("/ekonomicke-subjekty/vyhledat", body) do
      {:ok, %{"pocetCelkem" => 0}} ->
        {:ok, []}

      {:ok, %{"ekonomickeSubjekty" => subjects}} when is_list(subjects) ->
        formatted_results = Enum.map(subjects, &format_business_entity/1)
        {:ok, formatted_results}

      {:ok, _other} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get detailed business information by IČO (identification number).

  ## Examples

      iex> Ares.get_by_ico("12345678")
      {:ok, %{ico: "12345678", name: "Company s.r.o.", address: %{...}, ...}}
  """
  @spec get_by_ico(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_by_ico(ico) when is_binary(ico) do
    Logger.info("Fetching ARES details for IČO: #{ico}")

    case get_from_cache(ico) do
      {:ok, cached_data} ->
        Logger.debug("ARES cache hit for IČO: #{ico}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_by_ico(ico)
    end
  end

  @doc """
  Search for businesses by person name (statutory representatives).
  """
  @spec search_by_person(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_person(name, opts \\ []) when is_binary(name) do
    Logger.info("Searching ARES for person: #{name}")

    limit = Keyword.get(opts, :limit, 50)

    body = %{
      "jmeno" => name,
      "start" => 0,
      "pocet" => limit
    }

    case make_post_request("/ekonomicke-subjekty/vyhledat", body) do
      {:ok, %{"pocetCelkem" => 0}} ->
        {:ok, []}

      {:ok, %{"ekonomickeSubjekty" => subjects}} when is_list(subjects) ->
        formatted_results = Enum.map(subjects, &format_business_entity/1)
        {:ok, formatted_results}

      {:ok, _other} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get VAT information by DIČ (tax identification number).
  """
  @spec get_vat_info(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_vat_info(dic) when is_binary(dic) do
    Logger.info("Fetching VAT info for DIČ: #{dic}")

    case make_request("/ekonomicke-subjekty/vyhledat", %{"dic" => dic}) do
      {:ok, %{"ekonomickeSubjekty" => [entity | _]}} ->
        {:ok, format_vat_info(entity)}

      {:ok, %{"pocetCelkem" => 0}} ->
        {:error, :not_found}

      {:ok, _other} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions - HTTP Requests

  defp make_request(endpoint, params \\ %{}) do
    url = @base_url <> endpoint

    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "application/json"},
        {"User-Agent", "Prismatic OSINT Platform/1.0"}
      ],
      receive_timeout: 30_000,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 3
    ]

    case Req.get(options) do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, body}

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:error, :invalid_json}
        end

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        Logger.error("ARES API error: status=#{status}, body=#{inspect(body)}")
        {:error, {:api_error, status, inspect(body)}}

      {:error, %{reason: reason}} ->
        Logger.error("ARES request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.error("ARES unexpected error: #{inspect(reason)}")
        {:error, {:unexpected_error, reason}}
    end
  end

  defp make_post_request(endpoint, body) do
    url = @base_url <> endpoint

    options = [
      url: url,
      json: body,
      headers: [
        {"Accept", "application/json"},
        {"Content-Type", "application/json"},
        {"User-Agent", "Prismatic OSINT Platform/1.0"}
      ],
      receive_timeout: 30_000,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 3
    ]

    case Req.post(options) do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, body}

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:error, :invalid_json}
        end

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        Logger.error("ARES API error: status=#{status}, body=#{inspect(body)}")
        {:error, {:api_error, status, inspect(body)}}

      {:error, %{reason: reason}} ->
        Logger.error("ARES POST request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.error("ARES unexpected error: #{inspect(reason)}")
        {:error, {:unexpected_error, reason}}
    end
  end

  ## Private Functions - Caching

  defp get_from_cache(ico) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, ico) do
      [{^ico, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(ico, data) do
    ensure_cache_table()
    :ets.insert(@cache_table, {ico, data, DateTime.utc_now() |> DateTime.truncate(:second)})
    :ok
  end

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), cached_at) < @cache_ttl
  end

  defp fetch_and_cache_by_ico(ico) do
    case make_request("/ekonomicke-subjekty/#{ico}") do
      {:ok, data} ->
        formatted = format_detailed_entity(data)
        put_in_cache(ico, formatted)
        {:ok, formatted}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions - Formatting

  defp format_as_search_result(entity) do
    %{
      source: :czech_ares,
      source_id: entity.ico,
      title: entity.name || "Unknown Company",
      url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail/#{entity.ico}",
      data: entity,
      confidence: calculate_confidence(entity),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        status: entity.status,
        legal_form: entity.legal_form,
        has_vat: entity.vat_payer
      }
    }
  end

  defp calculate_confidence(entity) do
    # Calculate confidence based on data completeness
    fields = [
      entity.name,
      entity.ico,
      entity.address,
      entity.legal_form,
      entity.registration_date
    ]

    present_count = Enum.count(fields, &(&1 != nil))

    # Base confidence: 0.60 + 0.08 per field = max 1.0
    base = 0.60
    per_field = 0.08

    min(base + present_count * per_field, 1.0)
  end

  defp format_business_entity(entity) do
    %{
      ico: get_in(entity, ["ico"]),
      name: get_in(entity, ["obchodniJmeno"]) || get_in(entity, ["nazev"]),
      legal_form: format_legal_form(entity),
      address: format_address(entity),
      status: extract_entity_status(entity),
      registration_date: parse_date(get_in(entity, ["datumVzniku"])),
      termination_date: parse_date(get_in(entity, ["datumZanikuCinnosti"])),
      business_activities: format_business_activities(entity),
      dic: get_in(entity, ["dic"]),
      vat_payer: get_in(entity, ["platceDph"]) == true
    }
  end

  # Extract entity status from ARES API response
  # The new ARES API stores status in seznamRegistraci with source-specific fields
  # Priority: ROS (public register) > RES (business register) > VR (commercial register)
  # Fallback: If no termination date is set, company is considered active
  defp extract_entity_status(entity) do
    # Try legacy field first (backward compatibility)
    case get_in(entity, ["stavSubjektu"]) do
      status when is_binary(status) and status != "" ->
        status

      _ ->
        # Extract from seznamRegistraci (new ARES API format)
        registrations = get_in(entity, ["seznamRegistraci"]) || %{}

        # Check primary sources in priority order
        primary_status =
          registrations["stavZdrojeRos"] ||
            registrations["stavZdrojeRes"] ||
            registrations["stavZdrojeVr"]

        cond do
          is_binary(primary_status) and primary_status != "" ->
            primary_status

          # If no termination date, consider as active
          is_nil(get_in(entity, ["datumZanikuCinnosti"])) ->
            "AKTIVNI"

          # Has termination date - inactive
          true ->
            "NEAKTIVNI"
        end
    end
  end

  defp format_detailed_entity(entity) do
    basic_info = format_business_entity(entity)

    Map.merge(basic_info, %{
      statutory_representatives: format_representatives(entity),
      authorized_persons: format_authorized_persons(entity),
      share_capital: format_share_capital(entity),
      court_registration: format_court_info(entity),
      business_premises: format_business_premises(entity),
      insolvency_info: format_insolvency_info(entity)
    })
  end

  defp format_legal_form(entity) do
    case get_in(entity, ["pravniForma"]) do
      %{"kod" => code, "nazev" => name} -> %{code: code, name: name}
      code when is_binary(code) -> %{code: code, name: get_legal_form_text(code)}
      _ -> nil
    end
  end

  defp get_legal_form_text(code) when is_binary(code) do
    case code do
      "112" -> "Společnost s ručením omezeným"
      "121" -> "Akciová společnost"
      "101" -> "Fyzická osoba podnikající dle živnostenského zákona"
      _ -> "Unknown legal form"
    end
  end

  defp get_legal_form_text(_), do: nil

  defp format_address(entity) do
    address_data = get_in(entity, ["sidlo"]) || get_in(entity, ["adresaSidla"])

    case address_data do
      %{} = addr ->
        %{
          street: get_in(addr, ["nazevUlice"]),
          house_number: get_in(addr, ["cisloDomovni"]),
          orientation_number: get_in(addr, ["cisloOrientacni"]),
          city: get_in(addr, ["nazevObce"]),
          postal_code: get_in(addr, ["psc"]),
          district: get_in(addr, ["nazevOkresu"]),
          region: get_in(addr, ["nazevKraje"]),
          country: get_in(addr, ["kodStatu"]) || "CZ",
          full_address: build_full_address(addr)
        }

      _ ->
        nil
    end
  end

  defp build_full_address(addr) do
    parts = [
      get_in(addr, ["nazevUlice"]),
      format_house_number(get_in(addr, ["cisloDomovni"]), get_in(addr, ["cisloOrientacni"])),
      get_in(addr, ["nazevObce"]),
      get_in(addr, ["psc"])
    ]

    parts
    |> Enum.reject(&(is_nil(&1) or &1 == ""))
    |> Enum.join(", ")
  end

  defp format_house_number(nil, nil), do: nil
  defp format_house_number(house, nil), do: "#{house}"
  defp format_house_number(nil, orientation), do: "#{orientation}"

  defp format_house_number(house, orientation),
    do: "#{house}/#{orientation}"

  defp format_business_activities(entity) do
    activities = get_in(entity, ["ekonomickeAktivity"]) || get_in(entity, ["cinnosti"]) || []

    Enum.map(activities, fn activity ->
      %{
        code: get_in(activity, ["kodAktivity"]) || get_in(activity, ["kod"]),
        name: get_in(activity, ["nazevAktivity"]) || get_in(activity, ["nazev"]),
        main: get_in(activity, ["hlavni"]) == true
      }
    end)
  end

  defp format_representatives(entity) do
    reps =
      get_in(entity, ["statutarniOrgany"]) || get_in(entity, ["statutarniOrgan", "clenove"]) || []

    Enum.map(reps, fn rep ->
      %{
        name: get_in(rep, ["nazev"]) || get_in(rep, ["jmeno"]),
        function: get_in(rep, ["funkce"]),
        from_date: parse_date(get_in(rep, ["datumOd"]) || get_in(rep, ["clenstviOd"])),
        to_date: parse_date(get_in(rep, ["datumDo"])),
        address: format_address(rep)
      }
    end)
  end

  defp format_authorized_persons(entity) do
    persons = get_in(entity, ["opravneneOsoby"]) || []

    Enum.map(persons, fn person ->
      %{
        name: get_in(person, ["nazev"]),
        scope: get_in(person, ["rozsahOpravneni"]),
        from_date: parse_date(get_in(person, ["datumOd"])),
        to_date: parse_date(get_in(person, ["datumDo"]))
      }
    end)
  end

  defp format_share_capital(entity) do
    capital = get_in(entity, ["zakladniKapital"])

    case capital do
      %{"hodnota" => value, "mena" => currency} ->
        %{amount: value, currency: currency}

      _ ->
        nil
    end
  end

  defp format_court_info(entity) do
    court = get_in(entity, ["registraceRES"])

    case court do
      %{} ->
        %{
          court_name: get_in(court, ["nazevSoudu"]),
          file_mark: get_in(court, ["spisovaZnacka"]),
          registration_date: parse_date(get_in(court, ["datumZapisu"]))
        }

      _ ->
        nil
    end
  end

  defp format_business_premises(entity) do
    premises = get_in(entity, ["provozovny"]) || []

    Enum.map(premises, fn premise ->
      %{
        type: get_in(premise, ["typProvozovny"]),
        address: format_address(premise),
        from_date: parse_date(get_in(premise, ["datumOd"])),
        to_date: parse_date(get_in(premise, ["datumDo"]))
      }
    end)
  end

  defp format_insolvency_info(entity) do
    case get_in(entity, ["insolvencniRizeni"]) do
      %{} = info ->
        %{
          has_insolvency: true,
          proceedings: get_in(info, ["aktivniRizeni"]) || []
        }

      _ ->
        %{has_insolvency: false, proceedings: []}
    end
  end

  defp format_vat_info(entity) do
    %{
      ico: get_in(entity, ["ico"]),
      dic: get_in(entity, ["dic"]),
      vat_payer: get_in(entity, ["platceDph"]) == true,
      vat_registration_date: parse_date(get_in(entity, ["datumRegistraceDph"])),
      vat_cancellation_date: parse_date(get_in(entity, ["datumZruseniDph"])),
      unreliable_payer: get_in(entity, ["nespolehlivyPlatce"]) == true
    }
  end

  defp parse_date(nil), do: nil

  defp parse_date(date_string) when is_binary(date_string) do
    # ARES dates are in ISO 8601 format: "2020-01-15" or "2020-01-15T00:00:00Z"
    case Date.from_iso8601(String.slice(date_string, 0..9)) do
      {:ok, date} -> date
      {:error, _} -> nil
    end
  end

  defp parse_date(_), do: nil
end
