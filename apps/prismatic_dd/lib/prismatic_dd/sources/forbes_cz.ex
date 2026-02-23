defmodule PrismaticDd.Sources.ForbesCz do
  @moduledoc """
  DD Source for Forbes Czech Republic - Top wealthiest Czechs.

  Self-registering source that fetches Forbes CZ rich list data
  and normalizes it into DD entities. Has static fallback data
  embedded in the OSINT adapter.
  """

  use PrismaticDd.Source

  register_source(%{
    slug: "forbes-cz",
    name: "Forbes Czech Republic",
    description: "Top 100 wealthiest Czechs from Forbes CZ annual ranking",
    group: :forbes,
    entity_type: :person,
    estimated_count: 100,
    refresh_interval_hours: 168,
    has_static_fallback: true,
    tags: ["czech", "wealth", "business", "billionaires"]
  })

  @impl PrismaticDd.Source
  def fetch(opts) do
    limit = Keyword.get(opts, :limit)

    case PrismaticOsintSources.Adapters.Czech.ForbesCz.list_richest(opts) do
      {:ok, results} ->
        limited = if limit, do: Enum.take(results, limit), else: results
        {:ok, limited}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl PrismaticDd.Source
  def normalize(raw_data) do
    name = Map.get(raw_data, "name") || Map.get(raw_data, :name, "Unknown")
    rank = Map.get(raw_data, "rank") || Map.get(raw_data, :rank)

    %{
      name: name,
      type: "person",
      source_id: "forbes-cz-#{rank || name}",
      identifiers: build_identifiers(raw_data),
      attributes: %{
        "net_worth_czk" => Map.get(raw_data, "net_worth") || Map.get(raw_data, :net_worth),
        "rank" => rank,
        "industry" => Map.get(raw_data, "industry") || Map.get(raw_data, :industry),
        "company" => Map.get(raw_data, "company") || Map.get(raw_data, :company),
        "source" => "Forbes Czech Republic",
        "year" => Map.get(raw_data, "year") || Map.get(raw_data, :year) || Date.utc_today().year
      }
    }
  end

  @impl PrismaticDd.Source
  def extract_relationships(raw_data, entity_id) do
    company = Map.get(raw_data, "company") || Map.get(raw_data, :company)

    if company && company != "" do
      [
        %{
          from_source_id: entity_id,
          to_source_id: "company-#{company}",
          type: "owns",
          attributes: %{"source" => "forbes-cz", "confidence" => 0.8}
        }
      ]
    else
      []
    end
  end

  defp build_identifiers(raw_data) do
    %{}
    |> maybe_put("birth_year", Map.get(raw_data, "birth_year") || Map.get(raw_data, :birth_year))
    |> maybe_put("citizenship", Map.get(raw_data, "citizenship") || Map.get(raw_data, :citizenship))
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
