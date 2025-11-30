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

  @ares_base_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest"
  @http_timeout 15_000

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
          build_response(normalized_ico, ares_data)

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

  @spec build_response(String.t(), map()) :: result()
  defp build_response(ico, ares_data) do
    # Extract key fields from ARES response
    company_name = get_in(ares_data, ["obchodniJmeno"]) || get_in(ares_data, ["nazev"])
    legal_form = get_in(ares_data, ["pravniForma", "nazev"])
    legal_form_code = get_in(ares_data, ["pravniForma", "kod"])

    # Address extraction
    address = extract_address(ares_data)

    # Dates
    creation_date = get_in(ares_data, ["datumVzniku"])
    termination_date = get_in(ares_data, ["datumZaniku"])

    # Additional identifiers
    dic = get_in(ares_data, ["dic"])

    # Status
    is_active = is_nil(termination_date)

    # Calculate confidence based on data completeness
    confidence = calculate_confidence(company_name, address, legal_form)

    {:ok,
     %{
       agent_id: "czech_business_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: confidence,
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
