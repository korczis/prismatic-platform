defmodule Prismatic.Registries.CuzkClient do
  @moduledoc """
  Client for accessing Czech ČÚZK (Český úřad zeměměřický a katastrální) registry.

  Provides access to:
  - Property ownership records (Katastr nemovitostí)
  - Land registry information
  - Property valuations and characteristics
  - Ownership history and transfers
  - Liens and encumbrances
  - Building permits and approvals

  ## IMPORTANT: ČÚZK does not expose a public, unauthenticated search API

  Every endpoint in this module lives under `https://nahlizenidokn.cuzk.cz`,
  and (verified via multiple live round-trips, 2026-07-29) **every** request
  to that host -- including the bare homepage, with no query at all -- ends
  up redirected to a Radware Bot Manager challenge page at
  `validate.perfdrive.com`. The exact redirect chain is not fully stable:
  sometimes it is a direct 302 straight to `validate.perfdrive.com`;
  sometimes (observed from this client's exact User-Agent/header set) it is
  a 301 to a same-organization successor host,
  `https://nahlizenidokn.cuzk.gov.cz`, which itself then redirects to the
  same `validate.perfdrive.com` challenge on the very next hop. Either way,
  the destination is the same bot wall, never real property data -- this is
  not specific to owner-name search, it is a host-level bot-protection gate
  in front of the entire "Nahlížení do KN" web UI. There is no legitimate,
  publicly reachable JSON/HTML endpoint on this host that a server-side
  client can query without solving that challenge, and this module
  intentionally does **not** attempt to solve, bypass, or work around it --
  and specifically does NOT follow redirects itself in order to "confirm"
  the second hop, since chasing redirects to get past the first gate would
  itself start to look like bypass behavior.

  As a result, every public function below can return
  `{:error, :not_publicly_searchable}` -- callers MUST treat that
  distinctly from "no matching records found" (`{:ok, []}`/`{:ok, %{}}`):
  it means ČÚZK was never actually queried, not that the query came back
  empty. If a legitimate authenticated/licensed ČÚZK data channel (e.g. the
  paid ISKN/RÚIAN data services) becomes available, this client should be
  pointed at that instead of the bot-protected public web UI.
  """

  require Logger
  alias Prismatic.Registries.ReqOptions

  @base_url "https://nahlizenidokn.cuzk.cz"

  @doc """
  Search property by address.

  NOTE: verified live (2026-07-29) that this hits the same
  `nahlizenidokn.cuzk.cz` host-level Radware bot-protection challenge as
  `search_by_owner/1` -- see the moduledoc. Returns
  `{:error, :not_publicly_searchable}` rather than a misleading `{:ok, []}`
  when the challenge redirect is detected.

  ## Example (live registry call, not a doctest)

      CuzkClient.search_by_address("Katlářská", "Brno")
      #=> {:ok, [%{parcel_number: "123/4", address: "Katlářská 123, Brno", ...}]}
  """
  @spec search_by_address(term(), term(), term()) :: term()
  def search_by_address(street, city, house_number \\ nil) do
    Logger.info("Searching ČÚZK for property: #{street}, #{city}")

    params = build_address_params(street, city, house_number)

    case make_request("/StrankaObjektu/Objekty/ObjektyVyhledat", params) do
      {:ok, html} ->
        parse_property_search_results(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search property by owner name.

  NOTE: ČÚZK does not expose this as a public, unauthenticated search --
  see the moduledoc. Verified live (2026-07-29): this request is redirected
  to a Radware Bot Manager challenge page rather than returning real data.
  This function detects that redirect and returns
  `{:error, :not_publicly_searchable}` instead of a misleading `{:ok, []}`
  (which would look identical to "searched and found no properties").

  ## Example

  Not written as an `iex>` doctest on purpose: unlike the other examples in
  this module, this one is now syntactically valid and would otherwise be
  picked up and executed as a real network call by every default
  (non-`:live_network`) `mix test` run, via this module's `doctest` call.

      CuzkClient.search_by_owner("Martin Pavlik")
      #=> {:error, :not_publicly_searchable}
  """
  @spec search_by_owner(term()) :: term()
  def search_by_owner(owner_name) when is_binary(owner_name) do
    # An owner is often a natural person (CzechRegistryClient.search_person/1
    # passes the person's name here): the name is not logged.
    Logger.debug("Searching ČÚZK by owner")

    params = %{
      "jmeno" => owner_name,
      "typVyhledavani" => "vlastnik"
    }

    case make_request("/StrankaVlastnika/Vlastnici/VlastniciVyhledat", params) do
      {:ok, html} ->
        parse_owner_search_results(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get detailed property information by parcel number.
  """
  @spec get_property_details(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_property_details(parcel_number, cadastral_area) when is_binary(parcel_number) do
    Logger.info("Fetching property details for parcel: #{parcel_number} in #{cadastral_area}")

    params = %{
      "parcela" => parcel_number,
      "katastralni_uzemi" => cadastral_area
    }

    case make_request("/StrankaParcel/Parcely/ParcelaDetail", params) do
      {:ok, html} ->
        parse_property_details(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get ownership history for a property.
  """
  @spec get_ownership_history(term()) :: {:ok, term()} | {:error, term()}
  def get_ownership_history(property_id) when is_binary(property_id) do
    Logger.info("Fetching ownership history for property: #{property_id}")

    params = %{"nemovitost_id" => property_id}

    case make_request("/StrankaVlastnictvi/Historie/VlastnickaHistorie", params) do
      {:ok, html} ->
        parse_ownership_history(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Check for liens and encumbrances on a property.
  """
  @spec get_liens_and_encumbrances(term()) :: {:ok, term()} | {:error, term()}
  def get_liens_and_encumbrances(property_id) when is_binary(property_id) do
    Logger.info("Checking liens for property: #{property_id}")

    params = %{"nemovitost_id" => property_id}

    case make_request("/StrankaZatizeni/Zatizeni/ZatizeniDetail", params) do
      {:ok, html} ->
        parse_liens_and_encumbrances(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get property valuation information.
  """
  @spec get_property_valuation(term()) :: {:ok, term()} | {:error, term()}
  def get_property_valuation(property_id) when is_binary(property_id) do
    Logger.info("Fetching valuation for property: #{property_id}")

    params = %{"nemovitost_id" => property_id}

    case make_request("/StrankaOceneni/Oceneni/OceneniDetail", params) do
      {:ok, html} ->
        parse_property_valuation(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search building permits related to a property.
  """
  @spec get_building_permits(term()) :: {:ok, term()} | {:error, term()}
  def get_building_permits(property_id) when is_binary(property_id) do
    Logger.info("Searching building permits for property: #{property_id}")

    params = %{"nemovitost_id" => property_id}

    case make_request("/StrankaPovoleni/Povoleni/PovoleniVyhledat", params) do
      {:ok, html} ->
        parse_building_permits(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get cadastral map information for area.
  """
  @spec get_cadastral_map(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_cadastral_map(cadastral_area, coordinates \\ nil) do
    Logger.info("Fetching cadastral map for area: #{cadastral_area}")

    params = %{
      "katastralni_uzemi" => cadastral_area,
      "souradnice" => coordinates
    }

    case make_request("/MapaKatastru/Mapa/MapaZobrazit", params) do
      {:ok, response} ->
        parse_cadastral_map(response)

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private functions

  defp make_request(endpoint, params) do
    url = @base_url <> endpoint

    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
        {"User-Agent", "Mozilla/5.0 (compatible; PrismaticWeb/1.0; OSINT Research Tool)"},
        {"Accept-Language", "cs,en;q=0.9"},
        {"Accept-Encoding", "gzip, deflate"},
        {"Referer", @base_url}
      ],
      # Req >= 0.6.1 no longer decompresses unless asked; this request advertises gzip itself.
      compressed: true,
      receive_timeout: 45_000,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 3,
      # Do NOT auto-follow redirects: nahlizenidokn.cuzk.cz redirects every
      # request (even the bare homepage) to a Radware Bot Manager challenge
      # at validate.perfdrive.com -- sometimes directly, sometimes via an
      # intermediate 301 to a same-organization successor host
      # (nahlizenidokn.cuzk.gov.cz) that itself redirects to the same
      # challenge on the next hop (both confirmed live, 2026-07-29 -- see
      # moduledoc). We do not chase the chain to "confirm" the final hop --
      # that would itself start to look like working around the gate.
      # Every redirect this host produces has been observed to lead to the
      # bot wall and never to real data, so any redirect at all is reported
      # honestly as challenge-gated rather than silently followed and
      # Floki-parsed as if it were a real (empty) search result.
      redirect: false
    ]

    case Req.get(ReqOptions.merge(options)) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: status, headers: headers}} when status in [301, 302, 303, 307, 308] ->
        location = get_location_header(headers)

        Logger.warning(
          "ČÚZK request redirected (#{status}) to #{inspect(location)}; nahlizenidokn.cuzk.cz " <>
            "has no redirect target that has ever been observed to lead anywhere but its " <>
            "Radware bot-protection challenge, so this is reported as not publicly " <>
            "searchable rather than followed"
        )

        {:error, :not_publicly_searchable}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        Logger.error("ČÚZK API error: status=#{status}, body=#{inspect(body)}")
        {:error, {:api_error, status, body}}

      {:error, %{reason: reason}} ->
        Logger.error("ČÚZK request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.error("ČÚZK unexpected error: #{inspect(reason)}")
        {:error, {:unexpected_error, reason}}
    end
  end

  defp get_location_header(headers) do
    headers
    |> Enum.find(fn {key, _value} -> String.downcase(key) == "location" end)
    |> case do
      {_key, [location | _]} -> location
      {_key, location} when is_binary(location) -> location
      nil -> nil
    end
  end

  defp build_address_params(street, city, house_number) do
    base_params = %{
      "ulice" => street,
      "obec" => city
    }

    case house_number do
      nil -> base_params
      number -> Map.put(base_params, "cislo_popisne", number)
    end
  end

  # Parsing functions

  defp parse_property_search_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results = extract_property_entries(document)
        {:ok, results}

      {:error, reason} ->
        Logger.error("Failed to parse ČÚZK property search HTML: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_property_entries(document) do
    document
    |> Floki.find("table.result-table tr, div.property-item")
    # Skip header row
    |> Enum.drop(1)
    |> Enum.map(&parse_property_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_property_entry(element) do
    case Floki.find(element, "td") do
      [address_cell, parcel_cell, area_cell, owner_cell | _] ->
        %{
          address: extract_text(address_cell),
          parcel_number: extract_text(parcel_cell),
          area: extract_text(area_cell),
          owner: extract_text(owner_cell),
          detail_url: extract_property_detail_url(element)
        }

      _ ->
        # Try alternative structure for div-based results
        parse_property_div(element)
    end
  end

  defp parse_property_div(element) do
    %{
      address: extract_property_address(element),
      parcel_number: extract_property_parcel(element),
      area: extract_property_area(element),
      owner: extract_property_owner(element),
      detail_url: extract_property_detail_url(element)
    }
  end

  defp parse_owner_search_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results = extract_owner_entries(document)
        {:ok, results}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_owner_entries(document) do
    document
    |> Floki.find("div.owner-result, table.owner-table tr")
    |> Enum.map(&parse_owner_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_owner_entry(element) do
    %{
      name: extract_owner_name(element),
      birth_number: extract_birth_number(element),
      address: extract_owner_address(element),
      properties: extract_owned_properties(element),
      ownership_type: extract_ownership_type(element)
    }
  end

  defp parse_property_details(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        details = %{
          basic_info: extract_basic_property_info(document),
          ownership: extract_ownership_info(document),
          characteristics: extract_property_characteristics(document),
          location: extract_location_info(document),
          valuation: extract_valuation_info(document),
          restrictions: extract_restrictions(document)
        }

        {:ok, details}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp parse_ownership_history(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        history = extract_ownership_timeline(document)
        {:ok, history}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp parse_liens_and_encumbrances(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        liens = %{
          active_liens: extract_active_liens(document),
          mortgages: extract_mortgages(document),
          easements: extract_easements(document),
          restrictions: extract_legal_restrictions(document)
        }

        {:ok, liens}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp parse_property_valuation(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        valuation = %{
          official_value: extract_official_value(document),
          market_value: extract_market_value(document),
          tax_value: extract_tax_value(document),
          valuation_date: extract_valuation_date(document),
          valuation_method: extract_valuation_method(document)
        }

        {:ok, valuation}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp parse_building_permits(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        permits = extract_permit_entries(document)
        {:ok, permits}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp parse_cadastral_map(response) do
    # For map data, we might receive JSON or image data
    case Jason.decode(response) do
      {:ok, map_data} ->
        {:ok, format_map_data(map_data)}

      {:error, _} ->
        # Might be image data or other format
        {:ok, %{map_data: response, format: :binary}}
    end
  end

  # Utility extraction functions

  defp extract_text(element) do
    element
    |> Floki.text()
    |> String.trim()
  end

  defp extract_property_detail_url(element) do
    element
    |> Floki.find("a")
    |> Floki.attribute("href")
    |> List.first()
    |> case do
      nil -> nil
      url -> @base_url <> url
    end
  end

  # Property-specific extraction functions

  defp extract_property_address(element) do
    element
    |> Floki.find(".address, .property-address")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_property_parcel(element) do
    element
    |> Floki.find(".parcel, .parcel-number")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_property_area(element) do
    element
    |> Floki.find(".area, .property-area")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_property_owner(element) do
    element
    |> Floki.find(".owner, .property-owner")
    |> Floki.text()
    |> String.trim()
  end

  # Owner-specific extraction functions

  defp extract_owner_name(element) do
    element
    |> Floki.find(".owner-name, td:first-child")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_birth_number(element) do
    element
    |> Floki.find(".birth-number, .rc")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_owner_address(element) do
    element
    |> Floki.find(".owner-address")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_owned_properties(element) do
    element
    |> Floki.find(".owned-properties li, .property-list li")
    |> Enum.map(&extract_text/1)
  end

  defp extract_ownership_type(element) do
    element
    |> Floki.find(".ownership-type")
    |> Floki.text()
    |> String.trim()
  end

  # Detailed property info extraction

  defp extract_basic_property_info(document) do
    %{
      parcel_number: extract_detail_field(document, ".parcel-number"),
      cadastral_area: extract_detail_field(document, ".cadastral-area"),
      property_type: extract_detail_field(document, ".property-type"),
      address: extract_detail_field(document, ".full-address"),
      area: extract_detail_field(document, ".total-area"),
      land_use: extract_detail_field(document, ".land-use")
    }
  end

  defp extract_ownership_info(document) do
    %{
      current_owners: extract_current_owners(document),
      ownership_shares: extract_ownership_shares(document),
      acquisition_method: extract_detail_field(document, ".acquisition-method"),
      acquisition_date: extract_detail_field(document, ".acquisition-date")
    }
  end

  defp extract_property_characteristics(document) do
    %{
      building_area: extract_detail_field(document, ".building-area"),
      floors: extract_detail_field(document, ".floors"),
      rooms: extract_detail_field(document, ".rooms"),
      construction_year: extract_detail_field(document, ".construction-year"),
      building_material: extract_detail_field(document, ".building-material"),
      condition: extract_detail_field(document, ".building-condition")
    }
  end

  defp extract_location_info(document) do
    %{
      coordinates: extract_coordinates(document),
      elevation: extract_detail_field(document, ".elevation"),
      access_road: extract_detail_field(document, ".access-road"),
      utilities: extract_utilities(document),
      zoning: extract_detail_field(document, ".zoning")
    }
  end

  defp extract_valuation_info(document) do
    %{
      assessed_value: extract_detail_field(document, ".assessed-value"),
      market_estimate: extract_detail_field(document, ".market-estimate"),
      tax_base: extract_detail_field(document, ".tax-base"),
      last_valuation: extract_detail_field(document, ".last-valuation-date")
    }
  end

  defp extract_restrictions(document) do
    document
    |> Floki.find(".restrictions li, .legal-restrictions li")
    |> Enum.map(&extract_text/1)
  end

  # Ownership history extraction

  defp extract_ownership_timeline(document) do
    document
    |> Floki.find(".ownership-history tr, .timeline-item")
    |> Enum.drop(1)
    |> Enum.map(&parse_ownership_event/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_ownership_event(element) do
    %{
      date: extract_detail_field(element, ".event-date"),
      event_type: extract_detail_field(element, ".event-type"),
      previous_owner: extract_detail_field(element, ".previous-owner"),
      new_owner: extract_detail_field(element, ".new-owner"),
      method: extract_detail_field(element, ".transfer-method"),
      document_reference: extract_detail_field(element, ".document-ref")
    }
  end

  # Liens and encumbrances extraction

  defp extract_active_liens(document) do
    document
    |> Floki.find(".active-liens tr")
    |> Enum.drop(1)
    |> Enum.map(&parse_lien_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_lien_entry(element) do
    %{
      type: extract_detail_field(element, ".lien-type"),
      creditor: extract_detail_field(element, ".creditor"),
      amount: extract_detail_field(element, ".lien-amount"),
      registration_date: extract_detail_field(element, ".registration-date"),
      status: extract_detail_field(element, ".lien-status")
    }
  end

  defp extract_mortgages(document) do
    document
    |> Floki.find(".mortgages tr")
    |> Enum.drop(1)
    |> Enum.map(&parse_mortgage_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_mortgage_entry(element) do
    %{
      bank: extract_detail_field(element, ".mortgage-bank"),
      amount: extract_detail_field(element, ".mortgage-amount"),
      registration_date: extract_detail_field(element, ".mortgage-date"),
      status: extract_detail_field(element, ".mortgage-status")
    }
  end

  defp extract_easements(document) do
    document
    |> Floki.find(".easements li")
    |> Enum.map(&extract_text/1)
  end

  defp extract_legal_restrictions(document) do
    document
    |> Floki.find(".legal-restrictions li")
    |> Enum.map(&extract_text/1)
  end

  # Building permits extraction

  defp extract_permit_entries(document) do
    document
    |> Floki.find(".permits tr, .permit-item")
    |> Enum.drop(1)
    |> Enum.map(&parse_permit_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_permit_entry(element) do
    %{
      permit_number: extract_detail_field(element, ".permit-number"),
      permit_type: extract_detail_field(element, ".permit-type"),
      issue_date: extract_detail_field(element, ".issue-date"),
      authority: extract_detail_field(element, ".issuing-authority"),
      description: extract_detail_field(element, ".permit-description"),
      status: extract_detail_field(element, ".permit-status")
    }
  end

  # Utility functions

  defp extract_detail_field(document, selector) do
    document
    |> Floki.find(selector)
    |> Floki.text()
    |> String.trim()
    |> case do
      "" -> nil
      text -> text
    end
  end

  defp extract_current_owners(document) do
    document
    |> Floki.find(".current-owners li, .owners tr")
    |> Enum.map(&parse_owner_detail/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_owner_detail(element) do
    %{
      name: extract_detail_field(element, ".owner-name"),
      share: extract_detail_field(element, ".ownership-share"),
      address: extract_detail_field(element, ".owner-address")
    }
  end

  defp extract_ownership_shares(document) do
    document
    |> Floki.find(".ownership-shares tr")
    |> Enum.drop(1)
    |> Enum.map(fn row ->
      cells = Floki.find(row, "td")

      case cells do
        [owner_cell, share_cell | _] ->
          %{
            owner: extract_text(owner_cell),
            share: extract_text(share_cell)
          }

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_coordinates(document) do
    lat = extract_detail_field(document, ".latitude")
    lng = extract_detail_field(document, ".longitude")

    case {lat, lng} do
      {nil, nil} -> nil
      {lat, lng} -> %{latitude: lat, longitude: lng}
    end
  end

  defp extract_utilities(document) do
    document
    |> Floki.find(".utilities li")
    |> Enum.map(&extract_text/1)
  end

  defp extract_official_value(document) do
    extract_detail_field(document, ".official-value")
  end

  defp extract_market_value(document) do
    extract_detail_field(document, ".market-value")
  end

  defp extract_tax_value(document) do
    extract_detail_field(document, ".tax-value")
  end

  defp extract_valuation_date(document) do
    extract_detail_field(document, ".valuation-date")
  end

  defp extract_valuation_method(document) do
    extract_detail_field(document, ".valuation-method")
  end

  defp format_map_data(map_data) do
    %{
      features: get_in(map_data, ["features"]) || [],
      boundaries: get_in(map_data, ["boundaries"]) || [],
      parcels: get_in(map_data, ["parcels"]) || [],
      buildings: get_in(map_data, ["buildings"]) || []
    }
  end
end
