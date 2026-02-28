defmodule Prismatic.CzechCrawler.Sources do
  @moduledoc """
  Configuration and management for Czech public data sources.

  Provides centralized configuration for:
  - Justice system (rozhodnuti.justice.cz)
  - Business registry (ARES)
  - Tax administration (MFCR)
  - Real estate registry (ČÚZK)

  Each source includes rate limits, API endpoints, and metadata.
  """

  @sources %{
    "justice" => %{
      name: "Czech Justice System",
      base_url: "https://rozhodnuti.justice.cz/api/opendata",
      type: :api,
      # No specified limits
      rate_limit: nil,
      endpoints: %{
        years: "/",
        months: "/{year}",
        days: "/{year}/{month}",
        decisions: "/{year}/{month}/{day}"
      },
      # Court decisions, legal precedents
      value: 5,
      description: "Anonymized court decisions from Czech courts",
      data_types: [:court_decisions, :legal_precedents],
      jurisdiction: "czech_republic",
      language: "cs",
      update_frequency: :daily,
      robots_txt_url: "https://rozhodnuti.justice.cz/robots.txt"
    },
    "ares" => %{
      name: "ARES Business Registry",
      base_url: "https://ares.gov.cz",
      type: :api,
      # per minute
      rate_limit: 500,
      endpoints: %{
        swagger: "/swagger-ui/",
        economic_subjects: "/ekonomicke-subjekty-v-be/rest/v3",
        api_docs: "/ekonomicke-subjekty-v-be/rest/v3/api-docs"
      },
      # Corporate intelligence
      value: 5,
      description: "Czech business registry with company details",
      data_types: [:companies, :business_entities, :corporate_data],
      jurisdiction: "czech_republic",
      language: "cs",
      update_frequency: :daily,
      robots_txt_url: "https://ares.gov.cz/robots.txt"
    },
    "tax_admin" => %{
      name: "Czech Tax Administration",
      base_url: "https://data.mf.gov.cz/api",
      type: :api,
      # No specified limits
      rate_limit: nil,
      endpoints: %{
        monitor: "/monitor-opendata.html",
        cedr: "/cedr-fulltext.html",
        ares_services: "/ares.html",
        api_v1: "/api-v1.html"
      },
      # Financial intelligence
      value: 4,
      description: "Public finances, subsidies, contracts, tax records",
      data_types: [:subsidies, :public_contracts, :financial_data],
      jurisdiction: "czech_republic",
      language: "cs",
      update_frequency: :weekly,
      robots_txt_url: "https://data.mf.gov.cz/robots.txt"
    },
    "cuzk" => %{
      name: "Czech Cadastral Office",
      base_url: "https://vdp.cuzk.cz/vdp/ruian",
      type: :api,
      # No specified limits
      rate_limit: nil,
      endpoints: %{
        ruian: "/",
        cadastral: "/",
        inspire: "/inspire"
      },
      # Property intelligence
      value: 4,
      description: "Real estate registry, territorial data, property ownership",
      data_types: [:real_estate, :property_ownership, :territorial_data],
      jurisdiction: "czech_republic",
      language: "cs",
      update_frequency: :weekly,
      robots_txt_url: "https://vdp.cuzk.cz/robots.txt"
    },
    "open_data" => %{
      name: "National Open Data Portal",
      base_url: "https://data.gov.cz",
      type: :portal,
      rate_limit: nil,
      endpoints: %{
        datasets: "/datasets",
        catalog: "/api/v1",
        sparql: "/sparql"
      },
      # Metadata hub
      value: 3,
      description: "Central catalog for Czech government open data",
      data_types: [:metadata, :government_data, :public_records],
      jurisdiction: "czech_republic",
      language: "cs",
      update_frequency: :daily,
      robots_txt_url: "https://data.gov.cz/robots.txt"
    }
  }

  @doc """
  Get configuration for a specific source.
  """
  @spec get_config(term()) :: {:ok, term()} | {:error, term()}
  def get_config(source_name) do
    case Map.get(@sources, source_name) do
      nil -> {:error, :source_not_found}
      config -> {:ok, Map.put(config, :source, source_name)}
    end
  end

  @doc """
  List all available sources.
  """
  @spec list_sources() :: list()
  def list_sources do
    @sources
  end

  @doc """
  Get sources by priority (value score).
  """
  @spec list_by_priority() :: list()
  def list_by_priority do
    @sources
    |> Enum.sort_by(fn {_name, config} -> config.value end, :desc)
    |> Enum.map(fn {name, config} -> {name, config} end)
  end

  @doc """
  Get sources by data type.
  """
  @spec get_sources_by_type(term()) :: {:ok, term()} | {:error, term()}
  def get_sources_by_type(data_type) do
    @sources
    |> Enum.filter(fn {_name, config} ->
      data_type in config.data_types
    end)
    |> Enum.into(%{})
  end

  @doc """
  Get sources that need updates based on frequency.
  """
  @spec get_sources_needing_update() :: {:ok, term()} | {:error, term()}
  def get_sources_needing_update do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    @sources
    |> Enum.filter(fn {name, config} ->
      needs_update?(name, config.update_frequency, now)
    end)
    |> Enum.into(%{})
  end

  @doc """
  Build full URL for a source endpoint.
  """
  @spec build_url(term(), term(), term()) :: {:ok, String.t()} | {:error, term()}
  def build_url(source_name, endpoint, params \\ %{}) do
    with {:ok, config} <- get_config(source_name),
         {:ok, endpoint_template} <- get_endpoint_template(config, endpoint) do
      base_url = config.base_url
      path = interpolate_template(endpoint_template, params)

      {:ok, base_url <> path}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get rate limit for a source.
  """
  @spec get_rate_limit(term()) :: {:ok, term()} | {:error, term()}
  def get_rate_limit(source_name) do
    case get_config(source_name) do
      {:ok, config} -> {:ok, config.rate_limit}
      error -> error
    end
  end

  @doc """
  Validate source configuration.
  """
  @spec validate_source(term()) :: :ok | {:error, term()}
  def validate_source(source_name) do
    with {:ok, config} <- get_config(source_name) do
      validations = [
        validate_base_url(config.base_url),
        validate_endpoints(config.endpoints),
        validate_rate_limit(config.rate_limit)
      ]

      case Enum.find(validations, fn result -> elem(result, 0) == :error end) do
        nil -> {:ok, :valid}
        error -> error
      end
    end
  end

  # Private helper functions

  defp get_endpoint_template(config, endpoint) do
    case Map.get(config.endpoints, endpoint) do
      nil -> {:error, :endpoint_not_found}
      template -> {:ok, template}
    end
  end

  defp interpolate_template(template, params) do
    Enum.reduce(params, template, fn {key, value}, acc ->
      String.replace(acc, "{#{key}}", to_string(value))
    end)
  end

  defp needs_update?(_source_name, frequency, now) do
    # Simplified - in real implementation would check last update time
    case frequency do
      # Always needs daily update for demo
      :daily -> true
      # Monday
      :weekly -> Date.day_of_week(DateTime.to_date(now)) == 1
      # First of month
      :monthly -> DateTime.to_date(now).day == 1
      _ -> false
    end
  end

  defp validate_base_url(url) when is_binary(url) do
    if String.starts_with?(url, "http") do
      {:ok, :valid}
    else
      {:error, :invalid_base_url}
    end
  end

  defp validate_base_url(_), do: {:error, :invalid_base_url}

  defp validate_endpoints(endpoints) when is_map(endpoints) do
    if map_size(endpoints) > 0 do
      {:ok, :valid}
    else
      {:error, :no_endpoints}
    end
  end

  defp validate_endpoints(_), do: {:error, :invalid_endpoints}

  defp validate_rate_limit(nil), do: {:ok, :valid}
  defp validate_rate_limit(limit) when is_integer(limit) and limit > 0, do: {:ok, :valid}
  defp validate_rate_limit(_), do: {:error, :invalid_rate_limit}
end
