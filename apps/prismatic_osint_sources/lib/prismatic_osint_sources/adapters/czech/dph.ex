defmodule PrismaticOsintSources.Adapters.Czech.Dph do
  @moduledoc """
  DPH (Daň z přidané hodnoty) Registry adapter - Czech VAT Registry.

  Official VAT registry maintained by the Financial Administration of Czech Republic.
  Critical for due diligence - identifies unreliable VAT payers.

  ## Features

  - VAT number validation (DIČ)
  - Unreliable payer check
  - Registered bank accounts
  - VAT registration status
  - VIES cross-check (EU)
  - ETS caching

  ## API Documentation

  - Base URL: https://adisreg.mfcr.cz/adistc/DphReg
  - Website: https://adisreg.mfcr.cz/
  - No authentication required

  ## Use Cases

  - Due diligence: Check if supplier is unreliable payer
  - Compliance: Verify VAT numbers before transactions
  - Risk assessment: Identify tax-related issues

  ## Examples

      # Check VAT number
      {:ok, results} = Dph.search("CZ21893641")

      # Check unreliable payer status
      {:ok, status} = Dph.check_unreliable("CZ21893641")

      # Get registered bank accounts
      {:ok, accounts} = Dph.get_bank_accounts("CZ21893641")

  ## Absorbed From

  Originally from `garden/sig` - Sig.OSINT.Providers.DPH
  **GARDEN Absorption - December 2025**
  """

  # Self-registration for UI + API exposure
  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-dph",
    name: "Czech VAT Registry",
    description:
      "Official Czech VAT registry with unreliable payer check and bank account verification",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "VAT Number (DIČ)",
        placeholder: "CZ21893641 or 21893641",
        required: true
      },
      %{
        name: :check_type,
        type: :text,
        label: "Check Type",
        placeholder: "unreliable, accounts, or status",
        required: false
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "vat", "dph", "tax", "compliance", "unreliable-payers"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://adisreg.mfcr.cz/adistc/DphReg"
  @source_name "czech_dph"
  @cache_table :dph_cache
  @cache_ttl 3_600
  @timeout 10_000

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
  def search(query, _opts \\ []) do
    query = String.trim(query)

    if query == "" do
      {:error, :empty_query}
    else
      with :ok <- RateLimiter.check_rate_limit(@source_name) do
        dic = normalize_dic(query)

        if valid_dic?(dic) do
          search_by_dic(dic)
        else
          {:error, :invalid_vat_number}
        end
      end
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, opts \\ []) do
    dic = normalize_dic(source_id)

    unless valid_dic?(dic) do
      {:error, :invalid_vat_number}
    else
      include_bank_accounts = Keyword.get(opts, :include_bank_accounts, true)

      case get_from_cache(dic) do
        {:ok, cached_data} ->
          {:ok, cached_data}

        :miss ->
          with :ok <- RateLimiter.check_rate_limit(@source_name) do
            fetch_and_cache_entity(dic, include_bank_accounts)
          end
      end
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Test with a known valid DIČ
    case check_unreliable("CZ00000001") do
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
        %Source.RateLimitStatus{
          limit: 30,
          remaining: 30,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API

  @doc """
  Check if entity is an unreliable VAT payer.

  Returns {:ok, %{unreliable: true/false, ...}} or {:error, reason}
  """
  @spec check_unreliable(String.t()) :: {:ok, map()} | {:error, term()}
  def check_unreliable(dic) do
    dic = normalize_dic(dic)

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      url = "#{@base_url}/DphNes?dic=#{dic}"

      case make_request(url) do
        {:ok, body} ->
          {:ok, parse_unreliable_response(body, dic)}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Get registered bank accounts for VAT purposes.
  """
  @spec get_bank_accounts(String.t()) :: {:ok, [map()]} | {:error, term()}
  def get_bank_accounts(dic) do
    dic = normalize_dic(dic)

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      url = "#{@base_url}/DphZuc?dic=#{dic}"

      case make_request(url) do
        {:ok, body} ->
          {:ok, parse_bank_accounts(body)}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Validate DIČ format (Czech VAT number).
  """
  @spec valid_dic?(String.t()) :: boolean()
  def valid_dic?(dic) when is_binary(dic) do
    # CZ + 8-10 digits
    String.match?(dic, ~r/^CZ\d{8,10}$/)
  end

  def valid_dic?(_), do: false

  ## Private Functions

  defp normalize_dic(input) do
    input = String.trim(input) |> String.upcase()

    if String.starts_with?(input, "CZ") do
      input
    else
      "CZ" <> input
    end
  end

  defp search_by_dic(dic) do
    url = "#{@base_url}/DphSub?dic=#{dic}"

    case make_request(url) do
      {:ok, body} when is_map(body) ->
        result = format_as_search_result(body, dic)
        {:ok, [result]}

      {:ok, _} ->
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp make_request(url) do
    with_circuit_breaker(
      fn ->
        options = [
          url: url,
          headers: [
            {"Accept", "application/json"},
            {"User-Agent", "Prismatic OSINT Platform/1.0"}
          ],
          receive_timeout: @timeout,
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
            Logger.error("DPH API error: status=#{status}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, reason} ->
            Logger.error("DPH request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  defp format_as_search_result(body, dic) do
    %{
      source: :czech_dph,
      source_id: dic,
      title: body["nazev"] || body["name"] || dic,
      url: "https://adisreg.mfcr.cz/adis/jeAkt662/PlatceDPH.htm?dic=#{dic}",
      data: %{
        dic: dic,
        name: body["nazev"] || body["name"],
        vat_registered: body["platceDph"] == true,
        unreliable_payer: body["nespolehlivyPlatce"] == true,
        registration_date: body["datumRegistrace"],
        cancellation_date: body["datumZruseni"],
        status: determine_status(body)
      },
      confidence: 0.98,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        region: "Czech Republic",
        source_type: :tax_authority,
        critical_for_due_diligence: true
      }
    }
  end

  defp format_detailed_entity(body, dic, bank_accounts) do
    %{
      dic: dic,
      name: body["nazev"] || body["name"],
      vat_registered: body["platceDph"] == true,
      unreliable_payer: body["nespolehlivyPlatce"] == true,
      unreliable_since: body["nespolehlivyOd"],
      registration_date: body["datumRegistrace"],
      cancellation_date: body["datumZruseni"],
      special_regime: body["zvlastniRezim"],
      group_vat: body["skupinovaDph"],
      status: determine_status(body),
      bank_accounts: bank_accounts,
      source_url: "https://adisreg.mfcr.cz/adis/jeAkt662/PlatceDPH.htm?dic=#{dic}",
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp determine_status(body) do
    cond do
      body["nespolehlivyPlatce"] == true -> "unreliable"
      body["datumZruseni"] != nil -> "cancelled"
      body["platceDph"] == true -> "active"
      true -> "unknown"
    end
  end

  defp parse_unreliable_response(body, dic) do
    %{
      dic: dic,
      unreliable: body["nespolehlivy"] == true || body["nespolehlivyPlatce"] == true,
      unreliable_since: body["nespolehlivyOd"],
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp parse_bank_accounts(body) do
    accounts = body["bankovniUcty"] || body["ucty"] || []

    Enum.map(accounts, fn acc ->
      %{
        account_number: acc["cisloUctu"],
        bank_code: acc["kodBanky"],
        iban: acc["iban"],
        registered_since: acc["platnostOd"],
        valid_until: acc["platnostDo"]
      }
    end)
  end

  ## Caching

  defp get_from_cache(dic) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, dic) do
      [{^dic, data, cached_at}] ->
        if cache_valid?(cached_at), do: {:ok, data}, else: :miss

      [] ->
        :miss
    end
  end

  defp put_in_cache(dic, data) do
    ensure_cache_table()
    :ets.insert(@cache_table, {dic, data, DateTime.utc_now() |> DateTime.truncate(:second)})
    :ok
  end

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), cached_at) < @cache_ttl
  end

  defp fetch_and_cache_entity(dic, include_bank_accounts) do
    url = "#{@base_url}/DphSub?dic=#{dic}"

    case make_request(url) do
      {:ok, body} when is_map(body) ->
        bank_accounts =
          if include_bank_accounts do
            case get_bank_accounts(dic) do
              {:ok, accounts} -> accounts
              _ -> []
            end
          else
            []
          end

        formatted = format_detailed_entity(body, dic, bank_accounts)
        put_in_cache(dic, formatted)
        {:ok, formatted}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
