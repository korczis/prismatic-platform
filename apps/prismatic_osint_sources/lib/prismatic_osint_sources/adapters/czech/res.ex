defmodule PrismaticOsintSources.Adapters.Czech.Res do
  @moduledoc """
  RES (Registr ekonomických subjektů) adapter - Czech Statistical Office.

  Official registry of economic subjects maintained by ČSÚ (Czech Statistical Office).
  Contains comprehensive data about companies, entrepreneurs, and organizations.

  ## Features

  - Search by IČO or company name
  - Business activities (NACE codes)
  - Legal forms
  - Company addresses
  - IČO validation algorithm
  - ETS caching with 6-hour TTL

  ## API Documentation

  - Base URL: https://apl.czso.cz/res/api/v1
  - Website: https://apl.czso.cz/res/
  - No authentication required

  ## Rate Limiting

  - Conservative: 2 requests/second, 60/minute

  ## Examples

      # Search by IČO
      {:ok, results} = Res.search("21893641")

      # Search by name
      {:ok, results} = Res.search("Navigara AI", limit: 20)

      # Get details
      {:ok, entity} = Res.get_details("21893641")

      # Validate IČO
      true = Res.valid_ico?("21893641")

  ## Absorbed From

  Originally from `garden/sig` - Sig.OSINT.Providers.RES
  **GARDEN Absorption - December 2025**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-res",
    name: "Czech RES Registry",
    description: "Czech register of economic subjects with business entity lookups",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company Name or IČO",
        placeholder: "Company name or 12345678",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "economic-subjects", "business", "res", "registry"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://apl.czso.cz/res/api/v1"
  @source_name "czech_res"
  @cache_table :res_cache
  @cache_ttl 21_600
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
  def search(query, opts \\ []) do
    query = String.trim(query)

    if query == "" do
      {:error, :empty_query}
    else
      limit = Keyword.get(opts, :limit, 100)

      with :ok <- RateLimiter.check_rate_limit(@source_name) do
        if valid_ico?(query) do
          search_by_ico(query)
        else
          search_by_name(query, limit)
        end
      end
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, opts \\ []) do
    ico = String.trim(source_id)

    unless valid_ico?(ico) do
      {:error, :invalid_ico}
    else
      include_activities = Keyword.get(opts, :include_activities, true)

      case get_from_cache(ico) do
        {:ok, cached_data} ->
          Logger.debug("RES cache hit for IČO: #{ico}")
          {:ok, cached_data}

        :miss ->
          with :ok <- RateLimiter.check_rate_limit(@source_name) do
            fetch_and_cache_entity(ico, include_activities)
          end
      end
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Test with ČSÚ's own IČO
    case make_request("/subjects/by-ico/00025593") do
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
        %Source.RateLimitStatus{
          limit: 60,
          remaining: 60,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API

  @doc """
  Validates Czech IČO using the official checksum algorithm.

  ## Examples

      iex> Res.valid_ico?("21893641")
      true

      iex> Res.valid_ico?("12345678")
      false
  """
  @spec valid_ico?(String.t()) :: boolean()
  def valid_ico?(ico) when is_binary(ico) do
    if String.match?(ico, ~r/^\d{8}$/) do
      # IČO validation: weighted sum mod 11
      sum =
        ico
        |> String.graphemes()
        |> Enum.take(7)
        |> Enum.with_index()
        |> Enum.reduce(0, fn {digit, index}, acc ->
          weight = 8 - index
          acc + String.to_integer(digit) * weight
        end)

      remainder = rem(sum, 11)

      control_digit =
        case remainder do
          0 -> 1
          1 -> 0
          _ -> 11 - remainder
        end

      last_digit = String.at(ico, 7) |> String.to_integer()
      control_digit == last_digit
    else
      false
    end
  end

  def valid_ico?(_), do: false

  @doc """
  Get business activities (NACE codes) for an entity.
  """
  @spec get_activities(String.t()) :: {:ok, [map()]} | {:error, term()}
  def get_activities(ico) do
    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      case make_request("/subjects/#{ico}/activities") do
        {:ok, %{"activities" => activities}} when is_list(activities) ->
          {:ok, Enum.map(activities, &format_activity/1)}

        {:ok, _} ->
          {:ok, []}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  ## Private Functions

  defp search_by_ico(ico) do
    case make_request("/subjects/by-ico/#{ico}") do
      {:ok, body} when is_map(body) ->
        {:ok, [format_as_search_result(body)]}

      {:ok, _} ->
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp search_by_name(name, limit) do
    encoded = URI.encode_www_form(name)

    case make_request("/subjects/search?q=#{encoded}&limit=#{limit}") do
      {:ok, %{"subjects" => subjects}} when is_list(subjects) ->
        results = Enum.map(subjects, &format_as_search_result/1)
        {:ok, results}

      {:ok, _} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp make_request(endpoint) do
    with_circuit_breaker(
      fn ->
        url = @base_url <> endpoint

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
            Logger.error("RES API error: status=#{status}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, reason} ->
            Logger.error("RES request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  defp format_as_search_result(entity) do
    ico = entity["ico"] || entity["id"]

    %{
      source: :czech_res,
      source_id: ico,
      title: entity["nazev"] || entity["name"] || "Unknown",
      url: "https://apl.czso.cz/res/detail?ico=#{ico}",
      data: %{
        ico: ico,
        name: entity["nazev"] || entity["name"],
        legal_form: extract_legal_form(entity),
        address: extract_address(entity),
        registration_date: entity["datumVzniku"],
        status: entity["stav"] || "active",
        nace_main: entity["hlavniCinnost"]
      },
      confidence: 0.95,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        region: "Czech Republic",
        source_type: :official_registry
      }
    }
  end

  defp format_detailed_entity(entity, ico) do
    %{
      ico: ico,
      name: entity["nazev"] || entity["name"],
      legal_form: extract_legal_form(entity),
      address: extract_address(entity),
      registration_date: entity["datumVzniku"],
      termination_date: entity["datumZaniku"],
      status: entity["stav"] || "active",
      nace_main: entity["hlavniCinnost"],
      entity_type: entity["typSubjektu"],
      size_category: entity["velikostniKategorie"],
      source_url: "https://apl.czso.cz/res/detail?ico=#{ico}",
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp extract_legal_form(entity) do
    case entity["pravniForma"] do
      %{"kod" => code, "nazev" => name} -> %{code: code, name: name}
      code when is_binary(code) -> %{code: code, name: nil}
      _ -> nil
    end
  end

  defp extract_address(entity) do
    addr = entity["adresa"] || entity["sidlo"]

    if addr do
      %{
        street: addr["ulice"],
        city: addr["obec"],
        postal_code: addr["psc"],
        district: addr["okres"]
      }
    else
      nil
    end
  end

  defp format_activity(activity) do
    %{
      code: activity["kod"],
      name: activity["nazev"],
      main: activity["hlavni"] == true
    }
  end

  ## Caching

  defp get_from_cache(ico) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, ico) do
      [{^ico, data, cached_at}] ->
        if cache_valid?(cached_at), do: {:ok, data}, else: :miss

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

  defp fetch_and_cache_entity(ico, include_activities) do
    case make_request("/subjects/by-ico/#{ico}") do
      {:ok, entity} when is_map(entity) ->
        formatted = format_detailed_entity(entity, ico)

        formatted =
          if include_activities do
            case get_activities(ico) do
              {:ok, activities} -> Map.put(formatted, :activities, activities)
              _ -> Map.put(formatted, :activities, [])
            end
          else
            formatted
          end

        put_in_cache(ico, formatted)
        {:ok, formatted}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
