defmodule PrismaticDd.Sources.Senate do
  @moduledoc """
  DD Source for Czech Senate - Senators.

  Self-registering source that fetches senator data
  and normalizes it into DD entities. Has static fallback data
  embedded in the OSINT adapter (all 81 senators).
  """

  use PrismaticDd.Source

  register_source(%{
    slug: "senate",
    name: "Czech Senate",
    description: "Senators of the Czech Republic (Senat)",
    group: :senate,
    entity_type: :person,
    estimated_count: 81,
    refresh_interval_hours: 24,
    has_static_fallback: true,
    tags: ["czech", "politics", "senate", "senators"]
  })

  @impl PrismaticDd.Source
  def fetch(opts) do
    limit = Keyword.get(opts, :limit)

    case PrismaticOsintSources.Adapters.Czech.Senate.list_senators(opts) do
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

    %{
      name: name,
      type: "person",
      source_id: "senator-#{slugify(name)}",
      identifiers: %{},
      attributes: %{
        "party" => Map.get(raw_data, "party") || Map.get(raw_data, :party),
        "district" => Map.get(raw_data, "district") || Map.get(raw_data, :district),
        "term_end" => Map.get(raw_data, "term_end") || Map.get(raw_data, :term_end),
        "committees" => Map.get(raw_data, "committees") || Map.get(raw_data, :committees, []),
        "source" => "Czech Senate (senat.cz)"
      }
    }
  end

  @impl PrismaticDd.Source
  def extract_relationships(raw_data, entity_id) do
    party = Map.get(raw_data, "party") || Map.get(raw_data, :party)

    if party && party != "" do
      [
        %{
          from_source_id: entity_id,
          to_source_id: "party-#{slugify(party)}",
          type: "member_of",
          attributes: %{"source" => "senate", "role" => "Senator"}
        }
      ]
    else
      []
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
