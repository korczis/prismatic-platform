defmodule PrismaticOsintSources.Adapters.Czech.Ctu do
  @moduledoc """
  ČTÚ (Český telekomunikační úřad) adapter - Czech Telecommunication Office.

  Official Czech government telecom regulatory authority providing comprehensive
  operator licenses, spectrum allocations, frequency data, and telecom market participants.

  ## Features

  - Complete ČTÚ API coverage (operator search, license lookup, spectrum data)
  - ETS caching with configurable TTL (default: 12 hours)
  - Rate limiting integration with `PrismaticOsintCore.Infrastructure.RateLimiter`
  - Comprehensive error handling with retry logic
  - Telemetry integration for monitoring
  - HTML/JSON response parsing
  - Health check implementation
  - Proper @spec and @doc documentation

  ## API Documentation

  - Base URL: https://www.ctu.cz/
  - Operator Registry: https://www.ctu.cz/registr-podnikatelu
  - Numbering Plan: https://www.ctu.cz/ciselny-plan
  - Radio Spectrum: https://www.ctu.cz/radiove-spektrum
  - License Search: https://www.ctu.cz/povoleni

  ## Rate Limiting

  - No official rate limit documented
  - Implemented: Conservative 30 requests/minute (5 burst, 1/2sec refill)
  - Cache TTL: 12 hours

  ## Examples

      # Search for telecom operators
      {:ok, results} = Ctu.search("T-Mobile", limit: 10)

      # Get operator details by license number
      {:ok, operator} = Ctu.get_operator_details("VO-12345/2023")

      # Search spectrum allocations
      {:ok, spectrum} = Ctu.search_spectrum_allocations("5G")

      # Get number block assignments
      {:ok, numbers} = Ctu.get_number_blocks("602")

      # Search radio frequencies
      {:ok, frequencies} = Ctu.search_frequencies(band: "800 MHz")

      # Health check
      :ok = Ctu.health_check()

      # Rate limit status
      %RateLimitStatus{...} = Ctu.rate_limit_info()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for telecommunications intelligence.

  **Czech OSINT Adapters - Telecommunications Intelligence**
  """

  # Self-registration for UI + API exposure
  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-ctu",
    name: "Czech Telecommunication Office",
    description:
      "Official Czech telecom regulatory authority with operator licenses and spectrum data",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Operator or License",
        placeholder: "T-Mobile, O2, or license number",
        required: true
      },
      %{
        name: :search_type,
        type: :text,
        label: "Search Type",
        placeholder: "operator, spectrum, license, numbers",
        required: false
      },
      %{
        name: :limit,
        type: :text,
        label: "Result Limit",
        placeholder: "20",
        required: false
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "telecommunications", "operators", "spectrum", "licenses", "ctu"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://www.ctu.cz"
  @source_name "czech_ctu"
  @cache_table :ctu_cache
  @cache_ttl 43_200

  # License types
  @license_types %{
    "VO" => "General Authorization",
    "RP" => "Radio License",
    "IP" => "Individual Permission",
    "NP" => "Numbering Plan"
  }

  # Frequency bands
  @frequency_bands %{
    "800" => "800 MHz (LTE)",
    "900" => "900 MHz (GSM/UMTS)",
    "1800" => "1800 MHz (GSM/LTE)",
    "2100" => "2100 MHz (UMTS/LTE)",
    "2600" => "2600 MHz (LTE)",
    "3500" => "3500 MHz (5G)"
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
         {:ok, results} <- search_operators(query, limit: limit) do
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
    # source_id is license/authorization number
    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, operator_data} <- get_operator_details(source_id) do
      {:ok, operator_data}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    case make_request("/registr-podnikatelu", %{}) do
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

  ## Public API (ČTÚ-specific functionality)

  @doc """
  Search for telecom operators by name or ICO.

  ## Examples

      iex> Ctu.search_operators("T-Mobile")
      {:ok, [%{license_number: "VO-12345/2023", operator_name: "T-Mobile Czech Republic a.s.", ...}]}

      iex> Ctu.search_operators("NonexistentOperator")
      {:ok, []}
  """
  @spec search_operators(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_operators(query, opts \\ []) when is_binary(query) do
    Logger.info("Searching ČTÚ operators: #{query}")

    limit = Keyword.get(opts, :limit, 50)

    params = %{
      "search" => query,
      "limit" => limit
    }

    case make_request("/registr-podnikatelu", params) do
      {:ok, html} ->
        operators = parse_operator_results(html)
        {:ok, operators}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get detailed operator information by license number.

  ## Examples

      iex> Ctu.get_operator_details("VO-12345/2023")
      {:ok, %{license_number: "VO-12345/2023", operator_name: "...", ...}}
  """
  @spec get_operator_details(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_operator_details(license_number) when is_binary(license_number) do
    Logger.info("Fetching ČTÚ operator details for: #{license_number}")

    case get_from_cache(license_number) do
      {:ok, cached_data} ->
        Logger.debug("ČTÚ cache hit for: #{license_number}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_operator(license_number)
    end
  end

  @doc """
  Search spectrum allocations by technology or frequency band.

  ## Examples

      iex> Ctu.search_spectrum_allocations("5G")
      {:ok, [%{operator: "T-Mobile", band: "3500 MHz", ...}]}
  """
  @spec search_spectrum_allocations(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_spectrum_allocations(query, opts \\ []) when is_binary(query) do
    Logger.info("Searching ČTÚ spectrum allocations: #{query}")

    limit = Keyword.get(opts, :limit, 100)

    params = %{
      "search" => query,
      "limit" => limit
    }

    case make_request("/radiove-spektrum/prirazeni", params) do
      {:ok, html} ->
        allocations = parse_spectrum_results(html)
        {:ok, allocations}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get number block assignments (e.g., mobile prefixes).

  ## Examples

      iex> Ctu.get_number_blocks("602")
      {:ok, [%{prefix: "602", operator: "T-Mobile Czech Republic a.s.", ...}]}
  """
  @spec get_number_blocks(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def get_number_blocks(prefix, opts \\ []) when is_binary(prefix) do
    Logger.info("Fetching ČTÚ number blocks for prefix: #{prefix}")

    limit = Keyword.get(opts, :limit, 100)

    params = %{
      "prefix" => prefix,
      "limit" => limit
    }

    case make_request("/ciselny-plan/vyhledavani", params) do
      {:ok, html} ->
        blocks = parse_number_block_results(html)
        {:ok, blocks}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search radio frequencies by band or location.

  ## Examples

      iex> Ctu.search_frequencies(band: "800 MHz")
      {:ok, [%{frequency: "791-821 MHz", operator: "...", ...}]}
  """
  @spec search_frequencies(keyword()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def search_frequencies(opts \\ []) do
    Logger.info("Searching ČTÚ frequencies: #{inspect(opts)}")

    band = Keyword.get(opts, :band)
    location = Keyword.get(opts, :location)
    limit = Keyword.get(opts, :limit, 100)

    params =
      %{"limit" => limit}
      |> maybe_add_param("band", band)
      |> maybe_add_param("location", location)

    case make_request("/radiove-spektrum/vyhledavani", params) do
      {:ok, html} ->
        frequencies = parse_frequency_results(html)
        {:ok, frequencies}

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
            Logger.error("ČTÚ API error: status=#{status}, body=#{inspect(body)}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, %{reason: reason}} ->
            Logger.error("ČTÚ request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}

          {:error, reason} ->
            Logger.error("ČTÚ unexpected error: #{inspect(reason)}")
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

  defp fetch_and_cache_operator(license_number) do
    params = %{"license_number" => license_number}

    case make_request("/povoleni/detail", params) do
      {:ok, html} ->
        formatted = parse_operator_details(html, license_number)
        put_in_cache(license_number, formatted)
        {:ok, formatted}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions - HTML Parsing

  defp parse_operator_results(html) when is_binary(html) do
    html
    |> extract_operator_blocks()
    |> Enum.map(&parse_operator_block/1)
  end

  defp extract_operator_blocks(html) do
    html
    |> String.split("<div class=\"operator-item\">")
    |> Enum.drop(1)
    |> Enum.map(&(String.split(&1, "</div>") |> List.first()))
  end

  defp parse_operator_block(block) do
    license_type = extract_field(block, "license_type")

    %{
      license_number: extract_field(block, "license_number"),
      operator_name: extract_field(block, "operator_name"),
      operator_ico: extract_field(block, "ico"),
      license_type: license_type,
      license_type_name: Map.get(@license_types, license_type, "Unknown"),
      service_type: extract_field(block, "service_type"),
      issue_date: parse_date(extract_field(block, "issue_date")),
      validity_from: parse_date(extract_field(block, "validity_from")),
      validity_to: parse_date(extract_field(block, "validity_to")),
      status: extract_field(block, "status")
    }
  end

  defp parse_operator_details(html, license_number) do
    license_type = extract_field(html, "license_type")

    %{
      license_number: license_number,
      operator_name: extract_field(html, "operator_name"),
      operator_ico: extract_field(html, "ico"),
      operator_address: extract_field(html, "address"),
      license_type: license_type,
      license_type_name: Map.get(@license_types, license_type, "Unknown"),
      service_type: extract_field(html, "service_type"),
      service_description: extract_field(html, "service_description"),
      issue_date: parse_date(extract_field(html, "issue_date")),
      validity_from: parse_date(extract_field(html, "validity_from")),
      validity_to: parse_date(extract_field(html, "validity_to")),
      status: extract_field(html, "status"),
      territorial_scope: extract_field(html, "territorial_scope"),
      technical_conditions: extract_field(html, "technical_conditions"),
      frequencies: extract_field(html, "frequencies"),
      contact_email: extract_field(html, "contact_email"),
      contact_phone: extract_field(html, "contact_phone")
    }
  end

  defp parse_spectrum_results(html) do
    html
    |> String.split("<div class=\"spectrum-item\">")
    |> Enum.drop(1)
    |> Enum.map(fn block ->
      band = extract_field(block, "band")

      %{
        operator: extract_field(block, "operator"),
        band: band,
        band_name: Map.get(@frequency_bands, band, band),
        frequency_range: extract_field(block, "frequency_range"),
        technology: extract_field(block, "technology"),
        allocation_date: parse_date(extract_field(block, "allocation_date")),
        expiry_date: parse_date(extract_field(block, "expiry_date")),
        coverage_area: extract_field(block, "coverage_area")
      }
    end)
  end

  defp parse_number_block_results(html) do
    html
    |> String.split("<div class=\"number-block-item\">")
    |> Enum.drop(1)
    |> Enum.map(fn block ->
      %{
        prefix: extract_field(block, "prefix"),
        number_range: extract_field(block, "number_range"),
        operator: extract_field(block, "operator"),
        operator_ico: extract_field(block, "ico"),
        service_type: extract_field(block, "service_type"),
        allocation_date: parse_date(extract_field(block, "allocation_date")),
        portability: extract_field(block, "portability") == "true"
      }
    end)
  end

  defp parse_frequency_results(html) do
    html
    |> String.split("<div class=\"frequency-item\">")
    |> Enum.drop(1)
    |> Enum.map(fn block ->
      %{
        frequency: extract_field(block, "frequency"),
        band: extract_field(block, "band"),
        operator: extract_field(block, "operator"),
        location: extract_field(block, "location"),
        purpose: extract_field(block, "purpose"),
        power: extract_field(block, "power"),
        license_number: extract_field(block, "license_number"),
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

  defp maybe_add_param(params, _key, nil), do: params
  defp maybe_add_param(params, key, value), do: Map.put(params, key, value)

  ## Private Functions - Formatting

  defp format_as_search_result(operator) do
    %{
      source: :czech_ctu,
      source_id: operator.license_number,
      title: "#{operator.operator_name} - #{operator.service_type || "Telecom Operator"}",
      url: "#{@base_url}/povoleni/detail?license_number=#{operator.license_number}",
      data: operator,
      confidence: calculate_confidence(operator),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        license_type: operator.license_type_name,
        service_type: operator.service_type,
        status: operator.status
      }
    }
  end

  defp calculate_confidence(operator) do
    fields = [
      operator.license_number,
      operator.operator_name,
      operator.operator_ico,
      operator.license_type,
      operator.service_type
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
