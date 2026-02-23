defmodule PrismaticDd.Sources.LocalGov do
  @moduledoc """
  DD Source for Czech Local Government - Regional and city officials.

  Self-registering source that fetches hejtmani (regional governors)
  and primatori (city mayors) data. Has static fallback data
  embedded in the OSINT adapter (40 officials).
  """

  use PrismaticDd.Source

  register_source(%{
    slug: "local-gov",
    name: "Czech Local Government",
    description: "Regional governors (hejtmani) and city mayors (primatori)",
    group: :local_gov,
    entity_type: :person,
    estimated_count: 200,
    refresh_interval_hours: 168,
    has_static_fallback: true,
    tags: ["czech", "politics", "local-government", "regional"]
  })

  @impl PrismaticDd.Source
  def fetch(opts) do
    limit = Keyword.get(opts, :limit)

    case PrismaticOsintSources.Adapters.Czech.LocalGovernment.list_officials(opts) do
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
    role = Map.get(raw_data, "role") || Map.get(raw_data, :role, "official")

    %{
      name: name,
      type: "person",
      source_id: "localgov-#{slugify(name)}",
      identifiers: %{},
      attributes: %{
        "role" => role,
        "party" => Map.get(raw_data, "party") || Map.get(raw_data, :party),
        "region" => Map.get(raw_data, "region") || Map.get(raw_data, :region),
        "city" => Map.get(raw_data, "city") || Map.get(raw_data, :city),
        "source" => "Czech Local Government"
      }
    }
  end

  @impl PrismaticDd.Source
  def extract_relationships(raw_data, entity_id) do
    party = Map.get(raw_data, "party") || Map.get(raw_data, :party)
    region = Map.get(raw_data, "region") || Map.get(raw_data, :region)

    rels = []

    rels =
      if party && party != "" do
        [
          %{
            from_source_id: entity_id,
            to_source_id: "party-#{slugify(party)}",
            type: "member_of",
            attributes: %{"source" => "local-gov"}
          }
          | rels
        ]
      else
        rels
      end

    if region && region != "" do
      [
        %{
          from_source_id: entity_id,
          to_source_id: "region-#{slugify(region)}",
          type: "represents",
          attributes: %{"source" => "local-gov"}
        }
        | rels
      ]
    else
      rels
    end
  end

  defp slugify(str) when is_binary(str) do
    str
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end

  defp slugify(_), do: "unknown"
end
