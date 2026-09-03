defmodule Prismatic.Registries.AresClient do
  @moduledoc """
  Client for accessing Czech ARES (Administrativní registr ekonomických subjektů) registry.

  ARES provides comprehensive business information including:
  - Business registration details
  - VAT numbers and tax information
  - Company addresses and contacts
  - Legal forms and business activities
  - Financial data and reporting
  """

  require Logger
  alias Prismatic.Registries.ReqOptions

  @public_api_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest"

  @doc """
  Search for business entity by name.

  Issues a `POST` with a JSON body against ARES v3's
  `/ekonomicke-subjekty/vyhledat` endpoint, matching against the
  `obchodniJmeno` (registered business name) field. This is the only
  free-text filter the real ARES REST API (v1.3.0) exposes on this
  endpoint — confirmed against the live OpenAPI schema at
  `https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/v3/api-docs`.

  ## Examples

      iex> AresClient.search_by_name("Padeliky Brno")
      {:ok, [%{ico: "12345678", name: "Padeliky Brno s.r.o.", ...}]}

      iex> AresClient.search_by_name("Nonexistent Company")
      {:ok, []}
  """
  @spec search_by_name(term()) :: term()
  def search_by_name(name) when is_binary(name) do
    Logger.info("Searching ARES for business name: #{name}")

    body = %{
      "obchodniJmeno" => name,
      "start" => 0,
      "pocet" => 100
    }

    case make_post_request("/ekonomicke-subjekty/vyhledat", body) do
      {:ok, %{"pocetCelkem" => 0}} ->
        {:ok, []}

      {:ok, %{"ekonomickeSubjekty" => subjects}} ->
        formatted_results = Enum.map(subjects, &format_business_entity/1)
        {:ok, formatted_results}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get detailed business information by IČO (identification number).

  ## Examples

      iex> AresClient.get_by_ico("12345678")
      {:ok, %{ico: "12345678", name: "Company s.r.o.", address: %{...}, ...}}
  """
  @spec get_by_ico(term()) :: {:ok, term()} | {:error, term()}
  def get_by_ico(ico) when is_binary(ico) do
    Logger.info("Fetching ARES details for IČO: #{ico}")

    case make_request("/ekonomicke-subjekty/#{ico}") do
      {:ok, data} ->
        {:ok, format_detailed_entity(data)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search for businesses registered under a person's name.

  IMPORTANT (capability caveat, verified against the live ARES v3 OpenAPI
  schema): ARES's public REST API has **no filter for an engaged/statutory
  person's name** on any economic-subject search endpoint (checked
  `/ekonomicke-subjekty/vyhledat`, `-vr`, `-res`, `-rzp`, `-ros`, all of
  which only accept `ico` and/or `obchodniJmeno`/pagination — there is an
  `AngazovanaOsobaFiltr` schema with `jmeno`/`prijmeni` fields defined, but
  it is not wired into any complex filter that public callers can use).
  This function therefore searches the same `obchodniJmeno` (registered
  business name) field as `search_by_name/1`. In practice this still finds
  real matches for self-employed sole traders (OSVČ), who are registered
  in ARES under their own name as the `obchodniJmeno` — e.g. searching
  "Jan Novák" returns any sole trader literally named "Jan Novák". It will
  **not** find companies where the person is merely a director/statutory
  representative/shareholder but the company trades under a different
  name — ARES's public API has no way to search for that linkage.
  """
  @spec search_by_person(term()) :: term()
  def search_by_person(name) when is_binary(name) do
    Logger.info("Searching ARES for person (business-name match only): #{name}")

    body = %{
      "obchodniJmeno" => name,
      "start" => 0,
      "pocet" => 50
    }

    case make_post_request("/ekonomicke-subjekty/vyhledat", body) do
      {:ok, %{"pocetCelkem" => 0}} ->
        {:ok, []}

      {:ok, %{"ekonomickeSubjekty" => subjects}} ->
        formatted_results = Enum.map(subjects, &format_business_entity/1)
        {:ok, formatted_results}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get VAT information by DIČ (tax identification number).
  """
  @spec get_vat_info(term()) :: {:ok, term()} | {:error, term()}
  def get_vat_info(dic) when is_binary(dic) do
    Logger.info("Fetching VAT info for DIČ: #{dic}")

    case make_request("/ekonomicke-subjekty/vyhledat", %{"dic" => dic}) do
      {:ok, %{"ekonomickeSubjekty" => [entity | _]}} ->
        {:ok, format_vat_info(entity)}

      {:ok, %{"pocetCelkem" => 0}} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private functions

  defp make_request(endpoint, params \\ %{}) do
    url = @public_api_url <> endpoint

    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "application/json"},
        {"User-Agent", "PrismaticWeb/1.0 OSINT Research Tool"}
      ],
      receive_timeout: 30_000,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 3
    ]

    case Req.get(ReqOptions.merge(options)) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        Logger.error("ARES API error: status=#{status}, body=#{inspect(body)}")
        {:error, {:api_error, status, body}}

      {:error, %{reason: reason}} ->
        Logger.error("ARES request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.error("ARES unexpected error: #{inspect(reason)}")
        {:error, {:unexpected_error, reason}}
    end
  end

  # ARES v3's `/ekonomicke-subjekty*/vyhledat` search endpoints only accept
  # POST with a JSON request body (schema: EkonomickeSubjektyKomplexFiltr) —
  # a GET with query-string params is rejected with a 400 CHYBA_VSTUPU
  # validation error. Confirmed against the live OpenAPI schema at
  # https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/v3/api-docs and via a
  # live round-trip against https://ares.gov.cz/ekonomicke-subjekty-v-be/rest.
  defp make_post_request(endpoint, body) do
    url = @public_api_url <> endpoint

    options = [
      url: url,
      json: body,
      headers: [
        {"Accept", "application/json"},
        {"User-Agent", "PrismaticWeb/1.0 OSINT Research Tool"}
      ],
      receive_timeout: 30_000,
      retry: :transient,
      retry_log_level: :debug,
      max_retries: 3
    ]

    case Req.post(ReqOptions.merge(options)) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        Logger.error("ARES API error: status=#{status}, body=#{inspect(body)}")
        {:error, {:api_error, status, body}}

      {:error, %{reason: reason}} ->
        Logger.error("ARES request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.error("ARES unexpected error: #{inspect(reason)}")
        {:error, {:unexpected_error, reason}}
    end
  end

  defp format_business_entity(entity) do
    %{
      ico: get_in(entity, ["ico"]),
      name: get_in(entity, ["obchodniJmeno"]) || get_in(entity, ["nazev"]),
      legal_form: format_legal_form(entity),
      address: format_address(entity),
      status: get_in(entity, ["stavSubjektu"]),
      registration_date: get_in(entity, ["datumVzniku"]),
      termination_date: get_in(entity, ["datumZanikuCinnosti"]),
      business_activities: format_business_activities(entity),
      dic: get_in(entity, ["dic"]),
      vat_payer: get_in(entity, ["platceDph"]) == true
    }
  end

  defp format_detailed_entity(entity) do
    basic_info = format_business_entity(entity)

    Map.merge(basic_info, %{
      statutory_representatives: format_representatives(entity),
      authorized_persons: format_authorized_persons(entity),
      share_capital: format_share_capital(entity),
      court_registration: format_court_info(entity),
      business_premises: format_business_premises(entity),
      insolvency_info: format_insolvency_info(entity)
    })
  end

  defp format_legal_form(entity) do
    case get_in(entity, ["pravniForma"]) do
      %{"kod" => code, "nazev" => name} -> %{code: code, name: name}
      _ -> nil
    end
  end

  defp format_address(entity) do
    address_data = get_in(entity, ["sidlo"]) || get_in(entity, ["adresaSidla"])

    case address_data do
      %{} = addr ->
        %{
          street: get_in(addr, ["nazevUlice"]),
          house_number: get_in(addr, ["cisloDomovni"]),
          orientation_number: get_in(addr, ["cisloOrientacni"]),
          city: get_in(addr, ["nazevObce"]),
          postal_code: get_in(addr, ["psc"]),
          district: get_in(addr, ["nazevOkresu"]),
          region: get_in(addr, ["nazevKraje"]),
          country: get_in(addr, ["kodStatu"]),
          full_address: build_full_address(addr)
        }

      _ ->
        nil
    end
  end

  defp build_full_address(addr) do
    parts = [
      get_in(addr, ["nazevUlice"]),
      "#{get_in(addr, ["cisloDomovni"])}#{format_orientation_number(get_in(addr, ["cisloOrientacni"]))}",
      get_in(addr, ["nazevObce"]),
      get_in(addr, ["psc"])
    ]

    parts
    |> Enum.reject(&(is_nil(&1) or &1 == ""))
    |> Enum.join(", ")
  end

  defp format_orientation_number(nil), do: ""
  defp format_orientation_number(num), do: "/#{num}"

  defp format_business_activities(entity) do
    activities = get_in(entity, ["ekonomickeAktivity"]) || []

    Enum.map(activities, fn activity ->
      %{
        code: get_in(activity, ["kodAktivity"]),
        name: get_in(activity, ["nazevAktivity"]),
        main: get_in(activity, ["hlavni"]) == true
      }
    end)
  end

  defp format_representatives(entity) do
    reps = get_in(entity, ["statutarniOrgany"]) || []

    Enum.map(reps, fn rep ->
      %{
        name: get_in(rep, ["nazev"]),
        function: get_in(rep, ["funkce"]),
        from_date: get_in(rep, ["datumOd"]),
        to_date: get_in(rep, ["datumDo"]),
        address: format_address(rep)
      }
    end)
  end

  defp format_authorized_persons(entity) do
    persons = get_in(entity, ["opravneneOsoby"]) || []

    Enum.map(persons, fn person ->
      %{
        name: get_in(person, ["nazev"]),
        scope: get_in(person, ["rozsahOpravneni"]),
        from_date: get_in(person, ["datumOd"]),
        to_date: get_in(person, ["datumDo"])
      }
    end)
  end

  defp format_share_capital(entity) do
    capital = get_in(entity, ["zakladniKapital"])

    case capital do
      %{"hodnota" => value, "mena" => currency} ->
        %{amount: value, currency: currency}

      _ ->
        nil
    end
  end

  defp format_court_info(entity) do
    court = get_in(entity, ["registraceRES"])

    case court do
      %{} ->
        %{
          court_name: get_in(court, ["nazevSoudu"]),
          file_mark: get_in(court, ["spisovaZnacka"]),
          registration_date: get_in(court, ["datumZapisu"])
        }

      _ ->
        nil
    end
  end

  defp format_business_premises(entity) do
    premises = get_in(entity, ["provozovny"]) || []

    Enum.map(premises, fn premise ->
      %{
        type: get_in(premise, ["typProvozovny"]),
        address: format_address(premise),
        from_date: get_in(premise, ["datumOd"]),
        to_date: get_in(premise, ["datumDo"])
      }
    end)
  end

  defp format_insolvency_info(entity) do
    case get_in(entity, ["insolvencniRizeni"]) do
      %{} = info ->
        %{
          has_insolvency: true,
          proceedings: get_in(info, ["aktivniRizeni"]) || []
        }

      _ ->
        %{has_insolvency: false, proceedings: []}
    end
  end

  defp format_vat_info(entity) do
    %{
      ico: get_in(entity, ["ico"]),
      dic: get_in(entity, ["dic"]),
      vat_payer: get_in(entity, ["platceDph"]) == true,
      vat_registration_date: get_in(entity, ["datumRegistraceDph"]),
      vat_cancellation_date: get_in(entity, ["datumZruseniDph"]),
      unreliable_payer: get_in(entity, ["nespolehlivyPlatce"]) == true
    }
  end
end
