defmodule PrismaticDd.Sources.CzechSources do
  @moduledoc """
  Czech data source URL builders and metadata.
  
  Provides utilities for generating URLs to official Czech business registries
  and data sources including ARES, Justice.cz, and Podnikatel.cz.
  
  ## Examples
  
      iex> PrismaticDd.Sources.CzechSources.ares_url("27074358")
      "https://ares.gov.cz/ekonomicky-subjekt/27074358"
      
      iex> PrismaticDd.Sources.CzechSources.all_sources("27074358")
      %{
        ares: "https://ares.gov.cz/ekonomicky-subjekt/27074358",
        justice: "https://or.justice.cz/ias/ui/rejstrik-firma?ico=27074358",
        podnikatel: "https://www.podnikatel.cz/profil/27074358",
        firmy: "https://www.firmy.cz/detail/27074358"
      }
  """

  @doc """
  Generate ARES (Czech Business Register) URL for a given ICO.
  
  ARES is the official Czech business registry maintained by the Ministry of Finance.
  """
  @spec ares_url(String.t()) :: String.t()
  def ares_url(ico) when is_binary(ico) do
    "https://ares.gov.cz/ekonomicky-subjekt/#{ico}"
  end

  @doc """
  Generate Justice.cz (Czech Court Register) URL for a given ICO.
  
  This links to the official court register with company filings, ownership,
  and insolvency information.
  """
  @spec justice_url(String.t()) :: String.t()
  def justice_url(ico) when is_binary(ico) do
    "https://or.justice.cz/ias/ui/rejstrik-firma?ico=#{ico}"
  end

  @doc """
  Generate Podnikatel.cz business profile URL for a given ICO.
  
  Podnikatel.cz aggregates business data, news, and financial information.
  """
  @spec podnikatel_url(String.t()) :: String.t()
  def podnikatel_url(ico) when is_binary(ico) do
    "https://www.podnikatel.cz/profil/#{ico}"
  end

  @doc """
  Generate Firmy.cz company directory URL for a given ICO.
  """
  @spec firmy_url(String.t()) :: String.t()
  def firmy_url(ico) when is_binary(ico) do
    "https://www.firmy.cz/detail/#{ico}"
  end

  @doc """
  Get all available Czech data source URLs for an entity with ICO.
  
  Returns a map with keys for each data source and their respective URLs.
  """
  @spec all_sources(String.t()) :: %{
          ares: String.t(),
          justice: String.t(),
          podnikatel: String.t(),
          firmy: String.t()
        }
  def all_sources(ico) when is_binary(ico) do
    %{
      ares: ares_url(ico),
      justice: justice_url(ico),
      podnikatel: podnikatel_url(ico),
      firmy: firmy_url(ico)
    }
  end

  @doc """
  Get metadata about a Czech data source.
  
  Returns name, description, and source type information.
  """
  @spec source_metadata(atom()) :: %{
          name: String.t(),
          description: String.t(),
          type: :official | :commercial
        }
  def source_metadata(:ares) do
    %{
      name: "ARES",
      description: "Official Czech Business Register",
      type: :official
    }
  end

  def source_metadata(:justice) do
    %{
      name: "Justice.cz",
      description: "Czech Court Register",
      type: :official
    }
  end

  def source_metadata(:podnikatel) do
    %{
      name: "Podnikatel.cz",
      description: "Business Information Aggregator",
      type: :commercial
    }
  end

  def source_metadata(:firmy) do
    %{
      name: "Firmy.cz",
      description: "Czech Company Directory",
      type: :commercial
    }
  end
end
