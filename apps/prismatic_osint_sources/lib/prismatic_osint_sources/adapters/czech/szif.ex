defmodule PrismaticOsintSources.Adapters.Czech.Szif do
  @moduledoc """
  SZIF (Státní zemědělský intervenční fond) adapter.

  State Agricultural Intervention Fund - official Czech government registry
  for agricultural subsidies, farm registrations, and rural development funding.
  Provides transparency for EU and national agricultural support payments.

  ## Features

  - Search by company IČO or name
  - Agricultural subsidy lookup
  - Farm registry information
  - Beneficiary payment history
  - Support scheme details
  - Annual payment amounts
  - ETS caching with configurable TTL (default: 48 hours)
  - Rate limiting integration

  ## API Documentation

  - Base URL: https://www.szif.cz/
  - Public data: https://www.szif.cz/cs/seznam-prijemcu
  - Documentation: https://www.szif.cz/cs/opendata

  ## Rate Limiting

  - No official rate limit documented
  - Implemented: Conservative 10 requests/minute (3 burst, 0.5/3sec refill)
  - Cache TTL: 48 hours (data updated annually/quarterly)

  ## Data Structure

  Subsidy record includes:
  - IČO (business identification number)
  - Beneficiary name
  - Payment year
  - Total amount (CZK/EUR)
  - Support scheme codes
  - Payment categories
  - Municipality/region
  - LPIS identification (land parcel)

  ## Support Schemes

  Common EU/CZ support schemes:
  - **SAPS** - Single Area Payment Scheme
  - **Greening** - Environmental payments
  - **ANC** - Areas with Natural Constraints
  - **EAFRD** - European Agricultural Fund for Rural Development
  - **PRV** - Rural Development Programme (Czech)

  ## Examples

      # Search by IČO
      {:ok, results} = Szif.search("12345678")

      # Search by beneficiary name
      {:ok, results} = Szif.search_by_name("Zemědělská společnost")

      # Get payment details
      {:ok, details} = Szif.get_details("12345678")

      # Get subsidies for specific year
      {:ok, payments} = Szif.get_subsidies_by_year("12345678", 2024)

      # Get total subsidy amount
      {:ok, total} = Szif.get_total_amount("12345678")

      # Health check
      :ok = Szif.health_check()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for investigating agricultural
  businesses and subsidy recipients.

  **Phase 2A - ALPHA SQUAD**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-szif",
    name: "Czech Agricultural Fund (SZIF)",
    description:
      "Czech State Agricultural Intervention Fund with subsidy recipients and agricultural payments",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Farmer or Company",
        placeholder: "Farm name or IČO",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "agriculture", "subsidies", "szif", "farming", "eu-funds"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://www.szif.cz/cs"
  @source_name "czech_szif"
  @cache_table :szif_cache
  @cache_ttl 172_800

  # Support scheme categories
  @support_schemes %{
    "SAPS" => "Single Area Payment Scheme",
    "Greening" => "Greening Payments",
    "ANC" => "Areas with Natural Constraints",
    "EAFRD" => "Rural Development Fund",
    "PRV" => "Rural Development Programme",
    "MZP" => "Young Farmers Payment",
    "EKO" => "Organic Farming Support"
  }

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
         {:ok, results} <- search_beneficiary(query, opts) do
      formatted_results =
        results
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
         {:ok, beneficiary_data} <- get_by_ico(source_id) do
      {:ok, beneficiary_data}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Test with a basic search query
    case make_request("/seznam-prijemcu", %{"rok" => "2024", "limit" => "1"}) do
      {:ok, _} -> :ok
      {:error, :not_found} -> :ok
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
          limit: 3,
          remaining: 3,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API (SZIF-specific functionality)

  @doc """
  Search for agricultural subsidy beneficiary.

  Automatically determines search type based on query:
  - IČO (8 digits)
  - Name (anything else)

  ## Examples

      iex> Szif.search_beneficiary("12345678")
      {:ok, [%{ico: "12345678", ...}]}

      iex> Szif.search_beneficiary("Zemědělská společnost")
      {:ok, [%{name: "Zemědělská společnost...", ...}]}
  """
  @spec search_beneficiary(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_beneficiary(query, opts \\ []) when is_binary(query) do
    Logger.info("Searching SZIF beneficiaries for: #{query}")

    if String.match?(query, ~r/^\d{8}$/) do
      search_by_ico(query, opts)
    else
      search_by_name(query, opts)
    end
  end

  @doc """
  Get subsidy beneficiary by IČO.

  ## Examples

      iex> Szif.get_by_ico("12345678")
      {:ok, %{ico: "12345678", name: "Farm Ltd.", total_subsidies: 1_500_000, ...}}
  """
  @spec get_by_ico(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_by_ico(ico) when is_binary(ico) do
    Logger.info("Fetching SZIF beneficiary for IČO: #{ico}")

    case get_from_cache(ico) do
      {:ok, cached_data} ->
        Logger.debug("SZIF cache hit for IČO: #{ico}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_by_ico(ico)
    end
  end

  @doc """
  Search by IČO.
  """
  @spec search_by_ico(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_ico(ico, opts \\ []) when is_binary(ico) do
    Logger.info("Searching SZIF by IČO: #{ico}")

    year = Keyword.get(opts, :year, current_year())

    case make_request("/seznam-prijemcu", %{"ico" => ico, "rok" => year}) do
      {:ok, %{"beneficiaries" => [_ | _] = beneficiaries}} ->
        formatted = Enum.map(beneficiaries, &format_beneficiary/1)
        {:ok, formatted}

      {:ok, %{"beneficiaries" => []}} ->
        {:ok, []}

      {:ok, _other} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search by beneficiary name.

  ## Examples

      iex> Szif.search_by_name("Zemědělská", year: 2024)
      {:ok, [%{name: "Zemědělská společnost...", ...}]}
  """
  @spec search_by_name(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_name(name, opts \\ []) when is_binary(name) do
    Logger.info("Searching SZIF by name: #{name}")

    year = Keyword.get(opts, :year, current_year())
    limit = Keyword.get(opts, :limit, 50)

    case make_request("/seznam-prijemcu", %{
           "jmeno" => name,
           "rok" => year,
           "limit" => limit
         }) do
      {:ok, %{"beneficiaries" => [_ | _] = beneficiaries}} ->
        formatted = Enum.map(beneficiaries, &format_beneficiary/1)
        {:ok, formatted}

      {:ok, %{"beneficiaries" => []}} ->
        {:ok, []}

      {:ok, _other} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get subsidies for specific year.

  ## Examples

      iex> Szif.get_subsidies_by_year("12345678", 2024)
      {:ok, [%{year: 2024, amount: 500_000, scheme: "SAPS", ...}]}
  """
  @spec get_subsidies_by_year(String.t(), integer()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def get_subsidies_by_year(ico, year) when is_binary(ico) and is_integer(year) do
    Logger.info("Fetching SZIF subsidies for IČO: #{ico}, year: #{year}")

    case make_request("/seznam-prijemcu/detail", %{"ico" => ico, "rok" => year}) do
      {:ok, %{"payments" => payments}} when is_list(payments) ->
        formatted = Enum.map(payments, &format_payment/1)
        {:ok, formatted}

      {:ok, _other} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get total subsidy amount for beneficiary across all years.

  ## Examples

      iex> Szif.get_total_amount("12345678")
      {:ok, %{total_czk: 5_000_000, total_eur: 200_000, years: [2024, 2023, 2022]}}
  """
  @spec get_total_amount(String.t()) ::
          {:ok, map()} | {:error, Source.error_reason()}
  def get_total_amount(ico) when is_binary(ico) do
    case get_by_ico(ico) do
      {:ok, beneficiary} ->
        total = %{
          total_czk: beneficiary.total_subsidies_czk || 0,
          total_eur: beneficiary.total_subsidies_eur || 0,
          years: beneficiary.payment_years || []
        }

        {:ok, total}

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
            Logger.error("SZIF API error: status=#{status}, body=#{inspect(body)}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, %{reason: reason}} ->
            Logger.error("SZIF request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}

          {:error, reason} ->
            Logger.error("SZIF unexpected error: #{inspect(reason)}")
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
    case search_by_ico(ico) do
      {:ok, [beneficiary | _]} ->
        formatted = format_detailed_beneficiary(beneficiary)
        put_in_cache(ico, formatted)
        {:ok, formatted}

      {:ok, []} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions - Formatting

  defp format_as_search_result(beneficiary) do
    %{
      source: :czech_szif,
      source_id: beneficiary.ico,
      title: build_title(beneficiary),
      url: build_url(beneficiary),
      data: beneficiary,
      confidence: calculate_confidence(beneficiary),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        total_subsidies: beneficiary.total_subsidies_czk,
        payment_years: beneficiary.payment_years,
        municipality: beneficiary.municipality
      }
    }
  end

  defp build_title(beneficiary) do
    amount_str = format_amount(beneficiary.total_subsidies_czk)
    "#{beneficiary.name || "Unknown"} - #{amount_str} CZK"
  end

  defp format_amount(nil), do: "0"

  defp format_amount(amount) when is_number(amount) do
    amount
    |> trunc()
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.join(" ")
    |> String.reverse()
  end

  defp build_url(beneficiary) do
    "https://www.szif.cz/cs/seznam-prijemcu?ico=#{beneficiary.ico}"
  end

  defp calculate_confidence(beneficiary) do
    # Calculate confidence based on data completeness
    fields = [
      beneficiary.ico,
      beneficiary.name,
      beneficiary.total_subsidies_czk,
      beneficiary.municipality,
      beneficiary.payment_years
    ]

    present_count = Enum.count(fields, &(&1 != nil))

    # Base confidence: 0.60 + 0.08 per field = max 1.0
    base = 0.60
    per_field = 0.08

    min(base + present_count * per_field, 1.0)
  end

  defp format_beneficiary(beneficiary_data) do
    %{
      ico: get_in(beneficiary_data, ["ico"]),
      name: get_in(beneficiary_data, ["nazev"]) || get_in(beneficiary_data, ["jmeno"]),
      municipality: get_in(beneficiary_data, ["obec"]),
      region: get_in(beneficiary_data, ["kraj"]),
      postal_code: get_in(beneficiary_data, ["psc"]),
      total_subsidies_czk: parse_amount(get_in(beneficiary_data, ["celkemCzk"])),
      total_subsidies_eur: parse_amount(get_in(beneficiary_data, ["celkemEur"])),
      payment_years: parse_years(get_in(beneficiary_data, ["roky"])),
      support_schemes: parse_schemes(get_in(beneficiary_data, ["opatreni"]))
    }
  end

  defp format_detailed_beneficiary(beneficiary_data) do
    basic_info = format_beneficiary(beneficiary_data)

    Map.merge(basic_info, %{
      payments: format_payments(beneficiary_data),
      farm_details: %{
        lpis_id: get_in(beneficiary_data, ["lpisId"]),
        farm_type: get_in(beneficiary_data, ["typFarmy"]),
        land_area_ha: parse_amount(get_in(beneficiary_data, ["vymeraHa"])),
        organic_farming: get_in(beneficiary_data, ["ekologicke"]) == true
      }
    })
  end

  defp format_payments(beneficiary_data) do
    payments = get_in(beneficiary_data, ["platby"]) || []

    Enum.map(payments, fn payment ->
      format_payment(payment)
    end)
  end

  defp format_payment(payment_data) do
    %{
      year: get_in(payment_data, ["rok"]),
      amount_czk: parse_amount(get_in(payment_data, ["castkaCzk"])),
      amount_eur: parse_amount(get_in(payment_data, ["castkaEur"])),
      scheme_code: get_in(payment_data, ["kodOpatreni"]),
      scheme_name: get_scheme_name(get_in(payment_data, ["kodOpatreni"])),
      category: get_in(payment_data, ["kategorie"]),
      payment_date: parse_date(get_in(payment_data, ["datumPlatby"]))
    }
  end

  defp get_scheme_name(code) when is_binary(code) do
    Map.get(@support_schemes, code, code)
  end

  defp get_scheme_name(_), do: nil

  defp parse_amount(nil), do: nil

  defp parse_amount(amount) when is_number(amount), do: amount

  defp parse_amount(amount) when is_binary(amount) do
    # Remove spaces and convert to float
    amount
    |> String.replace(" ", "")
    |> String.replace(",", ".")
    |> case do
      "" -> nil
      str -> String.to_float(str)
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("parse_amount: #{Exception.message(e)}")
      nil
  end

  defp parse_years(nil), do: []

  defp parse_years(years) when is_list(years), do: years

  defp parse_years(years) when is_binary(years) do
    years
    |> String.split([",", ";", " "])
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(&String.to_integer/1)
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("parse_years: #{Exception.message(e)}")
      []
  end

  defp parse_schemes(nil), do: []

  defp parse_schemes(schemes) when is_list(schemes) do
    Enum.map(schemes, fn scheme ->
      case scheme do
        %{"kod" => code, "nazev" => name} -> %{code: code, name: name}
        code when is_binary(code) -> %{code: code, name: get_scheme_name(code)}
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_schemes(schemes) when is_binary(schemes) do
    [%{code: schemes, name: get_scheme_name(schemes)}]
  end

  defp parse_date(nil), do: nil

  defp parse_date(date_string) when is_binary(date_string) do
    # Try ISO 8601 format first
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

  defp current_year do
    Date.utc_today().year
  end
end
