defmodule PrismaticOsintSources.Adapters.Czech.NespolehlivyPlatce do
  @moduledoc """
  Nespolehliví plátci DPH (Unreliable VAT Payers) adapter.

  Official Czech Ministry of Finance registry for unreliable VAT payers.
  This registry tracks companies that have been designated as unreliable
  taxpayers due to VAT payment issues or other compliance failures.

  ## Features

  - Search by company IČO (identification number)
  - Search by DIČ (tax identification number)
  - Check unreliable payer status
  - Retrieve bank account information
  - Publication dates and history
  - ETS caching with configurable TTL (default: 24 hours)
  - Rate limiting integration

  ## API Documentation

  - Base URL: https://adisreg.mfcr.cz/
  - Public API endpoint: https://adisreg.mfcr.cz/adis/jepo/vyhledavani/
  - Documentation: https://adisreg.mfcr.cz/adis/jepo/help

  ## Rate Limiting

  - No official rate limit documented
  - Implemented: Conservative 30 requests/minute (5 burst, 1/2sec refill)
  - Cache TTL: 24 hours (registry updated daily)

  ## Data Structure

  Unreliable payer record includes:
  - IČO (business identification number)
  - DIČ (tax identification number)
  - Company name
  - Unreliable status (active/inactive)
  - Publication date
  - Effective date
  - Bank accounts (published/excluded)
  - Reason for inclusion

  ## Examples

      # Check if company is unreliable payer by IČO
      {:ok, results} = NespolehlivyPlatce.search("12345678")

      # Get details by DIČ
      {:ok, payer_info} = NespolehlivyPlatce.get_by_dic("CZ12345678")

      # Check specific bank account
      {:ok, accounts} = NespolehlivyPlatce.get_bank_accounts("12345678")

      # Health check
      :ok = NespolehlivyPlatce.health_check()

      # Rate limit status
      %RateLimitStatus{...} = NespolehlivyPlatce.rate_limit_info()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for investigating VAT compliance.

  **Phase 2A - ALPHA SQUAD**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-nespolehlivy-platce",
    name: "Czech Unreliable VAT Payers",
    description:
      "Czech Financial Administration unreliable VAT payer registry for compliance checks",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "VAT Number (DIČ)",
        placeholder: "CZ12345678",
        required: true
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "vat", "compliance", "unreliable-payers", "tax"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://adisreg.mfcr.cz/adis/jepo"
  @source_name "czech_nespolehlivy_platce"
  @cache_table :nespolehlivy_platce_cache
  @cache_ttl 86_400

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

    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, results} <- search_by_ico_or_dic(query) do
      formatted_results =
        results
        |> List.wrap()
        |> Enum.take(limit)
        |> Enum.map(&format_as_search_result/1)

      {:ok, formatted_results}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, _opts \\ []) do
    # source_id is IČO
    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, payer_data} <- get_by_ico(source_id) do
      {:ok, payer_data}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Test with a known unreliable payer or do a basic connectivity check
    case make_request("/vyhledavani/public", %{"p" => "1"}) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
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
          limit: 5,
          remaining: 5,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API (Unreliable Payer-specific functionality)

  @doc """
  Search for unreliable VAT payer by IČO or DIČ.

  ## Examples

      iex> NespolehlivyPlatce.search_by_ico_or_dic("12345678")
      {:ok, %{ico: "12345678", unreliable: true, ...}}

      iex> NespolehlivyPlatce.search_by_ico_or_dic("CZ12345678")
      {:ok, %{dic: "CZ12345678", unreliable: true, ...}}
  """
  @spec search_by_ico_or_dic(String.t()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_ico_or_dic(identifier) when is_binary(identifier) do
    Logger.info("Searching unreliable payers for: #{identifier}")

    # Determine if IČO or DIČ
    {param_key, value} =
      if String.starts_with?(identifier, "CZ") do
        {"dic", identifier}
      else
        {"ico", identifier}
      end

    case make_request("/vyhledavani/public", %{param_key => value}) do
      {:ok, %{"platciList" => [_ | _] = payers}} ->
        formatted_results = Enum.map(payers, &format_payer/1)
        {:ok, formatted_results}

      {:ok, %{"platciList" => []}} ->
        {:ok, []}

      {:ok, _other} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get unreliable payer details by IČO.

  ## Examples

      iex> NespolehlivyPlatce.get_by_ico("12345678")
      {:ok, %{ico: "12345678", name: "Company s.r.o.", unreliable: true, ...}}
  """
  @spec get_by_ico(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_by_ico(ico) when is_binary(ico) do
    Logger.info("Fetching unreliable payer details for IČO: #{ico}")

    case get_from_cache(ico) do
      {:ok, cached_data} ->
        Logger.debug("Unreliable payer cache hit for IČO: #{ico}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_by_ico(ico)
    end
  end

  @doc """
  Get unreliable payer details by DIČ.

  ## Examples

      iex> NespolehlivyPlatce.get_by_dic("CZ12345678")
      {:ok, %{dic: "CZ12345678", name: "Company s.r.o.", unreliable: true, ...}}
  """
  @spec get_by_dic(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_by_dic(dic) when is_binary(dic) do
    Logger.info("Fetching unreliable payer details for DIČ: #{dic}")

    case make_request("/vyhledavani/public", %{"dic" => dic}) do
      {:ok, %{"platciList" => [payer | _]}} ->
        formatted = format_detailed_payer(payer)
        # Cache by IČO if available
        if formatted.ico, do: put_in_cache(formatted.ico, formatted)
        {:ok, formatted}

      {:ok, %{"platciList" => []}} ->
        {:error, :not_found}

      {:ok, _other} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get published bank accounts for unreliable payer.

  Returns list of bank accounts that are published in the registry.
  """
  @spec get_bank_accounts(String.t()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def get_bank_accounts(ico) when is_binary(ico) do
    Logger.info("Fetching bank accounts for IČO: #{ico}")

    case get_by_ico(ico) do
      {:ok, payer_data} ->
        accounts = Map.get(payer_data, :bank_accounts, [])
        {:ok, accounts}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions - HTTP Requests

  defp make_request(endpoint, params) do
    with_circuit_breaker(
      fn ->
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
            Logger.error("Unreliable payer API error: status=#{status}, body=#{inspect(body)}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, %{reason: reason}} ->
            Logger.error("Unreliable payer request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}

          {:error, reason} ->
            Logger.error("Unreliable payer unexpected error: #{inspect(reason)}")
            {:error, {:unexpected_error, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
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
    case search_by_ico_or_dic(ico) do
      {:ok, [payer | _]} ->
        formatted = format_detailed_payer(payer)
        put_in_cache(ico, formatted)
        {:ok, formatted}

      {:ok, []} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions - Formatting

  defp format_as_search_result(payer) do
    %{
      source: :czech_nespolehlivy_platce,
      source_id: payer.ico || payer.dic,
      title: build_title(payer),
      url: build_url(payer),
      data: payer,
      confidence: calculate_confidence(payer),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        unreliable_status: payer.unreliable_status,
        publication_date: payer.publication_date,
        has_bank_accounts: not Enum.empty?(payer.bank_accounts || [])
      }
    }
  end

  defp build_title(payer) do
    status = if payer.unreliable_status == :active, do: "UNRELIABLE", else: "Former Unreliable"
    "#{status} - #{payer.name || "Unknown Company"}"
  end

  defp build_url(payer) do
    if payer.ico do
      "https://adisreg.mfcr.cz/adis/jepo/vyhledavani?ico=#{payer.ico}"
    else
      "https://adisreg.mfcr.cz/adis/jepo/vyhledavani?dic=#{payer.dic}"
    end
  end

  defp calculate_confidence(payer) do
    # Calculate confidence based on data completeness
    fields = [
      payer.ico,
      payer.dic,
      payer.name,
      payer.publication_date,
      payer.unreliable_status
    ]

    present_count = Enum.count(fields, &(&1 != nil))

    # Base confidence: 0.60 + 0.08 per field = max 1.0
    base = 0.60
    per_field = 0.08

    min(base + present_count * per_field, 1.0)
  end

  defp format_payer(payer_data) do
    %{
      ico: get_in(payer_data, ["ico"]),
      dic: get_in(payer_data, ["dic"]),
      name: get_in(payer_data, ["nazev"]) || get_in(payer_data, ["obchodniJmeno"]),
      unreliable_status: parse_status(get_in(payer_data, ["stav"])),
      publication_date: parse_date(get_in(payer_data, ["datumZverejneni"])),
      effective_date: parse_date(get_in(payer_data, ["datumUcinnosti"])),
      removal_date: parse_date(get_in(payer_data, ["datumVyrazeni"])),
      reason: get_in(payer_data, ["duvod"]),
      bank_accounts: format_bank_accounts(payer_data)
    }
  end

  defp format_detailed_payer(payer_data) do
    basic_info = format_payer(payer_data)

    Map.merge(basic_info, %{
      full_details: %{
        file_reference: get_in(payer_data, ["spisovaZnacka"]),
        registry_source: get_in(payer_data, ["zdroj"]),
        legal_form: get_in(payer_data, ["pravniForma"]),
        address: format_address(payer_data)
      }
    })
  end

  defp format_bank_accounts(payer_data) do
    published = get_in(payer_data, ["zverejneneUcty"]) || []
    excluded = get_in(payer_data, ["vylouceneUcty"]) || []

    published_accounts =
      Enum.map(published, fn account ->
        %{
          account_number: get_in(account, ["cisloUctu"]),
          bank_code: get_in(account, ["kodBanky"]),
          iban: get_in(account, ["iban"]),
          status: :published,
          publication_date: parse_date(get_in(account, ["datumZverejneni"]))
        }
      end)

    excluded_accounts =
      Enum.map(excluded, fn account ->
        %{
          account_number: get_in(account, ["cisloUctu"]),
          bank_code: get_in(account, ["kodBanky"]),
          iban: get_in(account, ["iban"]),
          status: :excluded,
          exclusion_date: parse_date(get_in(account, ["datumVylouceni"]))
        }
      end)

    published_accounts ++ excluded_accounts
  end

  defp format_address(payer_data) do
    address_data = get_in(payer_data, ["sidlo"]) || get_in(payer_data, ["adresa"])

    case address_data do
      %{} = addr ->
        %{
          street: get_in(addr, ["ulice"]),
          house_number: get_in(addr, ["cisloDomovni"]),
          city: get_in(addr, ["obec"]),
          postal_code: get_in(addr, ["psc"]),
          country: get_in(addr, ["stat"]) || "CZ"
        }

      _ ->
        nil
    end
  end

  defp parse_status(nil), do: :unknown

  defp parse_status(status) when is_binary(status) do
    case String.downcase(status) do
      "aktivní" -> :active
      "aktivni" -> :active
      "vyřazený" -> :removed
      "vyrazeny" -> :removed
      _ -> :unknown
    end
  end

  defp parse_status(_), do: :unknown

  defp parse_date(nil), do: nil

  defp parse_date(date_string) when is_binary(date_string) do
    # Czech date formats: "2020-01-15" or "15.01.2020"
    case Date.from_iso8601(date_string) do
      {:ok, date} ->
        date

      {:error, _} ->
        # Try Czech format: DD.MM.YYYY
        case parse_czech_date(date_string) do
          {:ok, date} -> date
          {:error, _} -> nil
        end
    end
  end

  defp parse_date(_), do: nil

  defp parse_czech_date(date_string) do
    case String.split(date_string, ".") do
      [day, month, year] ->
        Date.new(
          String.to_integer(year),
          String.to_integer(month),
          String.to_integer(day)
        )

      _ ->
        {:error, :invalid_format}
    end
  end
end
