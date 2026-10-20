defmodule PrismaticOsintCzechLegal do
  @moduledoc """
  Czech legal and business data source integrations.

  Provides OSINT capabilities for Czech data sources including:
  - ARES (Czech Business Register)
  - Justice.cz (Court Register)
  - Insolvency Register

  ## Features

  - Real-time ICO (company ID) lookups
  - Business entity verification
  - Company profile enrichment
  - Structured data extraction

  ## Examples

  `lookup_ico/1` asks ARES over the network, so its examples are not doctests:

      PrismaticOsintCzechLegal.lookup_ico("27074358")
      #=> {:ok, %{ico: "27074358", name: "Google Czech Republic s.r.o.", ...}}
  """

  alias PrismaticOsintCzechLegal.AresClient

  @doc """
  Look up a Czech company by ICO (company ID).

  Makes a real API call to ARES and returns structured company data.

  ## Parameters

  - `ico` - Czech company identification number (IČO/IČ)

  ## Returns

  - `{:ok, company_data}` - Successfully retrieved company information
  - `{:error, :not_found}` - ICO not found in ARES
  - `{:error, reason}` - Other errors (network, API)

  ## Examples

  These ask ARES over the network, so they are not doctests:

      PrismaticOsintCzechLegal.lookup_ico("27074358")
      #=> {:ok, %{ico: "27074358", name: "Google Czech Republic s.r.o.", ...}}

      PrismaticOsintCzechLegal.lookup_ico("00000000")
      #=> {:error, :not_found}
  """
  @spec lookup_ico(String.t()) :: {:ok, map()} | {:error, atom() | String.t()}
  def lookup_ico(ico) when is_binary(ico) do
    AresClient.lookup_ico(ico)
  end

  @doc """
  Get all available Czech data source URLs for an ICO.

  Returns URLs for ARES, Justice.cz, Podnikatel.cz, and other sources.

  ## Examples

      iex> PrismaticOsintCzechLegal.source_urls("27074358").ares
      "https://ares.gov.cz/ekonomicky-subjekt/27074358"
  """
  @spec source_urls(String.t()) :: %{atom() => String.t()}
  def source_urls(ico) when is_binary(ico) do
    %{
      ares: "https://ares.gov.cz/ekonomicky-subjekt/#{ico}",
      justice: "https://or.justice.cz/ias/ui/rejstrik-firma?ico=#{ico}",
      podnikatel: "https://www.podnikatel.cz/profil/#{ico}",
      firmy: "https://www.firmy.cz/detail/#{ico}"
    }
  end
end
