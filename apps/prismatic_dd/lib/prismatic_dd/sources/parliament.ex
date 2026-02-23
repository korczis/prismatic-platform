defmodule PrismaticDd.Sources.Parliament do
  @moduledoc """
  DD Source for Czech Parliament - Members of Parliament.

  Self-registering source that fetches MP data from PSP.cz
  and normalizes it into DD entities. Has static fallback data
  embedded in the OSINT adapter (9th term, 80+ MPs).
  """

  use PrismaticDd.Source

  register_source(%{
    slug: "parliament",
    name: "Czech Parliament",
    description: "Members of the Czech Parliament (Poslanecka snemovna)",
    group: :parliament,
    entity_type: :person,
    estimated_count: 200,
    refresh_interval_hours: 24,
    has_static_fallback: true,
    tags: ["czech", "politics", "parliament", "mps"]
  })

  @impl PrismaticDd.Source
  def fetch(opts) do
    limit = Keyword.get(opts, :limit)

    case PrismaticOsintSources.Adapters.Czech.Parliament.list_mps(opts) do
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
      source_id: "mp-#{slugify(name)}",
      identifiers: %{},
      attributes: %{
        "party" => Map.get(raw_data, "party") || Map.get(raw_data, :party),
        "role" => Map.get(raw_data, "role") || Map.get(raw_data, :role, "MP"),
        "region" => Map.get(raw_data, "region") || Map.get(raw_data, :region),
        "committees" => Map.get(raw_data, "committees") || Map.get(raw_data, :committees, []),
        "term" => Map.get(raw_data, "term") || Map.get(raw_data, :term),
        "source" => "Czech Parliament (PSP.cz)"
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
          attributes: %{"source" => "parliament", "role" => "MP"}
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
