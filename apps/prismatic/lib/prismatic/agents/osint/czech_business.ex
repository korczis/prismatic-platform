defmodule Prismatic.Agents.Osint.CzechBusiness do
  @moduledoc """
  Real Czech business intelligence OSINT agent.

  Integrates with Czech ARES (Administrative Register of Economic Subjects) API
  to gather business information from official Czech government sources.

  ## API Sources

  1. **ARES API** - Official Ministry of Finance registry
     - Public API, no authentication required
     - Contains: company name, address, legal form, dates

  2. **Justice.cz** - Commercial register (future integration)

  ## Examples

      # Check if API is available
      CzechBusiness.configured?()
      # => true (public API)

      # Execute business intelligence gathering
      {:ok, result} = CzechBusiness.execute("05207321", %{})
  """

  require Logger

  alias PrismaticOsintCore.ProvenanceArtifacts

  @ares_base_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest"
  @http_timeout 15_000
  @ares_source_id "czech-business-ares"

  @type ico :: String.t()
  @type params :: map()
  @type result :: {:ok, map()} | {:error, term()}

  @doc """
  Check if the Czech business intelligence service is available.

  ARES is a public API, so it's always configured.
  """
  @spec configured?() :: boolean()
  def configured?, do: true

  @doc """
  Execute Czech business intelligence gathering for the given IČO.

  Performs the following lookups:
  1. ARES economic subject lookup
  2. Extract company details
  3. Format and return structured data

  ## Parameters

    - `ico` - Czech business identification number (IČO)
    - `params` - Additional parameters (unused currently)

  ## Returns

    - `{:ok, result}` - Map with business intelligence data
    - `{:error, reason}` - Error tuple on failure
  """
  @spec execute(ico(), params()) :: result()
  def execute(ico, _params) when is_binary(ico) do
    Logger.info("Executing Czech business intelligence for IČO: #{ico}")

    # Normalize IČO (remove spaces, pad to 8 digits)
    normalized_ico = normalize_ico(ico)

    unless valid_ico?(normalized_ico) do
      return_invalid_ico(ico)
    else
      # Fetch data from ARES
      case fetch_ares_data(normalized_ico) do
        {:ok, ares_data} ->
          artifact_hash = persist_ares_artifact(normalized_ico, ares_data)
          build_response(normalized_ico, ares_data, artifact_hash)

        {:error, :not_found} ->
          build_not_found_response(normalized_ico)

        {:error, reason} ->
          Logger.error("ARES lookup failed: #{inspect(reason)}")
          build_error_response(normalized_ico, reason)
      end
    end
  rescue
    error ->
      Logger.error("Czech business intelligence failed: #{inspect(error)}")
      {:error, {:czech_business_failed, error}}
  end

  def execute(_ico, _params) do
    {:error, :invalid_ico}
  end

  # Private functions

  @spec normalize_ico(String.t()) :: String.t()
  defp normalize_ico(ico) do
    ico
    |> String.replace(~r/\s+/, "")
    |> String.pad_leading(8, "0")
  end

  @spec valid_ico?(String.t()) :: boolean()
  defp valid_ico?(ico) do
    # IČO is 8 digits
    String.match?(ico, ~r/^\d{8}$/)
  end

  @spec return_invalid_ico(String.t()) :: result()
  defp return_invalid_ico(ico) do
    {:ok,
     %{
       agent_id: "czech_business_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: 0.1,
       data: %{
         ico: ico,
         valid_format: false,
         error: "Invalid IČO format"
       },
       source: "czech_business_intelligence",
       metadata: %{
         real_data: true,
         error: "invalid_ico_format",
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec fetch_ares_data(String.t()) :: {:ok, map()} | {:error, term()}
  defp fetch_ares_data(ico) do
    url = "#{@ares_base_url}/ekonomicke-subjekty/#{ico}"

    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticPlatform-OSINT/1.0"}
    ]

    case http_get(url, headers) do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, data} ->
            Logger.info("ARES data retrieved for IČO #{ico}")
            {:ok, data}

          {:error, _} ->
            Logger.warning("Failed to parse ARES response")
            {:error, :parse_error}
        end

      {:ok, %{status: 404}} ->
        Logger.info("IČO #{ico} not found in ARES")
        {:error, :not_found}

      {:ok, %{status: status}} ->
        Logger.warning("ARES returned status: #{status}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("ARES request failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ADR-028: persist the raw ARES response as a content-addressed provenance
  # artifact so downstream report claims can carry a real custody link
  # (claim -> ir_result -> artifact_hash -> artifact row). Best-effort: a
  # persistence failure logs and returns nil rather than failing the whole
  # investigation, since the ARES data itself was already retrieved.
  #
  # Not `defp`: this function has no network dependency of its own (it only
  # persists an already-fetched `ares_data` map), so it's the seam
  # `czech_business_test.exs` calls directly with synthetic ARES-shaped data
  # to give the artifact-persistence success path deterministic CI coverage
  # without requiring a live ares.gov.cz round-trip (per AI review gate
  # finding, P1/tests). `@doc false` since it's still an internal
  # implementation detail, not part of this module's public agent API.
  @doc false
  @spec persist_ares_artifact(String.t(), map()) :: String.t() | nil
  def persist_ares_artifact(ico, ares_data) do
    fingerprint = ProvenanceArtifacts.compute_request_fingerprint(@ares_source_id, ico, %{})

    case ProvenanceArtifacts.create_from_raw(%{
           raw_data: ares_data,
           source_id: @ares_source_id,
           request_fingerprint: fingerprint,
           source_url: "#{@ares_base_url}/ekonomicke-subjekty/#{ico}",
           entity_ref: ico
         }) do
      {:ok, artifact} ->
        artifact.content_hash

      {:error, reason} ->
        Logger.warning(
          "Failed to persist ARES provenance artifact for IČO #{ico}: #{inspect(reason)}"
        )

        nil
    end
  end

  @spec build_response(String.t(), map(), String.t() | nil) :: result()
  defp build_response(ico, ares_data, artifact_hash) do
    # Extract key fields from ARES response
    # Note: ARES API returns pravniForma as a string code (e.g., "112"), not a nested object
    company_name = Map.get(ares_data, "obchodniJmeno") || Map.get(ares_data, "nazev")

    # pravniForma is a string code in the actual API response
    legal_form_raw = Map.get(ares_data, "pravniForma")

    {legal_form_code, legal_form} =
      case legal_form_raw do
        %{"kod" => code, "nazev" => name} -> {code, name}
        code when is_binary(code) -> {code, legal_form_name(code)}
        _ -> {nil, nil}
      end

    # Address extraction
    address = extract_address(ares_data)

    # Dates
    creation_date = Map.get(ares_data, "datumVzniku")
    termination_date = Map.get(ares_data, "datumZaniku")

    # Additional identifiers
    dic = Map.get(ares_data, "dic")

    # Status
    is_active = is_nil(termination_date)

    # Calculate confidence based on data completeness
    confidence = calculate_confidence(company_name, address, legal_form)

    {:ok,
     %{
       agent_id: "czech_business_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: confidence,
       artifact_hash: artifact_hash,
       data: %{
         ico: ico,
         company_name: company_name,
         legal_form: legal_form,
         legal_form_code: legal_form_code,
         address: address,
         dic: dic,
         creation_date: creation_date,
         termination_date: termination_date,
         is_active: is_active,
         source_registry: "ARES",
         raw_data: ares_data
       },
       source: "ares.gov.cz",
       metadata: %{
         real_data: true,
         api_source: "ares",
         artifact_hash: artifact_hash,
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec extract_address(map()) :: map()
  defp extract_address(ares_data) do
    sidlo = get_in(ares_data, ["sidlo"]) || %{}

    %{
      street: get_in(sidlo, ["nazevUlice"]),
      house_number: get_in(sidlo, ["cisloDomovni"]),
      orientation_number: get_in(sidlo, ["cisloOrientacni"]),
      city: get_in(sidlo, ["nazevObce"]),
      district: get_in(sidlo, ["nazevMestskeCasti"]),
      postal_code: get_in(sidlo, ["psc"]),
      country: "Czech Republic",
      full_address: build_full_address(sidlo)
    }
  end

  @spec build_full_address(map()) :: String.t() | nil
  defp build_full_address(sidlo) do
    street = get_in(sidlo, ["nazevUlice"])
    house = get_in(sidlo, ["cisloDomovni"])
    orientation = get_in(sidlo, ["cisloOrientacni"])
    city = get_in(sidlo, ["nazevObce"])
    postal = get_in(sidlo, ["psc"])

    parts = []

    parts =
      if street do
        number =
          case {house, orientation} do
            {h, o} when not is_nil(h) and not is_nil(o) -> "#{h}/#{o}"
            {h, nil} when not is_nil(h) -> "#{h}"
            _ -> nil
          end

        if number, do: ["#{street} #{number}" | parts], else: [street | parts]
      else
        parts
      end

    parts = if city, do: [city | parts], else: parts
    parts = if postal, do: ["#{postal}" | parts], else: parts

    case parts do
      [] -> nil
      _ -> parts |> Enum.reverse() |> Enum.join(", ")
    end
  end

  @spec build_not_found_response(String.t()) :: result()
  defp build_not_found_response(ico) do
    {:ok,
     %{
       agent_id: "czech_business_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: 0.9,
       data: %{
         ico: ico,
         found: false,
         status: "not_registered",
         message: "IČO not found in ARES registry"
       },
       source: "ares.gov.cz",
       metadata: %{
         real_data: true,
         api_source: "ares",
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec build_error_response(String.t(), term()) :: result()
  defp build_error_response(ico, reason) do
    {:ok,
     %{
       agent_id: "czech_business_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: 0.0,
       data: %{
         ico: ico,
         error: inspect(reason),
         status: "api_error"
       },
       source: "czech_business_intelligence",
       metadata: %{
         real_data: false,
         error: true,
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec calculate_confidence(String.t() | nil, map(), String.t() | nil) :: float()
  defp calculate_confidence(company_name, address, legal_form) do
    scores = [
      if(company_name, do: 0.4, else: 0),
      if(Map.get(address, :city), do: 0.2, else: 0),
      if(Map.get(address, :street), do: 0.2, else: 0),
      if(legal_form, do: 0.2, else: 0)
    ]

    Enum.sum(scores) |> Float.round(2)
  end

  # Czech legal form codes - common types
  @spec legal_form_name(String.t()) :: String.t()
  defp legal_form_name("101"), do: "Fyzická osoba podnikající"
  defp legal_form_name("102"), do: "Fyzická osoba nepodnikající"
  defp legal_form_name("111"), do: "Veřejná obchodní společnost"
  defp legal_form_name("112"), do: "Společnost s ručením omezeným"
  defp legal_form_name("113"), do: "Společnost komanditní"
  defp legal_form_name("116"), do: "Zájmové sdružení"
  defp legal_form_name("117"), do: "Nadace"
  defp legal_form_name("118"), do: "Nadační fond"
  defp legal_form_name("121"), do: "Akciová společnost"
  defp legal_form_name("141"), do: "Obecně prospěšná společnost"
  defp legal_form_name("205"), do: "Družstvo"
  defp legal_form_name("301"), do: "Státní podnik"
  defp legal_form_name("325"), do: "Organizační složka státu"
  defp legal_form_name("331"), do: "Příspěvková organizace"
  defp legal_form_name("421"), do: "Zahraniční osoba"
  defp legal_form_name("706"), do: "Spolek"
  defp legal_form_name("736"), do: "Pobočný spolek"
  defp legal_form_name("801"), do: "Obec"
  defp legal_form_name("804"), do: "Kraj"
  defp legal_form_name(code), do: "Legal form code: #{code}"

  @spec http_get(String.t(), list()) :: {:ok, map()} | {:error, term()}
  defp http_get(url, headers) do
    # Try Finch if available and running, otherwise fall back to httpc
    finch_available = Code.ensure_loaded?(Finch) and Process.whereis(Prismatic.Finch) != nil

    if finch_available do
      request = Finch.build(:get, url, headers)

      case Finch.request(request, Prismatic.Finch, receive_timeout: @http_timeout) do
        {:ok, %Finch.Response{status: status, body: body}} ->
          {:ok, %{status: status, body: body}}

        {:error, reason} ->
          # Finch failed, try httpc fallback
          Logger.warning("Finch request failed: #{inspect(reason)}, trying httpc")
          http_get_with_httpc(url, headers)
      end
    else
      # Fallback to httpc
      http_get_with_httpc(url, headers)
    end
  rescue
    error ->
      # On any error, try httpc as last resort
      Logger.warning("HTTP error: #{inspect(error)}, trying httpc fallback")
      http_get_with_httpc(url, headers)
  end

  @spec http_get_with_httpc(String.t(), list()) :: {:ok, map()} | {:error, term()}
  defp http_get_with_httpc(url, headers) do
    # Ensure inets is started
    :inets.start()
    :ssl.start()

    url_charlist = String.to_charlist(url)

    headers_charlist =
      Enum.map(headers, fn {k, v} -> {String.to_charlist(k), String.to_charlist(v)} end)

    http_options = [
      timeout: @http_timeout,
      ssl: [verify: :verify_none]
    ]

    case :httpc.request(:get, {url_charlist, headers_charlist}, http_options, []) do
      {:ok, {{_, status, _}, _resp_headers, body}} ->
        {:ok, %{status: status, body: to_string(body)}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      {:error, error}
  end
end
