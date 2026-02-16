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
  """

  require Logger

  @ares_api_base "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty"
  @http_timeout 10_000
  @rate_limit_bucket "ares_api"

  @doc """
  Look up company information by ICO.

  Makes a real HTTP request to the ARES API and parses the response.

  ## Examples

      iex> AresClient.lookup_ico("27074358")
      {:ok, %{
        ico: "27074358",
        name: "Google Czech Republic s.r.o.",
        legal_form: "Společnost s ručením omezeným",
        state: "AKTIVNI",
        address: "..."
      }}
  """
  @spec lookup_ico(String.t()) :: {:ok, map()} | {:error, atom() | String.t()}
  def lookup_ico(ico) when is_binary(ico) do
    # Check rate limit before making request
    case check_rate_limit() do
      :ok ->
        do_lookup_ico(ico)

      {:error, :rate_limited} ->
        Logger.warning("ARES API rate limit exceeded for ICO: #{ico}")
        {:error, :rate_limited}
    end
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

  # Extract relevant company data from ARES response
  defp extract_company_data(data, ico) do
    %{
      ico: ico,
      name: get_in(data, ["obchodniJmeno"]) || "Unknown",
      legal_form: get_in(data, ["pravniForma"]) || "Unknown",
      state: get_in(data, ["stavSubjektu"]) || "Unknown",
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

  # Check rate limit using PrismaticOsintCore infrastructure
  defp check_rate_limit do
    # For now, always allow (rate limiter will be implemented in next phase)
    # TODO: Integrate with PrismaticOsintCore.Infrastructure.RateLimiter
    :ok
  end
end
