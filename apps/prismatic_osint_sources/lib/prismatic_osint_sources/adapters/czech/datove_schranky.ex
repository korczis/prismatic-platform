defmodule PrismaticOsintSources.Adapters.Czech.DatoveSchranky do
  @moduledoc """
  Datové schránky (Data Mailboxes) adapter.

  Official Czech government data mailbox registry. Data mailboxes are secure
  electronic communication channels used for official correspondence with
  government institutions and between legal entities in the Czech Republic.

  ## Features

  - Search by mailbox ID (ISDS ID)
  - Search by name (natural person, legal entity)
  - Search by IČO (business identification number)
  - Retrieve mailbox type and status
  - Owner information lookup
  - Address verification
  - ETS caching with configurable TTL (default: 12 hours)
  - Rate limiting integration

  ## API Documentation

  - Base URL: https://www.mojedatovaschranka.cz/
  - Public API: https://www.mojedatovaschranka.cz/sds/
  - Documentation: https://www.mojedatovaschranka.cz/sds/p/web/help

  ## Rate Limiting

  - No official rate limit documented
  - Implemented: Conservative 20 requests/minute (5 burst, 1/3sec refill)
  - Cache TTL: 12 hours

  ## Data Structure

  Mailbox record includes:
  - ISDS ID (mailbox identifier)
  - Type (legal entity, natural person, public authority)
  - Status (active, inactive, suspended)
  - Owner name
  - IČO (for legal entities)
  - Address
  - Effective dates

  ## Mailbox Types

  - **PO** - Legal entity (právnická osoba)
  - **FO** - Natural person (fyzická osoba)
  - **PFO** - Natural person entrepreneur (podnikající FO)
  - **OVM** - Public authority (orgán veřejné moci)

  ## Examples

      # Search by mailbox ID
      {:ok, mailbox} = DatoveSchranky.search("abc123xyz")

      # Search by company IČO
      {:ok, results} = DatoveSchranky.search_by_ico("12345678")

      # Search by name
      {:ok, results} = DatoveSchranky.search_by_name("Jan Novák")

      # Get mailbox details
      {:ok, details} = DatoveSchranky.get_details("abc123xyz")

      # Check mailbox status
      {:ok, status} = DatoveSchranky.get_status("abc123xyz")

      # Health check
      :ok = DatoveSchranky.health_check()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for investigating official
  communication channels and entity verification.

  **Phase 2A - ALPHA SQUAD**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-datove-schranky",
    name: "Czech Data Boxes (ISDS)",
    description:
      "Czech data box system for official electronic communication and entity verification",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Organization or IČO",
        placeholder: "Company name or 12345678",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "data-boxes", "isds", "communication", "verification"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://www.mojedatovaschranka.cz/sds"
  @source_name "czech_datove_schranky"
  @cache_table :datove_schranky_cache
  @cache_ttl 43_200

  # Mailbox type codes
  @mailbox_types %{
    "PO" => "Legal Entity",
    "FO" => "Natural Person",
    "PFO" => "Natural Person Entrepreneur",
    "OVM" => "Public Authority"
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
         {:ok, results} <- search_mailbox(query, opts) do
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
    # source_id is ISDS ID
    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, mailbox_data} <- get_by_id(source_id) do
      {:ok, mailbox_data}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Test with a basic search query
    case make_request("/p/download/searchDataBox", %{"ic" => "00000000"}) do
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
          limit: 5,
          remaining: 5,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API (Data Mailbox-specific functionality)

  @doc """
  Search for data mailbox by various criteria.

  Automatically determines search type based on query format:
  - ISDS ID (7+ alphanumeric characters)
  - IČO (8 digits)
  - Name (anything else)

  ## Examples

      iex> DatoveSchranky.search_mailbox("abc123xyz")
      {:ok, [%{isds_id: "abc123xyz", ...}]}

      iex> DatoveSchranky.search_mailbox("12345678")
      {:ok, [%{ico: "12345678", ...}]}
  """
  @spec search_mailbox(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_mailbox(query, opts \\ []) when is_binary(query) do
    Logger.info("Searching data mailboxes for: #{query}")

    cond do
      # ISDS ID pattern (7+ alphanumeric)
      String.match?(query, ~r/^[a-zA-Z0-9]{7,}$/) ->
        search_by_id(query)

      # IČO pattern (8 digits)
      String.match?(query, ~r/^\d{8}$/) ->
        search_by_ico(query, opts)

      # Name search
      true ->
        search_by_name(query, opts)
    end
  end

  @doc """
  Get data mailbox by ISDS ID.

  ## Examples

      iex> DatoveSchranky.get_by_id("abc123xyz")
      {:ok, %{isds_id: "abc123xyz", type: "PO", status: :active, ...}}
  """
  @spec get_by_id(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_by_id(isds_id) when is_binary(isds_id) do
    Logger.info("Fetching data mailbox details for ID: #{isds_id}")

    case get_from_cache(isds_id) do
      {:ok, cached_data} ->
        Logger.debug("Data mailbox cache hit for ID: #{isds_id}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_by_id(isds_id)
    end
  end

  @doc """
  Search for data mailbox by IČO.

  ## Examples

      iex> DatoveSchranky.search_by_ico("12345678")
      {:ok, [%{ico: "12345678", isds_id: "abc123", ...}]}
  """
  @spec search_by_ico(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_ico(ico, _opts \\ []) when is_binary(ico) do
    Logger.info("Searching data mailbox by IČO: #{ico}")

    case make_request("/p/download/searchDataBox", %{"ic" => ico}) do
      {:ok, %{"dataBoxes" => [_ | _] = mailboxes}} ->
        formatted = Enum.map(mailboxes, &format_mailbox/1)
        {:ok, formatted}

      {:ok, %{"dataBoxes" => []}} ->
        {:ok, []}

      {:ok, _other} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search for data mailbox by name.

  ## Examples

      iex> DatoveSchranky.search_by_name("Jan Novák")
      {:ok, [%{name: "Jan Novák", isds_id: "xyz789", ...}]}
  """
  @spec search_by_name(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_name(name, opts \\ []) when is_binary(name) do
    Logger.info("Searching data mailbox by name: #{name}")

    limit = Keyword.get(opts, :limit, 50)

    case make_request("/p/download/searchDataBox", %{"name" => name, "count" => limit}) do
      {:ok, %{"dataBoxes" => [_ | _] = mailboxes}} ->
        formatted = Enum.map(mailboxes, &format_mailbox/1)
        {:ok, formatted}

      {:ok, %{"dataBoxes" => []}} ->
        {:ok, []}

      {:ok, _other} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search by ISDS ID directly.
  """
  @spec search_by_id(String.t()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_id(isds_id) when is_binary(isds_id) do
    case get_by_id(isds_id) do
      {:ok, mailbox} -> {:ok, [mailbox]}
      {:error, :not_found} -> {:ok, []}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get mailbox status.

  Returns current status of the mailbox (active, inactive, suspended).
  """
  @spec get_status(String.t()) :: {:ok, atom()} | {:error, Source.error_reason()}
  def get_status(isds_id) when is_binary(isds_id) do
    case get_by_id(isds_id) do
      {:ok, mailbox} -> {:ok, mailbox.status}
      {:error, reason} -> {:error, reason}
    end
  end

  ## Private Functions - HTTP Requests

  defp make_request(endpoint, params) do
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

    with_circuit_breaker(
      fn ->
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
            Logger.error("Data mailbox API error: status=#{status}, body=#{inspect(body)}")
            {:error, {:api_error, status, inspect(body)}}

          {:error, %{reason: reason}} ->
            Logger.error("Data mailbox request failed: #{inspect(reason)}")
            {:error, {:request_failed, reason}}

          {:error, reason} ->
            Logger.error("Data mailbox unexpected error: #{inspect(reason)}")
            {:error, {:unexpected_error, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  ## Private Functions - Caching

  defp get_from_cache(isds_id) do
    ensure_cache_table()

    case :ets.lookup(@cache_table, isds_id) do
      [{^isds_id, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(isds_id, data) do
    ensure_cache_table()
    :ets.insert(@cache_table, {isds_id, data, DateTime.utc_now() |> DateTime.truncate(:second)})
    :ok
  end

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), cached_at) < @cache_ttl
  end

  defp fetch_and_cache_by_id(isds_id) do
    case make_request("/p/download/dataBox", %{"id" => isds_id}) do
      {:ok, data} ->
        formatted = format_detailed_mailbox(data)
        put_in_cache(isds_id, formatted)
        {:ok, formatted}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions - Formatting

  defp format_as_search_result(mailbox) do
    %{
      source: :czech_datove_schranky,
      source_id: mailbox.isds_id,
      title: build_title(mailbox),
      url: build_url(mailbox),
      data: mailbox,
      confidence: calculate_confidence(mailbox),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        mailbox_type: mailbox.type,
        status: mailbox.status,
        has_ico: mailbox.ico != nil
      }
    }
  end

  defp build_title(mailbox) do
    type_label = Map.get(@mailbox_types, mailbox.type, "Unknown")
    status_label = format_status_label(mailbox.status)
    "#{mailbox.name || "Unknown"} (#{type_label}) - #{status_label}"
  end

  defp format_status_label(status) do
    case status do
      :active -> "Active"
      :inactive -> "Inactive"
      :suspended -> "Suspended"
      _ -> "Unknown"
    end
  end

  defp build_url(mailbox) do
    "https://www.mojedatovaschranka.cz/sds/p/web/box/#{mailbox.isds_id}"
  end

  defp calculate_confidence(mailbox) do
    # Calculate confidence based on data completeness
    fields = [
      mailbox.isds_id,
      mailbox.name,
      mailbox.type,
      mailbox.status,
      mailbox.address
    ]

    present_count = Enum.count(fields, &(&1 != nil))

    # Base confidence: 0.60 + 0.08 per field = max 1.0
    base = 0.60
    per_field = 0.08

    min(base + present_count * per_field, 1.0)
  end

  defp format_mailbox(mailbox_data) do
    %{
      isds_id: get_in(mailbox_data, ["id"]) || get_in(mailbox_data, ["dbID"]),
      type: get_in(mailbox_data, ["type"]) || get_in(mailbox_data, ["dbType"]),
      name: get_in(mailbox_data, ["name"]) || get_in(mailbox_data, ["dbName"]),
      ico: get_in(mailbox_data, ["ic"]),
      status: parse_status(get_in(mailbox_data, ["status"]) || get_in(mailbox_data, ["dbState"])),
      effective_from: parse_date(get_in(mailbox_data, ["dbEffectiveOVM"])),
      address: format_address(mailbox_data)
    }
  end

  defp format_detailed_mailbox(mailbox_data) do
    basic_info = format_mailbox(mailbox_data)

    Map.merge(basic_info, %{
      full_details: %{
        birth_date: parse_date(get_in(mailbox_data, ["birthDate"])),
        nationality: get_in(mailbox_data, ["nationality"]),
        email: get_in(mailbox_data, ["email"]),
        phone: get_in(mailbox_data, ["phone"]),
        pdu_enabled: get_in(mailbox_data, ["pduEnabled"]) == true,
        ovm_code: get_in(mailbox_data, ["ovmCode"]),
        registry_code: get_in(mailbox_data, ["registryCode"])
      }
    })
  end

  defp format_address(mailbox_data) do
    address_data = get_in(mailbox_data, ["address"]) || get_in(mailbox_data, ["dbAddress"])

    case address_data do
      %{} = addr ->
        %{
          street: get_in(addr, ["street"]) || get_in(addr, ["adStreet"]),
          house_number: get_in(addr, ["houseNumber"]) || get_in(addr, ["adNumberInStreet"]),
          city: get_in(addr, ["city"]) || get_in(addr, ["adCity"]),
          postal_code: get_in(addr, ["postalCode"]) || get_in(addr, ["adZipCode"]),
          district: get_in(addr, ["district"]),
          region: get_in(addr, ["region"]),
          country: get_in(addr, ["country"]) || "CZ"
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
      "active" -> :active
      "1" -> :active
      "neaktivní" -> :inactive
      "neaktivni" -> :inactive
      "inactive" -> :inactive
      "0" -> :inactive
      "pozastavený" -> :suspended
      "pozastaveny" -> :suspended
      "suspended" -> :suspended
      "2" -> :suspended
      _ -> :unknown
    end
  end

  defp parse_status(status) when is_integer(status) do
    case status do
      1 -> :active
      0 -> :inactive
      2 -> :suspended
      _ -> :unknown
    end
  end

  defp parse_status(_), do: :unknown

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
end
