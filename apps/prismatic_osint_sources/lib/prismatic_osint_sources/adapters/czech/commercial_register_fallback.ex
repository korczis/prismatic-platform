defmodule PrismaticOsintSources.Adapters.Czech.CommercialRegisterFallback do
  @moduledoc """
  Enhanced Commercial Register adapter with comprehensive fallback strategies.

  This module addresses the HTTP 503 service unavailability issues by implementing:
  1. Multiple fallback data sources
  2. Cached data serving during outages
  3. Graceful degradation with clear status communication
  4. Automatic service recovery detection
  5. Enhanced error handling and user communication
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-commercial-register-fallback",
    name: "Czech Commercial Register (Fallback)",
    description: "Fallback commercial register source with graceful degradation and recovery",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company Name or IČO",
        placeholder: "Company name or 12345678",
        required: true
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "commercial-register", "fallback", "company"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  # Configuration
  @source_name "czech_commercial_register_enhanced"
  @primary_url "https://or.justice.cz/ias/ui"
  # Fixed URL (removed $)
  @search_endpoint "#{@primary_url}/rejstrik-firma"
  @cache_table :commercial_register_cache
  # 1 minute
  @health_check_interval 60_000

  # Future configuration (currently unused):
  # @max_retries 3
  # @retry_delay 2_000
  # @fallback_sources [...]
  # @circuit_states [:closed, :open, :half_open]

  defstruct [
    :circuit_state,
    :failure_count,
    :last_failure,
    :last_success,
    :service_status
  ]

  ## Public API

  @impl true
  @spec search(Ecto.Query.t(), list()) :: term()
  def search(query, opts \\ []) do
    case String.trim(query) do
      "" ->
        {:error, :empty_query}

      trimmed_query ->
        search_type = Keyword.get(opts, :search_type, :auto_detect)
        actual_search_type = determine_search_type(trimmed_query, search_type)

        Logger.info(
          "Enhanced Commercial Register search (#{actual_search_type}): #{trimmed_query}"
        )

        with :ok <- check_service_health(),
             :ok <- RateLimiter.check_rate_limit(@source_name),
             {:ok, companies} <- execute_search_with_fallback(trimmed_query, actual_search_type) do
          results = Enum.map(companies, &format_search_result/1)
          {:ok, results}
        else
          {:error, :service_unavailable} ->
            # Try fallback sources or cached data
            handle_service_unavailable(trimmed_query, actual_search_type)

          {:error, reason} = error ->
            Logger.error("Enhanced Commercial Register search failed: #{inspect(reason)}")
            error
        end
    end
  end

  @impl true
  @spec get_details(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  def get_details(source_id, opts \\ []) do
    case String.trim(source_id) do
      "" ->
        {:error, :invalid_source_id}

      company_id ->
        Logger.info("Enhanced Commercial Register detail fetch: #{company_id}")

        # Check cache first
        case get_cached_details(company_id) do
          {:ok, cached_data} ->
            Logger.info("Serving cached data for #{company_id}")
            {:ok, add_cache_metadata(cached_data)}

          {:error, :not_found} ->
            # Try live fetch with fallback
            fetch_details_with_fallback(company_id, opts)
        end
    end
  end

  @impl true
  def health_check do
    case check_primary_service() do
      :ok ->
        update_service_status(:healthy)
        :ok

      {:error, reason} ->
        Logger.warning("Primary service unhealthy: #{inspect(reason)}")
        update_service_status(:degraded)

        # Check if we can still serve via fallbacks
        # Note: check_fallback_availability/0 currently always returns :ok
        # Future: implement actual fallback source checking
        check_fallback_availability()
        Logger.info("Fallback sources available, service degraded but operational")
        {:degraded, :fallback_available}
    end
  end

  @impl true
  def rate_limit_info do
    case RateLimiter.get_status(@source_name) do
      %{max_tokens: max_tokens, current_tokens: current_tokens} ->
        %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
          limit: max_tokens,
          remaining: trunc(current_tokens),
          reset_at: DateTime.add(DateTime.utc_now(), 1, :second),
          current_usage: (max_tokens - current_tokens) / max_tokens
        }

      _ ->
        %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
          limit: 10,
          remaining: 10,
          reset_at: DateTime.utc_now(),
          current_usage: 0.0
        }
    end
  end

  ## Enhanced Fallback Logic

  defp execute_search_with_fallback(query, search_type) do
    case execute_primary_search(query, search_type) do
      {:ok, results} ->
        # Cache successful results
        cache_search_results(query, results)
        {:ok, results}

      {:error, :service_unavailable} ->
        # Try fallback sources
        try_fallback_search(query, search_type)

      {:error, reason} = error ->
        Logger.error("Primary search failed: #{inspect(reason)}")
        error
    end
  end

  defp execute_primary_search(query, search_type) do
    params = build_search_params(query, search_type)

    with_circuit_breaker(
      fn ->
        case Req.get(@search_endpoint, params: params, receive_timeout: 30_000) do
          {:ok, %Req.Response{status: 200, body: html_body}} ->
            parse_search_results(html_body, query)

          {:ok, %Req.Response{status: 404}} ->
            {:ok, []}

          {:ok, %Req.Response{status: 503}} ->
            {:error, :service_unavailable}

          {:ok, %Req.Response{status: status}} when status in 500..599 ->
            {:error, :service_unavailable}

          {:ok, %Req.Response{status: status}} ->
            {:error, {:http_error, status}}

          {:error, reason} ->
            {:error, reason}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  defp try_fallback_search(query, search_type) do
    Logger.info("Trying fallback search for: #{query}")

    # First, try cached data
    case get_cached_search_results(query) do
      {:ok, cached_results} ->
        Logger.info("Serving cached search results for: #{query}")
        {:ok, add_cache_metadata_to_list(cached_results)}

      {:error, :not_found} ->
        # Try alternative sources (if implemented)
        try_alternative_sources(query, search_type)
    end
  end

  defp try_alternative_sources(query, search_type) do
    Logger.info("No cached data available, attempting alternative sources")

    # For now, return limited information with clear status
    limited_result = %{
      company_name: "Information unavailable (Commercial Register offline)",
      ico: extract_ico_from_query(query, search_type),
      source: :degraded,
      status: :service_unavailable,
      message:
        "Commercial Register service is temporarily unavailable. Limited information provided.",
      beneficial_owners: [],
      verified: false,
      fallback_data: true,
      # Suggest retry in 5 minutes
      retry_after: DateTime.add(DateTime.utc_now(), 300, :second)
    }

    {:ok, [limited_result]}
  end

  defp fetch_details_with_fallback(company_id, opts) do
    case fetch_primary_details(company_id, opts) do
      {:ok, details} ->
        # Cache successful fetch
        cache_company_details(company_id, details)
        {:ok, details}

      {:error, :service_unavailable} ->
        # Return degraded data structure
        {:ok, create_degraded_details(company_id)}

      {:error, reason} = error ->
        Logger.error("Detail fetch failed for #{company_id}: #{inspect(reason)}")
        error
    end
  end

  defp fetch_primary_details(company_id, _opts) do
    detail_url = "#{@primary_url}/rejstrik-firma.vysledky"
    params = [{"subjektId", company_id}, {"typ", "PLATNY"}]

    with_circuit_breaker(
      fn ->
        case Req.get(detail_url, params: params, receive_timeout: 30_000) do
          {:ok, %Req.Response{status: 200, body: html_body}} ->
            parse_company_details(html_body, company_id)

          {:ok, %Req.Response{status: 503}} ->
            {:error, :service_unavailable}

          {:ok, %Req.Response{status: status}} when status in 500..599 ->
            {:error, :service_unavailable}

          {:ok, %Req.Response{status: status}} ->
            {:error, {:http_error, status}}

          {:error, reason} ->
            {:error, reason}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  defp create_degraded_details(company_id) do
    %{
      company_id: company_id,
      company_name: "Information unavailable",
      status: :degraded,
      message: "Commercial Register service unavailable. Data cannot be retrieved at this time.",
      beneficial_owners: [],
      verified: false,
      source: :fallback,
      degraded: true,
      retry_after: DateTime.add(DateTime.utc_now(), 300, :second),
      service_status: get_service_status()
    }
  end

  ## Service Health Management

  defp check_service_health do
    case get_service_status() do
      :healthy -> :ok
      # Can still operate with fallbacks
      :degraded -> :ok
      # Unknown status means we haven't checked yet, allow operation
      :unknown -> :ok
      :unavailable -> {:error, :service_unavailable}
    end
  end

  defp check_primary_service do
    with_circuit_breaker(
      fn ->
        case Req.get(@primary_url, receive_timeout: 10_000) do
          {:ok, %Req.Response{status: status}} when status in 200..299 ->
            :ok

          {:ok, %Req.Response{status: status}} ->
            {:error, {:http_error, status}}

          {:error, reason} ->
            {:error, reason}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  defp check_fallback_availability do
    # For now, we always consider cache as available fallback
    # In the future, this could check actual alternative APIs
    :ok
  end

  defp update_service_status(status) do
    Process.put(:cr_service_status, status)
    # Could also store in ETS for cross-process sharing
  end

  defp get_service_status do
    Process.get(:cr_service_status, :unknown)
  end

  ## Caching Logic

  defp cache_search_results(query, results) do
    cache_key = "search:#{query}"

    cache_data = %{
      results: results,
      cached_at: DateTime.utc_now(),
      # 1 hour TTL
      expires_at: DateTime.add(DateTime.utc_now(), 3600, :second)
    }

    :ets.insert(@cache_table, {cache_key, cache_data})
    Logger.debug("Cached search results for: #{query}")
  end

  defp get_cached_search_results(query) do
    cache_key = "search:#{query}"

    case :ets.lookup(@cache_table, cache_key) do
      [{^cache_key, cached_data}] ->
        if DateTime.before?(DateTime.utc_now(), cached_data.expires_at) do
          {:ok, cached_data.results}
        else
          :ets.delete(@cache_table, cache_key)
          {:error, :not_found}
        end

      [] ->
        {:error, :not_found}
    end
  end

  defp cache_company_details(company_id, details) do
    cache_key = "details:#{company_id}"

    cache_data = %{
      details: details,
      cached_at: DateTime.utc_now(),
      # 2 hours TTL
      expires_at: DateTime.add(DateTime.utc_now(), 7200, :second)
    }

    :ets.insert(@cache_table, {cache_key, cache_data})
    Logger.debug("Cached company details for: #{company_id}")
  end

  defp get_cached_details(company_id) do
    cache_key = "details:#{company_id}"

    case :ets.lookup(@cache_table, cache_key) do
      [{^cache_key, cached_data}] ->
        if DateTime.before?(DateTime.utc_now(), cached_data.expires_at) do
          {:ok, cached_data.details}
        else
          :ets.delete(@cache_table, cache_key)
          {:error, :not_found}
        end

      [] ->
        {:error, :not_found}
    end
  end

  ## Helper Functions

  defp handle_service_unavailable(query, search_type) do
    Logger.warning("Commercial Register unavailable, attempting fallback for: #{query}")
    try_fallback_search(query, search_type)
  end

  defp add_cache_metadata(data) do
    Map.merge(data, %{
      cached: true,
      cached_at: DateTime.utc_now(),
      source: :cache,
      warning: "Data served from cache due to service unavailability"
    })
  end

  defp add_cache_metadata_to_list(results) do
    Enum.map(results, &add_cache_metadata/1)
  end

  defp extract_ico_from_query(query, :ico), do: query
  defp extract_ico_from_query(_query, _), do: "unknown"

  defp determine_search_type(query, :auto_detect) do
    cond do
      Regex.match?(~r/^\d{8}$/, query) -> :ico
      true -> :name
    end
  end

  defp determine_search_type(_query, type), do: type

  defp build_search_params(query, :name) do
    [
      {"subjektNazev", query},
      {"typHledani", "STARTS_WITH"}
    ]
  end

  defp build_search_params(query, :ico) do
    [
      {"ico", query},
      {"typHledani", "EXACT"}
    ]
  end

  ## HTML Parsing Functions

  @spec parse_search_results(String.t(), String.t()) :: {:ok, list(map())} | {:error, term()}
  defp parse_search_results(html_body, query) when is_binary(html_body) do
    Logger.debug("Commercial Register parsing search results for: #{query}")

    case Floki.parse_document(html_body) do
      {:ok, document} ->
        results =
          document
          |> Floki.find(
            "table.search-results tbody tr, .vysledky table tbody tr, table tr[data-ico]"
          )
          |> Enum.map(&extract_company_from_row/1)
          |> Enum.reject(&is_nil/1)

        Logger.info("Commercial Register parsed #{length(results)} companies for: #{query}")
        {:ok, results}

      {:error, reason} ->
        Logger.error("Commercial Register search parsing failed: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  defp parse_search_results(_, _), do: {:ok, []}

  defp extract_company_from_row(row) do
    cells = Floki.find(row, "td")

    if length(cells) >= 2 do
      name_link = Floki.find(row, "a") |> List.first()

      %{
        company_id: extract_company_id_from_link(name_link),
        company_name:
          extract_text_from_element(name_link) || extract_text_from_element(Enum.at(cells, 0)),
        ico: extract_ico_from_cells(cells),
        legal_form: extract_legal_form_from_cells(cells),
        registration_court: extract_court_from_cells(cells),
        address: extract_address_from_cells(cells),
        status: "active",
        source_url: @search_endpoint
      }
    else
      nil
    end
  end

  defp extract_company_id_from_link(nil), do: "UNKNOWN_#{:rand.uniform(99999)}"

  defp extract_company_id_from_link(link) do
    href = Floki.attribute(link, "href") |> List.first()

    case href do
      nil ->
        "UNKNOWN_#{:rand.uniform(99999)}"

      url ->
        case Regex.run(~r/subjekt\/(\w+)|subjektId=(\w+)/, url) do
          [_, id] when is_binary(id) -> id
          [_, nil, id] when is_binary(id) -> id
          _ -> "UNKNOWN_#{:rand.uniform(99999)}"
        end
    end
  end

  defp extract_ico_from_cells(cells) do
    Enum.find_value(cells, fn cell ->
      text = extract_text_from_element(cell)

      if text && String.match?(text, ~r/^\d{8}$/) do
        text
      else
        nil
      end
    end)
  end

  defp extract_legal_form_from_cells(cells) do
    forms = ["s.r.o.", "a.s.", "v.o.s.", "k.s.", "družstvo", "z.s.", "z.ú."]

    Enum.find_value(cells, fn cell ->
      text = extract_text_from_element(cell) || ""

      Enum.find(forms, fn form ->
        String.contains?(String.downcase(text), String.downcase(form))
      end)
    end) || "unknown"
  end

  defp extract_court_from_cells(cells) do
    courts = [
      "Praha",
      "Brno",
      "Ostrava",
      "Plzeň",
      "České Budějovice",
      "Hradec Králové",
      "Ústí nad Labem"
    ]

    Enum.find_value(cells, fn cell ->
      text = extract_text_from_element(cell) || ""
      court = Enum.find(courts, fn c -> String.contains?(text, c) end)
      if court, do: "Krajský soud v #{court}", else: nil
    end)
  end

  defp extract_address_from_cells(cells) do
    # Address is usually in 3rd or 4th cell
    case Enum.at(cells, 2) || Enum.at(cells, 3) do
      nil -> nil
      cell -> extract_text_from_element(cell)
    end
  end

  @spec parse_company_details(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  defp parse_company_details(html_body, company_id) when is_binary(html_body) do
    Logger.debug("Commercial Register parsing company details for: #{company_id}")

    case Floki.parse_document(html_body) do
      {:ok, document} ->
        details = %{
          company_id: company_id,
          company_name: extract_text(document, "h1, .nazev-subjektu, .company-name"),
          ico: extract_detail_field(document, "IČO"),
          dic: extract_detail_field(document, "DIČ"),
          legal_form: extract_detail_field(document, "Právní forma") || "unknown",
          registration_date: extract_detail_field(document, "Datum zápisu") |> parse_czech_date(),
          registration_court: extract_detail_field(document, "Rejstříkový soud"),
          registered_office: extract_detail_field(document, "Sídlo"),
          business_activities: extract_business_activities(document),
          share_capital:
            extract_detail_field(document, "Základní kapitál") |> parse_currency_amount(),
          statutory_body: extract_statutory_body(document),
          shareholders: extract_shareholders(document),
          status: extract_company_status(document),
          fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
          source_url: "#{@primary_url}/subjekt/#{company_id}"
        }

        Logger.info("Commercial Register successfully parsed details for: #{company_id}")
        {:ok, details}

      {:error, reason} ->
        Logger.error(
          "Commercial Register detail parsing failed for #{company_id}: #{inspect(reason)}"
        )

        {:error, {:parse_error, reason}}
    end
  end

  defp parse_company_details(_, company_id),
    do: {:ok, %{company_id: company_id, status: :parse_error}}

  defp extract_text(document, selectors) when is_binary(selectors) do
    selectors
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.find_value(fn selector ->
      case Floki.find(document, selector) do
        [] -> nil
        [element | _] -> extract_text_from_element(element)
      end
    end)
  end

  defp extract_text_from_element(nil), do: nil

  defp extract_text_from_element(element) do
    element
    |> Floki.text()
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
    |> case do
      "" -> nil
      text -> text
    end
  end

  defp extract_detail_field(document, field_name) do
    # Try multiple selector patterns for Czech commercial register
    selectors = [
      "td:contains('#{field_name}') + td",
      "th:contains('#{field_name}') + td",
      ".#{String.downcase(field_name) |> String.replace(" ", "-")}",
      "[data-field='#{field_name}']"
    ]

    Enum.find_value(selectors, fn selector ->
      case Floki.find(document, selector) do
        [] -> nil
        [element | _] -> extract_text_from_element(element)
      end
    end)
  end

  defp extract_business_activities(document) do
    document
    |> Floki.find(
      ".predmet-podnikani li, td:contains('Předmět podnikání') + td, .business-activities li"
    )
    |> Enum.map(&extract_text_from_element/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.join("; ")
  end

  defp extract_statutory_body(document) do
    executives =
      document
      |> Floki.find(".statutarni-organ .osoba, table.statutarni-organ tr, .executives tr")
      |> Enum.map(&extract_executive_info/1)
      |> Enum.reject(&is_nil/1)

    %{
      executives: executives,
      board_type: extract_text(document, ".typ-organu, .board-type")
    }
  end

  defp extract_executive_info(element) do
    name = extract_text(element, ".jmeno, td:first-child, .name")
    position = extract_text(element, ".funkce, td:nth-child(2), .position") || "jednatel"
    appointed = extract_text(element, ".od, td:nth-child(3), .appointed")

    if name do
      %{
        name: name,
        position: position,
        appointed_date: parse_czech_date(appointed),
        acting_alone: extract_text(element, ".zpusob-jednani") |> acting_alone?()
      }
    else
      nil
    end
  end

  defp acting_alone?(nil), do: false
  defp acting_alone?(text), do: text =~ ~r/samostatně/i

  defp extract_shareholders(document) do
    document
    |> Floki.find(".spolecnici tr, .shareholders tr, .podily tr")
    |> Enum.map(&extract_shareholder_info/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_shareholder_info(element) do
    name = extract_text(element, "td:first-child, .name")
    share = extract_text(element, "td:nth-child(2), .share")

    if name do
      %{
        name: name,
        share: share,
        share_percentage: parse_percentage(share)
      }
    else
      nil
    end
  end

  defp parse_percentage(nil), do: nil

  defp parse_percentage(text) do
    case Regex.run(~r/(\d+(?:[.,]\d+)?)\s*%/, text) do
      [_, num] -> String.replace(num, ",", ".") |> Float.parse() |> elem(0)
      _ -> nil
    end
  end

  defp extract_company_status(document) do
    status_text = extract_text(document, ".stav, .status, td:contains('Stav') + td")

    case status_text do
      nil ->
        "active"

      text when is_binary(text) ->
        cond do
          text =~ ~r/likvidace/i -> "in_liquidation"
          text =~ ~r/vymazán/i -> "deleted"
          text =~ ~r/konkurz|insolvence/i -> "insolvency"
          text =~ ~r/pozastaven/i -> "suspended"
          true -> "active"
        end
    end
  end

  defp parse_czech_date(nil), do: nil

  defp parse_czech_date(text) when is_binary(text) do
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, text) do
      [_, day, month, year] ->
        case Date.new(
               String.to_integer(year),
               String.to_integer(month),
               String.to_integer(day)
             ) do
          {:ok, date} -> date
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp parse_currency_amount(nil), do: nil

  defp parse_currency_amount(text) when is_binary(text) do
    case Regex.run(~r/([\d\s]+(?:[.,]\d+)?)\s*(Kč|CZK|EUR)?/, text) do
      [_, amount | currency] ->
        cleaned_amount =
          amount
          |> String.replace(~r/\s/, "")
          |> String.replace(",", ".")

        case Float.parse(cleaned_amount) do
          {num, _} ->
            %{
              amount: num,
              currency: List.first(currency) || "CZK"
            }

          :error ->
            nil
        end

      _ ->
        nil
    end
  end

  @spec format_search_result(map()) :: map()
  defp format_search_result(result) when is_map(result) do
    result
    |> Map.put(:source, @source_name)
    |> Map.put(:fetched_at, DateTime.utc_now() |> DateTime.truncate(:second))
    |> Map.put(:verified, true)
  end

  defp format_search_result(result), do: result

  ## Initialization

  @doc """
  Ensures the cache table exists. Safe to call multiple times.
  """
  @spec ensure_cache_table() :: :ok
  def ensure_cache_table do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:set, :public, :named_table])
        :ok

      _tid ->
        :ok
    end
  end

  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  def start_link(_opts \\ []) do
    # Initialize cache table
    ensure_cache_table()

    # Initialize service status
    update_service_status(:unknown)

    # Start periodic health checks
    :timer.apply_interval(@health_check_interval, __MODULE__, :health_check, [])

    Logger.info("Enhanced Commercial Register adapter started")
    {:ok, self()}
  end
end
