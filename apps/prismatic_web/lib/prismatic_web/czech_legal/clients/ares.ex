# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.CzechLegal.Clients.Ares do
  @moduledoc """
  ARES (Access to Registers of Economic Subjects) API client.

  Official Czech government API for accessing business registry data.

  ## API Documentation
  - Base URL: https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/
  - Documentation: https://ares.gov.cz/dokumentace-rest-api

  ## Features
  - Company lookup by IČO (`GET /ekonomicke-subjekty/{ico}`)
  - Company search by registered name (`POST /ekonomicke-subjekty/vyhledat`)
  - VAT registration status, official business address, legal form

  ## What the ARES v3 base record carries (GitLab #2104)

  Checked against the captured records in `apps/prismatic/test/fixtures/ares/` (see its
  README) and the mapping of `Prismatic.Registries.AresClient`. A field the record does not
  carry is `nil`, never `false` or `[]`:

    * `:legal_form` is the three-digit `pravniForma` code; `:legal_form_text` is its name from
      `Prismatic.Registries.AresClient.legal_form_names/0`, `nil` for any other code.
    * `:vat_payer` is `true` if `seznamRegistraci.stavZdrojeDph` (VAT payers) or
      `stavZdrojeSkDph` (VAT groups) is `AKTIVNI`, `false` if both say the subject is not
      (or no longer) registered, `nil` otherwise. A VAT group member has no own `dic`.
    * `:activities` are the CZ-NACE codes in `czNace` (`description: nil`; the record has no
      names), `nil` when the record has none.
    * `:statutory_body` is always `nil`: statutory bodies are in the VR source
      (`/ekonomicke-subjekty-vr/{ico}`), which this client does not read;
      `Prismatic.Registries.JusticeClient` reads them from the public register.
    * `:status` is `"active"` when the RES or VR register state is `AKTIVNI`,
      `"terminated"` when the record has `datumZaniku`, `"unknown"` otherwise.

  Before #2104 this client read `platceDph`, `cinnosti` and `statutarniOrgan`, which the
  record never carries (every company was a non-payer with no activities and no statutory
  body), crashed on every search hit (`pravniForma` is a string, not a map), searched an
  endpoint that does not exist, and answered a transport exception with an invented company
  record.

  ## Search pages (GitLab #2122)

  A name search reads one page of at most 100 subjects; `pocetCelkem` says how many matched.
  More matches than the page holds are `{:partial, page, total}`, never `{:ok, page}`.

  ## Errors

  An HTTP error or transport failure is `{:error, reason}`; there is no fallback data. A
  search answer without an integer `pocetCelkem` cannot say whether it is complete and is
  an error too.

  ## Rate Limiting
  - No official rate limit
  - Implemented: 60 requests/minute (conservative)
  - Cache TTL: 6 hours

  ## Examples

      {:ok, data} = Ares.get_economic_subject("21893641")
      {:ok, data} = Ares.search_by_name("Navigara AI")
  """

  use GenServer

  alias Prismatic.Registries.AresClient

  require Logger

  @base_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest"
  # 6 hours in seconds
  @cache_ttl 21_600
  @rate_limit_per_minute 60

  # Not `:ares_cache`: `PrismaticOsintSources.Adapters.Czech.Ares` caches its own, differently
  # shaped records under that name, and a shared table let whichever client wrote first
  # poison the other's reads for the TTL.
  @cache_table :prismatic_web_ares_cache

  # StavZdroje values (zdroj `com`) that answer "registered in this source now" / "not".
  @registered_states ["AKTIVNI"]
  @not_registered_states ["NEEXISTUJICI", "HISTORICKY", "ZANIKLY"]

  # Client API

  @doc """
  Get economic subject data by IČO.

  Returns complete company information from ARES registry.

  ## Examples

      {:ok, data} = Ares.get_economic_subject("21893641")
  """
  @spec get_economic_subject(String.t()) :: {:ok, map()} | {:error, term()}
  def get_economic_subject(ico) do
    # An IČO is eight digits; anything else would be interpolated into the request path.
    if is_binary(ico) and String.match?(ico, ~r/^\d{8}$/),
      do: cached_or_fetch(ico),
      else: {:error, {:invalid_ico, ico}}
  end

  defp cached_or_fetch(ico) do
    case get_from_cache(ico) do
      {:ok, cached_data} ->
        Logger.debug("ARES cache hit for IČO: #{ico}")
        {:ok, cached_data}

      :miss ->
        fetch_and_cache_subject(ico)
    end
  end

  @doc """
  Search for companies by registered business name (`obchodniJmeno`).

  Returns list of matching companies; `{:ok, []}` means ARES answered and nothing matched.
  When ARES matched more than the 100 subjects it returns, the answer is
  `{:partial, first_100, total}` with the `pocetCelkem` ARES stated.

  ## Examples

      {:ok, results} = Ares.search_by_name("Navigara")
  """
  @spec search_by_name(String.t()) ::
          {:ok, list(map())} | {:partial, list(map()), pos_integer()} | {:error, term()}
  def search_by_name(name) do
    {:post, url, body} = search_request(name)

    case Req.post(url, json: body, headers: [{"accept", "application/json"}]) do
      {:ok, %{status: 200, body: response}} ->
        parse_search_response(response)

      {:ok, %{status: status}} ->
        Logger.error("ARES search failed with status #{status}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("ARES search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc false
  # The ARES v3 name search: `POST /ekonomicke-subjekty/vyhledat` with `obchodniJmeno` (the
  # client used to GET an endpoint that does not exist, GitLab #2104). Public for offline
  # tests.
  @spec search_request(String.t()) :: {:post, String.t(), map()}
  def search_request(name) do
    {:post, "#{@base_url}/ekonomicke-subjekty/vyhledat", %{"obchodniJmeno" => name, "start" => 0, "pocet" => 100}}
  end

  ## Private Implementation

  defp fetch_and_cache_subject(ico) do
    url = "#{@base_url}/ekonomicke-subjekty/#{ico}"

    case Req.get(url, headers: [{"accept", "application/json"}]) do
      {:ok, %{status: 200, body: body}} ->
        with {:ok, data} <- subject_result(body, ico) do
          put_in_cache(ico, data)
          {:ok, data}
        end

      {:ok, %{status: 404}} ->
        Logger.warning("ARES: IČO #{ico} not found")
        {:error, :not_found}

      {:ok, %{status: status}} ->
        Logger.error("ARES request failed with status #{status}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("ARES request failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc false
  # The ETS table this client caches in. Public for offline tests.
  @spec cache_table() :: atom()
  def cache_table, do: @cache_table

  @doc false
  # A `200` body that is not an ARES record is an error and is not cached: it used to come
  # back as `{:ok, %{error: :parse_error}}` and stay in the cache for the TTL. Public for
  # offline tests.
  @spec subject_result(map() | String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def subject_result(body, ico) do
    case parse_subject_response(body, ico) do
      %{error: :parse_error} -> {:error, {:parse_error, bounded(body)}}
      # An error object answered with 200 (`%{"kod" => ...}`) is not a record.
      %{raw_data: raw} when not is_map_key(raw, "ico") -> {:error, {:unexpected_response, bounded(body)}}
      data -> {:ok, data}
    end
  end

  @doc false
  # Maps an ARES v3 base record (decoded, or the raw JSON body) to this client's result.
  # Public so the mapping can be checked against captured records offline (GitLab #2104).
  @spec parse_subject_response(map() | String.t(), String.t()) :: map()
  def parse_subject_response(body, ico) do
    case decode(body) do
      %{} = json when map_size(json) > 0 ->
        json
        |> map_subject()
        |> Map.merge(%{
          ico: ico,
          source: "ares",
          retrieved_at: DateTime.truncate(DateTime.utc_now(), :second),
          raw_data: json
        })

      _empty_or_invalid ->
        Logger.error("Empty or invalid ARES response")
        %{ico: ico, error: :parse_error, raw_body: body}
    end
  end

  @doc false
  # Maps an ARES v3 search answer (`ekonomickeSubjekty`) to this client's results. A body that
  # is not a search answer is an error, not an empty result. A page holding fewer subjects
  # than `pocetCelkem` is `{:partial, page, total}` (GitLab #2122). Public for offline tests.
  @spec parse_search_response(map() | String.t()) ::
          {:ok, [map()]} | {:partial, [map()], pos_integer()} | {:error, term()}
  def parse_search_response(body) do
    case decode(body) do
      %{"pocetCelkem" => 0} ->
        {:ok, []}

      # Every subject must be a record: a dropped entry would make a complete page read as
      # cut off, and an empty page under a positive total contradicts itself.
      %{"ekonomickeSubjekty" => [_ | _] = subjects, "pocetCelkem" => total}
      when is_integer(total) and total > 0 ->
        if Enum.all?(subjects, &is_map/1) do
          subjects
          |> Enum.map(&(&1 |> map_subject() |> search_fields()))
          |> search_page(total)
        else
          {:error, {:unexpected_response, bounded(body)}}
        end

      _other ->
        {:error, {:unexpected_response, bounded(body)}}
    end
  end

  defp search_page(results, total) when total > length(results), do: {:partial, results, total}
  defp search_page(results, _total), do: {:ok, results}

  defp search_fields(subject) do
    Map.take(subject, [:ico, :company_name, :legal_form, :legal_form_text, :address, :status])
  end

  # `vat_payer` is true or false from the DPH source state and nil when the record does not
  # say; `activities` is nil without `czNace` (unknown, not "no activities"); `statutory_body`
  # is nil. They were `false`, `[]` and nil whatever the record said. Their readers
  # (2026-10-20): `PrismaticWeb.Contexts.CzechLegalIntelligence` passes the result on as
  # `{:ares, data}` without reading these fields; no lib module or template reads `vat_payer`,
  # `activities` or `statutory_body` of it. (`PrismaticWeb.CzechLegal.Orchestrator` reads
  # `[:ares, :activities] || []`, but its `:ares` source is not this client.)
  defp map_subject(json) do
    legal_form = legal_form_code(json["pravniForma"])

    %{
      ico: json["ico"],
      company_name: json["obchodniJmeno"],
      legal_form: legal_form,
      legal_form_text: legal_form && Map.get(AresClient.legal_form_names(), legal_form),
      status: determine_status(json),
      address: parse_address(json["sidlo"]),
      registration_date: parse_date(json["datumVzniku"]),
      termination_date: parse_date(json["datumZaniku"]),
      vat_number: json["dic"],
      vat_group_number: json["dicSkDph"],
      vat_payer: vat_payer(json),
      activities: parse_activities(json["czNace"]),
      # Statutory bodies are in the VR source, which this client does not read.
      statutory_body: nil
    }
  end

  defp decode(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> decoded
      {:error, _reason} -> nil
    end
  end

  defp decode(body), do: body

  defp bounded(body) when is_binary(body), do: String.slice(body, 0, 500)
  defp bounded(body), do: body

  defp legal_form_code(code) when is_binary(code) and code != "", do: code
  defp legal_form_code(_other), do: nil

  # A VAT group member is a VAT payer although its own register says NEEXISTUJICI.
  defp vat_payer(json) do
    vat = registration_state(json, "stavZdrojeDph")
    vat_group = registration_state(json, "stavZdrojeSkDph")

    cond do
      true in [vat, vat_group] -> true
      vat == false and vat_group == false -> false
      true -> nil
    end
  end

  defp registration_state(%{"seznamRegistraci" => %{} = registrations}, key) do
    case Map.get(registrations, key) do
      state when state in @registered_states -> true
      state when state in @not_registered_states -> false
      _other -> nil
    end
  end

  defp registration_state(_json, _key), do: nil

  defp parse_address(nil), do: nil

  defp parse_address(address) when is_map(address) do
    parts = [
      address["nazevUlice"],
      address["cisloDomovni"],
      address["nazevObce"],
      address["psc"]
    ]

    %{
      street: address["nazevUlice"],
      house_number: address["cisloDomovni"],
      city: address["nazevObce"],
      postal_code: address["psc"],
      full_address: parts |> Enum.reject(&is_nil/1) |> Enum.join(", ")
    }
  end

  # CZ-NACE codes only: the record carries no activity names.
  defp parse_activities(codes) when is_list(codes) do
    for code <- codes, is_binary(code), do: %{code: code, description: nil}
  end

  defp parse_activities(_missing), do: nil

  defp determine_status(json) do
    registrations = json["seznamRegistraci"] || %{}

    cond do
      registrations["stavZdrojeRes"] == "AKTIVNI" -> "active"
      registrations["stavZdrojeVr"] == "AKTIVNI" -> "active"
      json["datumZaniku"] -> "terminated"
      true -> "unknown"
    end
  end

  defp parse_date(nil), do: nil

  defp parse_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(String.slice(date_string, 0..9)) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  # Caching with ETS

  defp get_from_cache(ico) do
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
  rescue
    ArgumentError ->
      # Table doesn't exist, create it
      :ets.new(@cache_table, [:set, :public, :named_table])
      :miss
  end

  defp put_in_cache(ico, data) do
    :ets.insert(@cache_table, {ico, data, DateTime.truncate(DateTime.utc_now(), :second)})
  rescue
    ArgumentError ->
      :ets.new(@cache_table, [:set, :public, :named_table])
      :ets.insert(@cache_table, {ico, data, DateTime.truncate(DateTime.utc_now(), :second)})
  end

  defp cache_valid?(cached_at) do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(cached_at) < @cache_ttl
  end

  ## GenServer for rate limiting (future enhancement)

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(state) do
    # Initialize rate limiter
    {:ok, Map.put(state, :requests, [])}
  end

  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:check_rate_limit}, _from, state) do
    now = System.monotonic_time(:millisecond)
    one_minute_ago = now - 60_000

    recent_requests = Enum.filter(state.requests, fn ts -> ts > one_minute_ago end)

    if length(recent_requests) < @rate_limit_per_minute do
      {:reply, :ok, %{state | requests: [now | recent_requests]}}
    else
      {:reply, {:error, :rate_limited}, state}
    end
  end
end
