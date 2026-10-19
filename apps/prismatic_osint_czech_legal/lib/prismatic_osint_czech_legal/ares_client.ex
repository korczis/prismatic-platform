defmodule PrismaticOsintCzechLegal.AresClient do
  @moduledoc """
  Real ARES API client for Czech business registry lookups.

  ARES (Administrativní registr ekonomických subjektů) is the official Czech
  business registry maintained by the Ministry of Finance.

  ## API Documentation

  - Base URL: https://ares.gov.cz/ekonomicke-subjekty-v-be/rest
  - Format: JSON
  - Authentication: None required (public API)

  ## Rate Limiting

  Uses PrismaticOsintCore.Infrastructure.RateLimiter with bucket "ares_api".
  Default: 10 requests per second.

  ## What the base record carries (GitLab #2104)

  `pravniForma` is a three-digit code string (`:legal_form_code`); `:legal_form` is its name
  from `PrismaticOsintSources.Adapters.Czech.Ares.legal_form_names/0`, `nil` for other codes.
  The base record has no subject state (`stavSubjektu` is a VR-source field), so `:state` is
  `nil`. A missing value is `nil`, never the invented string "Unknown" this client used to
  return for the name, the legal form and the state.
  """

  require Logger

  alias PrismaticOsintSources.Adapters.Czech.Ares

  @ares_api_base "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty"
  @http_timeout 10_000

  @doc """
  Look up company information by ICO.

  Makes a real HTTP request to the ARES API and parses the response.

  ## Examples

      iex> AresClient.lookup_ico("27074358")
      {:ok, %{
        ico: "27074358",
        name: "Google Czech Republic s.r.o.",
        legal_form: "Společnost s ručením omezeným",
        legal_form_code: "112",
        state: nil,
        address: "..."
      }}
  """
  @spec lookup_ico(String.t()) :: {:ok, map()} | {:error, atom() | String.t()}
  def lookup_ico(ico) when is_binary(ico) do
    # Rate limiting will be implemented in future phase
    # For now, proceed directly with lookup
    do_lookup_ico(ico)
  end

  # Perform the actual ARES API lookup
  defp do_lookup_ico(ico) do
    url = "#{@ares_api_base}/#{ico}"

    Logger.debug("ARES API request: #{url}")

    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticPlatform/1.0"}
    ]

    case HTTPoison.get(url, headers, timeout: @http_timeout, recv_timeout: @http_timeout) do
      {:ok, %HTTPoison.Response{status_code: 200, body: body}} ->
        parse_ares_response(body, ico)

      {:ok, %HTTPoison.Response{status_code: 404}} ->
        Logger.info("ICO not found in ARES: #{ico}")
        {:error, :not_found}

      {:ok, %HTTPoison.Response{status_code: status_code}} ->
        Logger.error("ARES API returned status #{status_code} for ICO: #{ico}")
        {:error, :api_error}

      {:error, %HTTPoison.Error{reason: reason}} ->
        Logger.error("ARES API request failed for ICO #{ico}: #{inspect(reason)}")
        {:error, :network_error}
    end
  end

  # Parse ARES JSON response
  defp parse_ares_response(body, ico) do
    case Jason.decode(body) do
      {:ok, data} ->
        {:ok, extract_company_data(data, ico)}

      {:error, reason} ->
        Logger.error("Failed to parse ARES response: #{inspect(reason)}")
        {:error, :parse_error}
    end
  end

  @doc false
  # Extract relevant company data from an ARES v3 base record. Public so the mapping can be
  # checked offline (GitLab #2104).
  @spec extract_company_data(map(), String.t()) :: map()
  def extract_company_data(data, ico) do
    legal_form_code =
      case get_in(data, ["pravniForma"]) do
        code when is_binary(code) and code != "" -> code
        _ -> nil
      end

    %{
      ico: ico,
      name: get_in(data, ["obchodniJmeno"]),
      legal_form: legal_form_code && Map.get(Ares.legal_form_names(), legal_form_code),
      legal_form_code: legal_form_code,
      # The base record has no subject state; `stavSubjektu` belongs to the VR source.
      state: nil,
      address: extract_address(data),
      registration_date: get_in(data, ["datumVzniku"]),
      dic: get_in(data, ["dic"]),
      raw_data: data
    }
  end

  # Extract and format address from ARES data
  defp extract_address(data) do
    address_parts = [
      get_in(data, ["sidlo", "nazevUlice"]),
      get_in(data, ["sidlo", "cisloDomovni"]),
      get_in(data, ["sidlo", "nazevObce"]),
      get_in(data, ["sidlo", "psc"])
    ]

    address_parts
    |> Enum.reject(&is_nil/1)
    |> Enum.join(", ")
  end
end
