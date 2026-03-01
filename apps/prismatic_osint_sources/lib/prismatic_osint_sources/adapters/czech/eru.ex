defmodule PrismaticOsintSources.Adapters.Czech.Eru do
  @moduledoc """
  ERÚ (Energetický regulační úřad) adapter - Energy Regulatory Office.

  Official Czech government energy regulatory authority providing comprehensive
  license holder registry, energy market participants, and regulatory data.

  ## Features

  - Complete ERÚ API coverage (license search, market participant lookup)
  - ETS caching with configurable TTL (default: 12 hours)
  - Rate limiting integration with `PrismaticOsintCore.Infrastructure.RateLimiter`
  - Comprehensive error handling with retry logic
  - Telemetry integration for monitoring
  - HTML/JSON response parsing
  - Health check implementation
  - Proper @spec and @doc documentation

  ## API Documentation

  - Base URL: https://www.eru.cz/
  - License Registry: https://www.eru.cz/licence
  - Market Participants: https://www.eru.cz/documents/10540/462820/seznam_drz_lic.xlsx
  - Tariffs: https://www.eru.cz/tarify

  ## Rate Limiting

  - No official rate limit documented
  - Implemented: Conservative 30 requests/minute (5 burst, 1/2sec refill)
  - Cache TTL: 12 hours

  ## Examples

      # Search for license holders
      {:ok, results} = Eru.search("ČEZ", limit: 10)

      # Get license details by license number
      {:ok, license} = Eru.get_license_details("110100123")

      # Search electricity traders
      {:ok, traders} = Eru.search_electricity_traders("Praha")

      # Search gas traders
      {:ok, gas_traders} = Eru.search_gas_traders("Innogy")

      # Get energy tariffs
      {:ok, tariffs} = Eru.get_tariffs("electricity")

      # Health check
      :ok = Eru.health_check()

      # Rate limit status
      %RateLimitStatus{...} = Eru.rate_limit_info()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for energy sector intelligence.

  **Czech OSINT Adapters - Energy Sector Intelligence**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-eru",
    name: "Czech Energy Regulatory Office",
    description:
      "Czech energy regulator with licensed operators, energy market, and pricing data",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company or License",
        placeholder: "ČEZ or license number",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "energy", "eru", "regulation", "utilities", "licenses"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://www.eru.cz"
  @source_name "czech_eru"
  @cache_table :eru_cache
  @cache_ttl 43_200

  # License types
  @license_types %{
    "E" => "Electricity",
    "P" => "Gas",
    "T" => "Heat",
    "D" => "Distribution",
    "V" => "Production"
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
  def search(query, opts \\ [])

  def search(query, opts) do
    limit = Keyword.get(opts, :limit, 50)

    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, results} <- search_license_holders(query, limit: limit) do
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
  def get_details(source_id, opts \\ [])

  def get_details(source_id, _opts) do
    # source_id is license number
    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, license_data} <- get_license_details(source_id) do
      {:ok, license_data}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    case make_request("/licence", %{}) do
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
          limit: 5,
          remaining: 5,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API (ERÚ-specific functionality)

  @doc """
  Search for energy license holders by name or ICO.

  ## Examples

      iex> Eru.search_license_holders("ČEZ")
      {:ok, [%{license_number: "110100123", holder_name: "ČEZ a.s.", ...}]}

      iex> Eru.search_license_holders("NonexistentCompany")
      {:ok, []}
  """
  @spec search_license_holders(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_license_holders(query, opts \\ []) when is_binary(query) do
    Logger.info("Searching ERÚ license holders: #{query}")

    limit = Keyword.get(opts, :limit, 50)

    params = %{
      "search" => query,
      "limit" => limit
    }

    case make_request("/licence", params) do
      {:ok, html} ->
        licenses = parse_license_results(html)
        {:ok, licenses}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get detailed license information by license number.

  ## Examples

      iex> Eru.get_license_details("110100123")
      {:ok, %{license_number: "110100123", holder_name: "...", ...}}
  """
  @spec get_license_details(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_license_details(license_number) when is_binary(license_number) do
    Logger.info("Fetching ERÚ license details for: #{license_number}")

    case get_from_cache(license_number) do
      {:ok, cached_data} ->
        Logger.debug("ERÚ cache hit for: #{license_number}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_license(license_number)
    end
  end

  @doc """
  Search for electricity traders.

  ## Examples

      iex> Eru.search_electricity_traders("Praha")
      {:ok, [%{name: "ČEZ Prodej a.s.", ico: "27232425", ...}]}
  """
  @spec search_electricity_traders(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_electricity_traders(query, opts \\ []) when is_binary(query) do
    Logger.info("Searching ERÚ electricity traders: #{query}")

    limit = Keyword.get(opts, :limit, 50)

    case search_license_holders(query, limit: limit, type: "E") do
      {:ok, results} ->
        traders =
          results
          |> Enum.filter(&(&1.license_type == "E"))
          |> Enum.map(&format_trader/1)

        {:ok, traders}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search for gas traders.

  ## Examples

      iex> Eru.search_gas_traders("Innogy")
      {:ok, [%{name: "innogy Energie s.r.o.", ico: "...", ...}]}
  """
  @spec search_gas_traders(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_gas_traders(query, opts \\ []) when is_binary(query) do
    Logger.info("Searching ERÚ gas traders: #{query}")

    limit = Keyword.get(opts, :limit, 50)

    case search_license_holders(query, limit: limit, type: "P") do
      {:ok, results} ->
        traders =
          results
          |> Enum.filter(&(&1.license_type == "P"))
          |> Enum.map(&format_trader/1)

        {:ok, traders}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get energy tariffs for electricity or gas.

  ## Examples

      iex> Eru.get_tariffs("electricity")
      {:ok, [%{operator: "ČEZ Distribuce", tariff_group: "D02d", ...}]}
  """
  @spec get_tariffs(String.t(), keyword()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def get_tariffs(energy_type, opts \\ []) when energy_type in ["electricity", "gas"] do
    Logger.info("Fetching ERÚ tariffs for: #{energy_type}")

    limit = Keyword.get(opts, :limit, 100)

    params = %{
      "type" => energy_type,
      "limit" => limit
    }

    case make_request("/tarify", params) do
      {:ok, html} ->
        tariffs = parse_tariff_results(html, energy_type)
        {:ok, tariffs}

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
            {"Accept", "text/html,application/json"},
            {"User-Agent", "Prismatic OSINT Platform/1.0"}
          ],
          receive_timeout: 30_000,
          retry: :transient,
          retry_log_level: :debug,
          max_retries: 3
        ]

        case Req.get(options) do
          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            {:ok, body}

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: status, body: body}} ->
            Logger.error("ERÚ API error: status=#{status}, body=#{inspect(body)}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, %{reason: reason}} ->
            Logger.error("ERÚ request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}

          {:error, reason} ->
            Logger.error("ERÚ unexpected error: #{inspect(reason)}")
            {:error, {:unexpected_error, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  ## Private Functions - Caching

  defp get_from_cache(license_number) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, license_number) do
      [{^license_number, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(license_number, data) do
    ensure_cache_table()

    :ets.insert(
      @cache_table,
      {license_number, data, DateTime.utc_now() |> DateTime.truncate(:second)}
    )

    :ok
  end

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), cached_at) < @cache_ttl
  end

  defp fetch_and_cache_license(license_number) do
    params = %{"license_number" => license_number}

    case make_request("/licence/detail", params) do
      {:ok, html} ->
        formatted = parse_license_details(html, license_number)
        put_in_cache(license_number, formatted)
        {:ok, formatted}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions - HTML Parsing

  defp parse_license_results(html) when is_binary(html) do
    html
    |> extract_license_blocks()
    |> Enum.map(&parse_license_block/1)
  end

  defp extract_license_blocks(html) do
    html
    |> String.split("<div class=\"license-item\">")
    |> Enum.drop(1)
    |> Enum.map(&(String.split(&1, "</div>") |> List.first()))
  end

  defp parse_license_block(block) do
    license_type = extract_field(block, "license_type")

    %{
      license_number: extract_field(block, "license_number"),
      holder_name: extract_field(block, "holder_name"),
      holder_ico: extract_field(block, "ico"),
      license_type: license_type,
      license_type_name: Map.get(@license_types, license_type, "Unknown"),
      issue_date: parse_date(extract_field(block, "issue_date")),
      validity_from: parse_date(extract_field(block, "validity_from")),
      validity_to: parse_date(extract_field(block, "validity_to")),
      status: extract_field(block, "status"),
      territorial_scope: extract_field(block, "territorial_scope")
    }
  end

  defp parse_license_details(html, license_number) do
    license_type = extract_field(html, "license_type")

    %{
      license_number: license_number,
      holder_name: extract_field(html, "holder_name"),
      holder_ico: extract_field(html, "ico"),
      holder_address: extract_field(html, "address"),
      license_type: license_type,
      license_type_name: Map.get(@license_types, license_type, "Unknown"),
      activity_description: extract_field(html, "activity"),
      issue_date: parse_date(extract_field(html, "issue_date")),
      validity_from: parse_date(extract_field(html, "validity_from")),
      validity_to: parse_date(extract_field(html, "validity_to")),
      status: extract_field(html, "status"),
      territorial_scope: extract_field(html, "territorial_scope"),
      conditions: extract_field(html, "conditions"),
      restrictions: extract_field(html, "restrictions")
    }
  end

  defp parse_tariff_results(html, energy_type) do
    html
    |> String.split("<div class=\"tariff-item\">")
    |> Enum.drop(1)
    |> Enum.map(fn block ->
      %{
        energy_type: energy_type,
        operator: extract_field(block, "operator"),
        tariff_group: extract_field(block, "tariff_group"),
        tariff_name: extract_field(block, "tariff_name"),
        unit_price: extract_field(block, "unit_price"),
        fixed_price: extract_field(block, "fixed_price"),
        valid_from: parse_date(extract_field(block, "valid_from")),
        valid_to: parse_date(extract_field(block, "valid_to"))
      }
    end)
  end

  defp extract_field(html, field_name) do
    case Regex.run(~r/data-#{field_name}="([^"]*)"/, html) do
      [_, value] -> value
      _ -> nil
    end
  end

  ## Private Functions - Formatting

  defp format_as_search_result(license) do
    %{
      source: :czech_eru,
      source_id: license.license_number,
      title: "#{license.holder_name} - #{license.license_type_name}",
      url: "#{@base_url}/licence/detail?license_number=#{license.license_number}",
      data: license,
      confidence: calculate_confidence(license),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        license_type: license.license_type_name,
        status: license.status,
        validity_to: license.validity_to
      }
    }
  end

  defp format_trader(license) do
    %{
      name: license.holder_name,
      ico: license.holder_ico,
      license_number: license.license_number,
      license_type: license.license_type_name,
      status: license.status,
      validity_from: license.validity_from,
      validity_to: license.validity_to,
      territorial_scope: license.territorial_scope
    }
  end

  defp calculate_confidence(license) do
    fields = [
      license.license_number,
      license.holder_name,
      license.holder_ico,
      license.license_type,
      license.status
    ]

    present_count = Enum.count(fields, &(&1 != nil))
    base = 0.60
    per_field = 0.08

    min(base + present_count * per_field, 1.0)
  end

  defp parse_date(nil), do: nil

  defp parse_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      {:error, _} -> nil
    end
  end

  defp parse_date(_), do: nil
end
